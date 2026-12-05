import Foundation
import FluidAudio

/// One speaker-labeled time span produced by on-device diarization.
/// `speakerId` is FluidAudio's globally-stable label for the whole
/// recording (e.g. "Speaker 1"), unlike Gemini's per-chunk relabeling,
/// the same physical voice keeps the same id across the entire file.
struct DiarizedSegment: Sendable {
    let speakerId: String
    let startMs: Int64
    let endMs: Int64
}

/// On-device speaker diarization (FluidAudio: pyannote community-1
/// segmentation + WeSpeaker embeddings + VBx clustering, all Core ML).
///
/// This replaces Gemini's single-mic diarization, which over-counted
/// speakers, drifted labels across long audio, and forced the crude
/// post-hoc top-N collapse in `mapInPersonTurns`. Here the
/// "how many people?" answer is fed as a HARD count constraint to the
/// clustering stage BEFORE it runs, the correct place for it.
///
/// `OfflineDiarizerManager` is a non-Sendable `final class`; we confine
/// it to this actor so concurrent meetings can't race its model state.
/// One prepared manager is kept warm for the last speaker-count constraint
/// (most users have a stable group size), keyed so the common case
/// skips the seconds-scale Core ML recompile.
actor SpeakerDiarizer {
    static let shared = SpeakerDiarizer()
    private init() {}

    /// Key: the resolved speaker count (0 = "auto / no constraint").
    /// `OfflineDiarizerConfig` bakes the count in at init, so a
    /// different count needs a different prepared manager.
    private var managers: [Int: OfflineDiarizerManager] = [:]

    /// Diarize a 16 kHz mono WAV. `numSpeakers`, when known from the
    /// clarify banner, is passed as an exact constraint. nil → let VBx
    /// estimate. Returns spans sorted by start time. Throws on missing
    /// models / no-network-first-run / no speech, callers fall back to
    /// the legacy Gemini-diarize path so a meeting never hard-fails
    /// worse than before this existed.
    func diarize(wavURL: URL, numSpeakers: Int?) async throws -> [DiarizedSegment] {
        // An actor is re-entrant at every `await`: two meetings diarizing at
        // once (launch recovery + a fresh stop) built two managers with two
        // Core ML loads, or ran `process` on one non-Sendable manager
        // concurrently. One diarization at a time.
        await gate.wait()
        do {
            let segs = try await diarizeSerialized(wavURL: wavURL, numSpeakers: numSpeakers)
            await gate.signal()
            return segs
        } catch {
            await gate.signal()
            throw error
        }
    }

    private let gate = AsyncSemaphore(value: 1)

    /// A prepared manager for `key` (0 = auto). Two stay warm at most: the
    /// auto one and the last exact count, since an auto run that finds a
    /// phantom re-runs at an exact count right after (see below).
    private func manager(for key: Int) async throws -> OfflineDiarizerManager {
        if let warm = managers[key] { return warm }
        let config = key >= 1
            ? OfflineDiarizerConfig().withSpeakers(exactly: key)
            : OfflineDiarizerConfig()
        let mgr = OfflineDiarizerManager(config: config)
        // Downloads (~130 MB) only on the very first run ever;
        // afterwards loads from ~/Library/Application Support cache
        // (Core ML compile + prewarm, seconds).
        if NetworkPolicy.allows(.auxiliaryModels) {
            try await NetworkPolicy.withAuxiliaryModels { try await mgr.prepareModels() }
        } else {
            mgr.initialize(models: try CachedDiarizerModels.load())
        }
        // Each manager holds its own copy of the Core ML models, and over
        // weeks of clarify-banner counts (auto, 2, 3, 4…) they piled up in
        // memory. Keep the auto one plus ONE exact count; a different
        // exact count recompiles, seconds.
        managers = managers.filter { $0.key == 0 }
        managers[key] = mgr
        return mgr
    }

    private func diarizeSerialized(wavURL: URL, numSpeakers: Int?) async throws -> [DiarizedSegment] {
        let key = (numSpeakers ?? 0) >= 1 ? numSpeakers! : 0
        let (segs, db) = try await run(key: key, wavURL: wavURL)
        let estimated = Set(segs.map(\.speakerId)).count
        guard key == 0 else {
            FileLogger.log("SpeakerDiarizer: \(wavURL.lastPathComponent) → \(segs.count) spans, \(estimated) speakers (constraint=\(key))")
            return segs
        }
        // Only the AUTO estimate gets the phantom handling: an exact count
        // from the clarify banner is the user's word and is honoured as-is.
        // A phantom (a cluster too small to be a real person) means VBx also
        // clustered the rest under a wrong count, so folding the phantom into
        // its nearest centroid is not enough: on a two-person file the auto
        // run made three clusters, put a 1 s reply in the wrong one, and the
        // 2 s phantom (centroid cosine 0.27 vs 0.24, a coin toss) went to the
        // wrong person; re-clustered at exactly two, all 18 turns were right
        // (05.12). So re-run at the count of real clusters, and keep the
        // centroid merge only as the fallback when that re-run fails.
        let real = Self.realSpeakerCount(segs)
        if real >= 2, real < estimated {
            do {
                let (redo, _) = try await run(key: real, wavURL: wavURL)
                if !redo.isEmpty {
                    FileLogger.log("SpeakerDiarizer: \(wavURL.lastPathComponent) auto found \(estimated) clusters, \(real) real, re-clustered at exactly \(real) → \(redo.count) spans, \(Set(redo.map(\.speakerId)).count) speakers")
                    return redo
                }
            } catch {
                FileLogger.log("SpeakerDiarizer: re-cluster at \(real) failed (\(error)), merging phantoms instead")
            }
        }
        let merged = Self.mergePhantomSpeakers(segs, embeddings: db)
        FileLogger.log("SpeakerDiarizer: \(wavURL.lastPathComponent) → \(merged.count) spans, "
            + "\(Set(merged.map(\.speakerId)).count) speakers (constraint=auto"
            + (estimated != Set(merged.map(\.speakerId)).count ? ", \(estimated) before phantom merge)" : ")"))
        return merged
    }

    private func run(key: Int, wavURL: URL) async throws -> ([DiarizedSegment], [String: [Float]]?) {
        let manager = try await manager(for: key)
        let result = try await manager.process(wavURL)
        let segs = result.segments
            .map {
                DiarizedSegment(
                    speakerId: $0.speakerId,
                    startMs: Int64($0.startTimeSeconds * 1000),
                    endMs: Int64($0.endTimeSeconds * 1000)
                )
            }
            .sorted { $0.startMs < $1.startMs }
        return (segs, result.speakerDatabase)
    }

    /// Clusters big enough to be a real person: the same max(5 s, 2.5 %)
    /// bar `mergePhantomSpeakers` uses. Pure.
    static func realSpeakerCount(_ segs: [DiarizedSegment]) -> Int {
        var totals: [String: Int64] = [:]
        for s in segs { totals[s.speakerId, default: 0] += max(0, s.endMs - s.startMs) }
        let total = totals.values.reduce(0, +)
        let threshold = max(5000, Int64(Double(total) * 0.025))
        return totals.values.filter { $0 >= threshold }.count
    }

    /// Fold "phantom" speakers back into the voice they split off from.
    ///
    /// VBx's auto-estimate errs by ±1-2 on real far-end audio (measured
    /// 2026-06-25: GT3→2, GT2→4, GT4→5), and the surplus cluster is almost
    /// always tiny: a handful of seconds of one real speaker whose embedding
    /// drifted (codec artefacts, a laugh, a shout). On a real 3-person call
    /// the phantom held 7 s of 832 s and showed the user a "Speaker 3" that
    /// did not exist. A cluster carrying less than max(5 s, 2.5 %) of the
    /// track's speech is merged into the remaining speaker whose centroid
    /// embedding is nearest (cosine); without embeddings, into the speaker
    /// with the most speech within ±30 s of the phantom's spans. Smallest
    /// first, never below one speaker. Pure value-in/value-out.
    static func mergePhantomSpeakers(_ segs: [DiarizedSegment],
                                     embeddings: [String: [Float]]?) -> [DiarizedSegment] {
        var totals: [String: Int64] = [:]
        for s in segs { totals[s.speakerId, default: 0] += max(0, s.endMs - s.startMs) }
        guard totals.count > 1 else { return segs }
        let total = totals.values.reduce(0, +)
        let threshold = max(5000, Int64(Double(total) * 0.025))

        func cosine(_ a: [Float], _ b: [Float]) -> Float {
            guard a.count == b.count, !a.isEmpty else { return -1 }
            var dot: Float = 0, na: Float = 0, nb: Float = 0
            for i in 0..<a.count { dot += a[i] * b[i]; na += a[i] * a[i]; nb += b[i] * b[i] }
            let d = sqrtf(na) * sqrtf(nb)
            return d > 0 ? dot / d : -1
        }

        // Diagnostic: how far apart the clusters actually are. Two "speakers"
        // with a centroid cosine near 0.8 are almost certainly one voice;
        // genuinely different people sit well below. Logged so a wrong
        // count can be judged from the log without re-running anything.
        if let db = embeddings {
            let ids = totals.keys.sorted()
            var pairs: [String] = []
            for i in 0..<ids.count {
                for j in (i + 1)..<ids.count {
                    if let a = db[ids[i]], let b = db[ids[j]] {
                        pairs.append(String(format: "%@~%@=%.2f", ids[i], ids[j], cosine(a, b)))
                    }
                }
            }
            let share = ids.map { "\($0):\((totals[$0] ?? 0) / 1000)s" }.joined(separator: " ")
            FileLogger.log("SpeakerDiarizer: clusters \(share); centroid cosine \(pairs.joined(separator: " "))")
        }

        var mapping: [String: String] = [:]
        var remaining = totals
        for (spk, ms) in totals.sorted(by: { $0.value < $1.value }) {
            guard ms < threshold, remaining.count > 1 else { continue }
            let real = remaining.keys.filter { $0 != spk && (remaining[$0] ?? 0) >= threshold }
            let pool = real.isEmpty ? remaining.keys.filter { $0 != spk } : real
            guard !pool.isEmpty else { continue }
            var target: String? = nil
            var how = "neighbourhood"
            if let db = embeddings, let e = db[spk] {
                var best: (sim: Float, spk: String)? = nil
                for c in pool {
                    guard let f = db[c] else { continue }
                    let sim = cosine(e, f)
                    if best == nil || sim > best!.sim { best = (sim, c) }
                }
                if let b = best { target = b.spk; how = String(format: "cosine %.2f", b.sim) }
            }
            if target == nil {
                var score: [String: Int64] = [:]
                for p in segs where p.speakerId == spk {
                    for d in segs where pool.contains(d.speakerId)
                        && d.endMs > p.startMs - 30_000 && d.startMs < p.endMs + 30_000 {
                        score[d.speakerId, default: 0] += d.endMs - d.startMs
                    }
                }
                target = score.max { $0.value < $1.value }?.key
                    ?? pool.max { (remaining[$0] ?? 0) < (remaining[$1] ?? 0) }
            }
            guard let t = target else { continue }
            mapping[spk] = t
            remaining[t, default: 0] += ms
            remaining.removeValue(forKey: spk)
            FileLogger.log("SpeakerDiarizer: phantom \(spk) (\(ms / 1000)s of \(total / 1000)s) merged into \(t) by \(how)")
        }
        guard !mapping.isEmpty else { return segs }
        func resolve(_ s: String) -> String {
            var x = s, hops = 0
            while let m = mapping[x], hops < 8 { x = m; hops += 1 }
            return x
        }
        return segs.map { DiarizedSegment(speakerId: resolve($0.speakerId), startMs: $0.startMs, endMs: $0.endMs) }
    }
}

import Foundation
import AVFoundation

/// Cloud transcription provider built on top of OpenAI's audio API.
///
/// Stage 1 of the Whisper integration: cloud-only, no local MLX-Whisper
/// fallback yet. Drops in alongside `GeminiTranscriber` and produces the
/// same `[GeminiTranscriber.Turn]` shape, so the rest of the pipeline
/// (forced alignment, diarize-first re-labeling, mapping) is unchanged.
///
/// Why two endpoints depending on `mode`:
///   • `.single` uses `gpt-4o-mini-transcribe`, cheap, fast, no
///     diarization. Mic track + the in-person `.diarize` system case
///     (where on-device FluidAudio decides WHO) both ride this path.
///     The function still accepts `.diarize` to mirror the Gemini API
///     surface; in the current pipeline FluidAudio handles WHO, so the
///     pipeline always asks for `.single` regardless of provider.
///   • `.diarize` uses `gpt-4o-transcribe-diarize`, same endpoint, same
///     `verbose_json`, but the model emits speaker labels per segment.
///     Kept here as a forward-compatible option for a future "no
///     on-device diarizer" build.
///
/// Constraints we work around:
///   • OpenAI audio API caps single uploads at 25 MB. At 16 kHz mono
///     16-bit PCM that's ~13 minutes per chunk, so meetings longer than
///     that are split into ≤ 12-minute pieces and transcribed in series.
///   • The response shape is `segments: [{start, end, text, …}]` with
///     seconds (Double). We convert to (startMs, endMs) Int64 to match
///     `GeminiTranscriber.Turn`.
@MainActor
enum WhisperTranscriber {

    /// Per-call forced transcription language (ISO-639-1), scoped to a
    /// single `transcribe(...)` invocation. The pipeline sets this to the
    /// meeting's anchor language when it re-transcribes a far-end track that
    /// auto-detected the WRONG language (and got translated instead of
    /// transcribed). Wins over the user's `AppSettings.transcriptionLanguage`
    /// pin. Nil (the default) = fall back to that pin, or auto-detect.
    @TaskLocal static var languageOverride: String?

    /// Thread-safe tally of the language Whisper detected PER CHUNK (from the
    /// verbose_json `language` field), weighted by the turns that chunk
    /// produced. The pipeline sets one per track, reads the majority to find
    /// the meeting language, and spots per-chunk drift (a few chunks misheard
    /// as English and translated). Reliable where NLLanguageRecognizer is not,
    /// NL misreads Cyrillic (it calls Russian "Kazakh" with full confidence).
    final class LanguageTally: @unchecked Sendable {
        private let lock = NSLock()
        private var counts: [String: Int] = [:]
        private var _last: String = ""
        func add(_ language: String, weight: Int) {
            guard weight > 0, !language.isEmpty else { return }
            lock.lock(); counts[language, default: 0] += weight; _last = language; lock.unlock()
        }
        /// The language of the most recently added chunk. A track's chunk
        /// loop is sequential, so right after a chunk transcribes this is
        /// THAT chunk's language, used to persist it into the resume cache.
        var lastLanguage: String { lock.lock(); defer { lock.unlock() }; return _last }
        struct Snapshot { let counts: [String: Int]; let dominantName: String? }
        func snapshot() -> Snapshot {
            lock.lock(); defer { lock.unlock() }
            return Snapshot(counts: counts,
                            dominantName: counts.max { $0.value < $1.value }?.key)
        }
        /// Majority language NAME across both tracks (weighted). Nil if empty.
        static func combinedDominantName(_ a: LanguageTally, _ b: LanguageTally) -> String? {
            var m: [String: Int] = [:]
            for (k, v) in a.snapshot().counts { m[k, default: 0] += v }
            for (k, v) in b.snapshot().counts { m[k, default: 0] += v }
            return m.max { $0.value < $1.value }?.key
        }
    }
    @TaskLocal static var languageTally: LanguageTally?

    /// Map Whisper's verbose_json `language` (a lowercase English NAME like
    /// "russian", occasionally already an ISO code) to ISO-639-1 for the
    /// `language=` form field. Returns nil for anything unmapped so we fall
    /// back to auto-detect rather than force a bogus code.
    static func iso639(_ language: String) -> String? {
        let l = language.lowercased()
        if l.count == 2, l.allSatisfy({ $0.isLetter }) { return l }  // already ISO
        return languageNameToISO[l]
    }
    private static let languageNameToISO: [String: String] = [
        "english": "en", "russian": "ru", "ukrainian": "uk", "german": "de",
        "french": "fr", "spanish": "es", "italian": "it", "portuguese": "pt",
        "polish": "pl", "dutch": "nl", "turkish": "tr", "arabic": "ar",
        "chinese": "zh", "japanese": "ja", "korean": "ko", "hindi": "hi",
        "czech": "cs", "swedish": "sv", "romanian": "ro", "greek": "el",
        "hebrew": "he", "hungarian": "hu", "finnish": "fi", "danish": "da",
        "norwegian": "no", "bulgarian": "bg", "belarusian": "be",
        "kazakh": "kk", "serbian": "sr", "croatian": "hr", "slovak": "sk",
        "catalan": "ca", "indonesian": "id", "vietnamese": "vi", "thai": "th",
    ]
    /// The reverse of `iso639`: the lowercase English NAME the `LanguageTally`
    /// is keyed by, for a provider that reports ISO codes (WhisperKit on
    /// device). Unmapped codes come back unchanged so they still tally.
    static func languageName(forISO iso: String) -> String {
        let code = iso.lowercased()
        return languageNameToISO.first { $0.value == code }?.key ?? code
    }

    enum WMode {
        case single   // one speaker label "user"
        case diarize  // speaker-N labels via gpt-4o-transcribe-diarize
    }

    /// Backend that fulfils the upload. `openai` is the historical
    /// route (api.openai.com or our /transcribe/whisper proxy, whisper-1
    /// model, followed by gpt-4o-mini polish). `groq` swaps in Groq's
    /// hosted Whisper-large-v3-turbo at ~10× lower per-minute cost; the
    /// response shape is identical (OpenAI-compatible verbose_json),
    /// so chunking / VAD / parse logic stays unchanged, only the
    /// endpoint URL and model name flip.
    enum Backend {
        case openai
        case groq

        fileprivate var proxyPath: String {
            switch self {
            case .openai: return "https://corder-api.empqwork.workers.dev/transcribe/whisper"
            case .groq:   return "https://corder-api.empqwork.workers.dev/transcribe/groq"
            }
        }

        fileprivate var directEndpoint: String {
            // Direct (no-Supabase) path. Only `openai` keeps a direct
            // fallback for dev shells; `groq` always routes through the
            // worker (we don't expose a `groq_key` local override).
            switch self {
            case .openai: return "https://api.openai.com/v1/audio/transcriptions"
            case .groq:   return "https://corder-api.empqwork.workers.dev/transcribe/groq"
            }
        }

        fileprivate var modelName: String {
            switch self {
            case .openai: return "whisper-1"
            case .groq:   return "whisper-large-v3-turbo"
            }
        }
    }

    enum WhisperError: Error, LocalizedError {
        case noKey
        case missingFile(String)
        case apiFailure(status: Int, body: String)
        case parse(String)
        case quotaOrBilling(String)
        case network(String)
        case splitFailed(String)
        /// Worker proxy refused this user: signed in but the JWT's
        /// `app_metadata.tier` is not `pro` or `max`. Distinct from
        /// `apiFailure` so the pipeline can fall back to local Whisper
        /// silently instead of treating it as a real failure.
        case tierRequired

        var errorDescription: String? {
            switch self {
            case .noKey:                       return "OpenAI API key is not configured."
            case .missingFile(let p):          return "Audio file missing at \(p)."
            case .apiFailure(let s, let body): return "OpenAI API \(s): \(body.prefix(220))"
            case .parse:                       return "Could not parse OpenAI response."
            case .quotaOrBilling(let msg):     return msg
            case .network(let msg):            return msg
            case .splitFailed(let msg):        return "Whisper split failed: \(msg)"
            case .tierRequired:                return "Cloud transcription is not available for this account."
            }
        }
    }

    // MARK: - Tunables

    /// OpenAI rejects audio uploads > 25 MB outright. We aim for a
    /// generous safety margin (`maxBytesPerChunk`) and convert that into
    /// a duration budget at the source-file's actual byte-rate, rather
    /// than guessing seconds-per-chunk. Recordings are 16 kHz mono 16-bit
    /// PCM in practice, so ~12 minutes / chunk fits comfortably under
    /// the cap with WAV header overhead.
    private static let maxBytesPerChunk: Int64 = 24 * 1024 * 1024
    /// Groq's cap is NOT the documented 25 MB of upload: a 65 s chunk of
    /// 48 kHz stereo float WAV (25.2 MB on the wire) passed, while a 720 s
    /// chunk of 16 kHz mono int16 (23.0 MB) came back 413 "request_too_large".
    /// So the limit is applied AFTER decoding (~25 MB of 16 kHz float32 =
    /// ~390 s of audio); a 413 on any chunk still splits it in half and
    /// retries (see `transcribeSplittingOn413`). 3 minutes, not the cap:
    /// Whisper conditions each 30-s window on the previous window's text,
    /// so a decode that collapses ("70 70", "62 62") poisons everything
    /// after it inside the chunk. Measured on a real call: 6-min chunks
    /// lost whole passages the old 66-s chunks had kept. Every chunk cut
    /// resets that conditioning; 3 min (6 windows) bounds the damage while
    /// keeping context across sentences, and the collapse detector in gap
    /// recovery re-ASRs what still slips through.
    private static let maxSecondsPerChunk: Double = 3 * 60

    /// VAD pre-pass thresholds, mirror `GeminiTranscriber`. Talk-heavy
    /// meetings sail through unchanged; idle mic tracks get squeezed.
    private static let vadMinSavings: Double = 0.10
    private static let vadEmptyFloorMs: Int64 = 500
    /// Silence inserted between concatenated speech islands so Whisper
    /// still hears sentence boundaries (see `concatenateSpeech(gapMs:)`).
    private static let vadJoinGapMs: Int64 = 250
    /// When a chunk boundary must be cut, look back this far for the
    /// quietest 100 ms window and cut there instead of mid-word.
    private static let chunkCutSearchSec: Double = 30

    private static let endpoint = "https://api.openai.com/v1/audio/transcriptions"
    private static let proxyEndpoint = "https://corder-api.empqwork.workers.dev/transcribe/whisper"

    /// Serialises every Whisper HTTP call across the whole process.
    /// Background: TranscriptionPipeline fires mic + system tracks in
    /// parallel via `async let`, and each track produces multiple
    /// audio chunks. That trivially fires 4-6 simultaneous requests at
    /// OpenAI, which on Tier 1 instantly blows the per-minute audio
    /// TPM cap and gets back `insufficient_quota`. Single-flight here
    /// is the cheapest correct fix, we trade a few seconds of wall
    /// time for never tripping the limiter. Cleanup after Tier 2
    /// (50,000 → 500,000 TPM): bump the value or remove the gate.
    private static let inflight = WhisperInflightLimiter(maxConcurrent: 1)

    /// Process-wide "Groq is rate-limited until …" mark. Groq's hourly
    /// audio cap (7200 s/h on the shared key) answers EVERY request with
    /// 429 for the rest of the hour; without a memory of that each chunk
    /// burned the full retry ladder (1+2+4+8 s) before falling back to
    /// whisper-1, so a 13-chunk track wasted 3+ minutes and a free user
    /// waited that long to be told to use the on-device model. While the
    /// mark is in the future every Groq chunk goes straight to the
    /// fallback route. Set from the Retry-After the Worker now forwards
    /// (capped at 15 min), or 60 s when the header is absent.
    private static let groqCooldownLock = NSLock()
    nonisolated(unsafe) private static var groqCooldownUntil: Date? = nil
    private static func groqCoolingDown() -> TimeInterval? {
        groqCooldownLock.lock(); defer { groqCooldownLock.unlock() }
        guard let until = groqCooldownUntil else { return nil }
        let left = until.timeIntervalSinceNow
        if left <= 0 { groqCooldownUntil = nil; return nil }
        return left
    }
    private static func markGroqCooldown(seconds: TimeInterval) {
        let s = min(900, max(60, seconds))
        groqCooldownLock.lock(); defer { groqCooldownLock.unlock() }
        let until = Date().addingTimeInterval(s)
        if let cur = groqCooldownUntil, cur > until { return }
        groqCooldownUntil = until
    }
    /// `whisper-1` is the only OpenAI ASR that returns
    /// `verbose_json` (= segment-level timestamps we need to project
    /// turns onto the original timeline). The newer `gpt-4o-transcribe`
    /// family only emits `json` / `text`, no timestamps, fine for a
    /// one-shot transcript but useless for our dual-track flow. Cost
    /// trade-off: $0.006/min vs $0.003/min, still ~60× cheaper than
    /// Gemini, so the upgrade is worth the timestamps.
    private static let modelSingle  = "whisper-1"
    /// Diarization-aware variant. Kept distinct so a future "no on-device
    /// diarizer" code path can ask for speaker labels without forking
    /// the API surface here. `gpt-4o-transcribe-diarize` does emit
    /// speaker labels but without segment timestamps in verbose_json,
    /// so we route diarize through `whisper-1` too and let the
    /// downstream `SpeakerDiarizer` (FluidAudio) attach labels.
    private static let modelDiarize = "whisper-1"

    // MARK: - Public API

    /// Whole-file transcription. Mirrors `GeminiTranscriber.transcribe`:
    /// VAD pre-pass → optional chunking → projection back onto the
    /// original timeline. Returns `GeminiTranscriber.Turn` so the rest
    /// of `TranscriptionPipeline` stays provider-agnostic.
    /// `localFallbackVariant`: when set AND that WhisperKit model is
    /// already on disk, a per-chunk network failure is recovered by
    /// transcribing JUST that chunk on-device instead of aborting the
    /// whole meeting. The cloud + local results stitch on the same
    /// (compressed) timeline, so when the connection drops mid-run the
    /// transcript keeps going from exactly where the cloud left off and
    /// later chunks transparently return to the cloud once it's back.
    /// We require the model to be ALREADY downloaded, the network just
    /// died, so we can't fetch a missing model, otherwise we rethrow
    /// the network error and the meeting fails as before.
    static func transcribe(audioURL: URL,
                           mode: WMode,
                           initialPrompt: String?,
                           backend: Backend = .openai,
                           localFallbackVariant: LocalWhisperTranscriber.Variant? = nil,
                           onProgress: (@Sendable (Double) -> Void)? = nil) async throws -> [GeminiTranscriber.Turn] {
        try NetworkPolicy.require(.cloudTranscription)
        // Signed-in users go through the Worker proxy (server-side
        // OpenAI key). Only when there's no Supabase session do we
        // require the legacy local key, keeps `swift test` / dev
        // shells running without a sign-in.
        let signedIn = try await Self.hasSupabaseSession()
        let key = apiKey ?? ""
        if !signedIn && key.isEmpty { throw WhisperError.noKey }
        guard FileManager.default.fileExists(atPath: audioURL.path) else {
            throw WhisperError.missingFile(audioURL.path)
        }

        let durationSec = (try? audioDurationSeconds(audioURL: audioURL)) ?? 0
        let durationMs = Int64(durationSec * 1000)
        FileLogger.log("WhisperTranscriber: \(audioURL.lastPathComponent) duration ≈ \(Int(durationSec))s, mode=\(mode), backend=\(backend)")

        // VAD pre-pass. Same trade-off as Gemini: skip the upload entirely
        // if there's less than half a second of speech; otherwise compress
        // only when the savings clear the 10 % floor.
        // The audio passes below are whole-file reads/writes (tens of seconds
        // on a multi-hour recording). This enum is @MainActor, so they run
        // detached, or the Library window freezes for the whole prep.
        let segments = await Task.detached(priority: .userInitiated) {
            VoiceActivityDetector.detect(audioURL: audioURL)
        }.value
        try Task.checkCancellation()
        let speechMs = segments.map { VoiceActivityDetector.totalSpeechMs($0) } ?? durationMs

        if let segs = segments, segs.isEmpty || speechMs < vadEmptyFloorMs {
            FileLogger.log("WhisperTranscriber: VAD found <\(vadEmptyFloorMs)ms of speech in \(audioURL.lastPathComponent), skipping upload")
            return []
        }

        let savingsRatio = durationMs > 0 ? 1.0 - Double(speechMs) / Double(durationMs) : 0.0
        let useVad = (segments != nil) && savingsRatio >= vadMinSavings

        // One scratch dir per call holds the VAD concat (if any) and the
        // normalised upload file; removed on every exit path.
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("corder-whisper-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        var workURL: URL = audioURL
        var projection: VoiceActivityDetector.Projection? = nil

        if useVad, let segs = segments {
            let concat = tmpDir.appendingPathComponent("speech.wav")
            do {
                // A short pause between islands keeps Whisper's sentence
                // boundaries intact (see concatenateSpeech).
                let gap = vadJoinGapMs
                let proj = try await Task.detached(priority: .userInitiated) {
                    try VoiceActivityDetector.concatenateSpeech(
                        audioURL: audioURL, segments: segs, outURL: concat, gapMs: gap)
                }.value
                workURL = concat
                projection = proj
                FileLogger.log(String(format: "WhisperTranscriber: VAD compressed %ds → %ds (%.0f%% saved, %d segments, %dms joins)",
                                      Int(durationSec), Int(speechMs / 1000), savingsRatio * 100, segs.count, Int(vadJoinGapMs)))
            } catch {
                FileLogger.log("WhisperTranscriber: VAD concat failed (\(error)), falling back to original")
                workURL = audioURL
                projection = nil
            }
        }

        // Ship 16 kHz mono int16, level-normalised. Falls back to the raw
        // work file if the conversion fails, so a conversion bug can only
        // ever cost quality, never the transcript.
        let uploadURL = tmpDir.appendingPathComponent("upload.wav")
        try Task.checkCancellation()
        do {
            let src = workURL
            let gainDb = try await Task.detached(priority: .userInitiated) {
                try AudioMixer.prepareASRUpload(sourceURL: src, outURL: uploadURL)
            }.value
            let mb = Double((try? FileManager.default.attributesOfItem(atPath: uploadURL.path)[.size] as? NSNumber)?.int64Value ?? 0) / (1024 * 1024)
            FileLogger.log(String(format: "WhisperTranscriber: upload prepared 16k mono int16, %.1f MB, gain %+.1f dB", mb, gainDb))
            workURL = uploadURL
        } catch {
            FileLogger.log("WhisperTranscriber: upload prep failed (\(error)), sending the work file as-is")
        }

        let rawTurns: [GeminiTranscriber.Turn]
        do {
            rawTurns = try await transcribeChunkedIfNeeded(audioURL: workURL,
                                                            apiKey: key,
                                                            mode: mode,
                                                            initialPrompt: initialPrompt,
                                                            backend: backend,
                                                            localFallbackVariant: localFallbackVariant,
                                                            onProgress: onProgress)
        } catch let urlErr as URLError where Self.isNetworkError(urlErr) {
            throw WhisperError.network("No internet, try again when you're online.")
        }

        // Project compressed timestamps back onto the original timeline
        // if VAD chopped silence out. Identical to the Gemini path.
        guard let proj = projection else { return rawTurns }
        // Words are projected individually: a word never straddles a
        // concatenation joint, so each lands exactly where it was spoken,
        // which is what makes them a trustworthy timing source downstream.
        let projected = rawTurns.map { t -> GeminiTranscriber.Turn in
            let words = t.words?.map { w -> GeminiTranscriber.Turn.Word in
                let s = proj.toOriginal(compressedMs: w.startMs)
                let e = max(s, proj.toOriginal(compressedMs: w.endMs, isEnd: true))
                return GeminiTranscriber.Turn.Word(text: w.text, startMs: s, endMs: e)
            }
            let s = proj.toOriginal(compressedMs: t.startMs)
            let e = max(s, proj.toOriginal(compressedMs: t.endMs, isEnd: true))
            return GeminiTranscriber.Turn(speakerLabel: t.speakerLabel,
                                          startMs: s, endMs: e, text: t.text, words: words)
        }
        // Same monotonic clamp + reverse pass as Gemini: a turn near the
        // tail can over-shoot the real duration after projection; collapsing
        // it back to a strictly-increasing schedule inside the duration
        // bound keeps clicking the last line from jumping past EOF.
        let origDurationMs = Int64(durationSec * 1000)
        var bound = origDurationMs
        var out = projected
        for i in stride(from: out.count - 1, through: 0, by: -1) {
            let s = min(out[i].startMs, bound)
            let e = max(s, min(out[i].endMs, origDurationMs))
            if s != out[i].startMs || e != out[i].endMs {
                out[i] = out[i].retimed(startMs: s, endMs: e)
            }
            bound = max(0, s - 1)
        }
        return out
    }

    // MARK: - Chunking

    /// Decide whether the work file fits in one upload, slice into
    /// duration-budgeted pieces if not, and stitch chunk timestamps back
    /// onto the (compressed) timeline. `projection` (if any) is applied
    /// by the caller after this returns.
    private static func transcribeChunkedIfNeeded(audioURL: URL,
                                                   apiKey: String,
                                                   mode: WMode,
                                                   initialPrompt: String?,
                                                   backend: Backend,
                                                   localFallbackVariant: LocalWhisperTranscriber.Variant? = nil,
                                                   onProgress: (@Sendable (Double) -> Void)? = nil) async throws -> [GeminiTranscriber.Turn] {
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: audioURL.path)[.size] as? NSNumber)?.int64Value ?? 0
        let durationSec = (try? audioDurationSeconds(audioURL: audioURL)) ?? 0

        // Compute chunk-seconds from the actual byte rate so the API's
        // 25 MB cap is respected regardless of sample-rate / bit-depth.
        let bytesPerSecond = durationSec > 0 ? Double(fileSize) / durationSec : 0
        var perChunkSec = maxSecondsPerChunk
        if bytesPerSecond > 0 {
            let byteBudgetSec = Double(maxBytesPerChunk) / bytesPerSecond
            perChunkSec = min(maxSecondsPerChunk, byteBudgetSec)
        }

        let fitsInOnePost = fileSize <= maxBytesPerChunk && durationSec <= maxSecondsPerChunk
        if fitsInOnePost {
            // One upload, no per-chunk granularity, so creep to a holding
            // value while the single request is in flight (the banner still
            // reads as "moving"), then complete on return.
            onProgress?(0.15)
            do {
                let single = try await transcribeSplittingOn413(audioURL: audioURL, apiKey: apiKey,
                                                                offsetMs: 0, mode: mode,
                                                                initialPrompt: initialPrompt,
                                                                backend: backend, depth: 0)
                onProgress?(0.99)
                return single
            } catch let urlErr as URLError where Self.isNetworkError(urlErr) {
                guard let turns = try await localChunkFallback(
                    chunkURL: audioURL, offsetMs: 0, variant: localFallbackVariant,
                    initialPrompt: initialPrompt, label: "single") else { throw urlErr }
                return turns
            }
        }

        FileLogger.log(String(format: "WhisperTranscriber: %ds / %.1f MB > limits, slicing into ≤%.0fs chunks",
                              Int(durationSec),
                              Double(fileSize) / (1024 * 1024),
                              perChunkSec))

        let chunkDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("corder-whisper-chunks-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: chunkDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: chunkDir) }

        let chunks: [(url: URL, offsetMs: Int64)]
        try Task.checkCancellation()
        do {
            chunks = try await Task.detached(priority: .userInitiated) {
                try sliceWav(audioURL: audioURL, into: chunkDir, chunkSeconds: perChunkSec)
            }.value
        } catch {
            throw WhisperError.splitFailed(String(describing: error))
        }
        FileLogger.log("WhisperTranscriber: sliced into \(chunks.count) chunks")

        var all: [GeminiTranscriber.Turn] = []
        all.reserveCapacity(chunks.count * 100)
        // Provider/mode/language tag for the resume cache so a re-transcribe
        // with a different provider, OR a language-forced re-pass, never
        // replays the earlier (wrong-language) chunk text. Without the lang
        // component, forcing a language would hit the stale auto-detected
        // chunks and silently no-op the far-end rescue.
        let langTag = (WhisperTranscriber.languageOverride ?? AppSettings.transcriptionLanguage).nilIfEmpty ?? "auto"
        // `w2` = parse revision: cached chunk turns carry the parsed word
        // pairing, so a parser change must miss the old entries.
        let cacheTag = "\(backend):\(mode):\(langTag):w6"
        for (i, chunk) in chunks.enumerated() {
            try Task.checkCancellation()
            // Real progress: fraction of chunks finished so far. Reported at
            // the TOP so a resume-cache-hit chunk (which `continue`s) still
            // advances the bar. A small floor (0.06) means the bar shows
            // "engaged" the moment chunk 1 starts uploading instead of
            // sitting at literal zero; capped at 0.99 until the pipeline's
            // mapping stage finishes.
            onProgress?(min(0.99, max(0.06, Double(i) / Double(chunks.count))))

            // Resume: if this exact chunk was already transcribed on a
            // prior (interrupted) run, reuse it and skip the upload. The
            // key is content-addressed (MD5 of the sliced WAV), so the
            // deterministic re-slice on the retry lines up byte-for-byte.
            let cacheKey = ChunkTranscriptCache.key(forChunkAt: chunk.url, tag: cacheTag)
            if let key = cacheKey, let cached = ChunkTranscriptCache.get(key) {
                FileLogger.log("WhisperTranscriber: chunk \(i + 1)/\(chunks.count), resume cache hit, skipping upload")
                // Feed the cached chunk's language into the tally so the
                // drift guard still works when a run resumes over chunks it
                // already transcribed (parseVerboseJSON isn't called here).
                languageTally?.add(cached.language, weight: cached.turns.count)
                all.append(contentsOf: cached.turns)
                continue
            }

            FileLogger.log("WhisperTranscriber: chunk \(i + 1)/\(chunks.count) (offset \(chunk.offsetMs)ms)…")
            let turns: [GeminiTranscriber.Turn]
            var fromLocalFallback = false
            do {
                turns = try await transcribeSplittingOn413(audioURL: chunk.url,
                                                           apiKey: apiKey,
                                                           offsetMs: chunk.offsetMs,
                                                           mode: mode,
                                                           initialPrompt: initialPrompt,
                                                           backend: backend, depth: 0)
            } catch let urlErr as URLError where Self.isNetworkError(urlErr) {
                // Connection dropped on THIS chunk, finish it on-device
                // and carry on. The next chunk retries the cloud first,
                // so the run drifts back to cloud the moment it returns.
                guard let local = try await localChunkFallback(
                    chunkURL: chunk.url, offsetMs: chunk.offsetMs,
                    variant: localFallbackVariant, initialPrompt: initialPrompt,
                    label: "chunk \(i + 1)/\(chunks.count)") else { throw urlErr }
                turns = local
                fromLocalFallback = true
            }
            // Persist immediately so a kill AFTER this chunk resumes here
            // but ONLY cloud results. A locally-recovered chunk is cached
            // under the CLOUD key (cacheTag is backend:mode), so a later
            // all-cloud run would replay the lower-quality on-device text
            // for a chunk the user is paying to get from the cloud. Leaving
            // it uncached means the resume re-fetches it (cloud if back),
            // which is the correct quality/cost trade-off.
            if let key = cacheKey, !fromLocalFallback {
                // `lastLanguage` is this chunk's detected language (the loop is
                // sequential per track), persisted so a later resume can tally
                // it without re-uploading.
                ChunkTranscriptCache.put(key, turns, language: languageTally?.lastLanguage ?? "")
            }
            all.append(contentsOf: turns)
        }
        onProgress?(0.99)
        FileLogger.log("WhisperTranscriber: stitched \(all.count) turns from \(chunks.count) chunks")
        return all
    }

    /// One chunk upload that self-heals a 413 ("request_too_large"): the
    /// piece is cut in half at the quietest point and both halves are sent,
    /// recursively up to 3 deep (≥ ~45 s pieces). The provider's real cap
    /// has already moved once without notice (see `maxSecondsPerChunk`);
    /// this keeps a meeting from failing outright the next time it does.
    private static func transcribeSplittingOn413(audioURL: URL,
                                                 apiKey: String,
                                                 offsetMs: Int64,
                                                 mode: WMode,
                                                 initialPrompt: String?,
                                                 backend: Backend,
                                                 depth: Int) async throws -> [GeminiTranscriber.Turn] {
        do {
            return try await transcribeSingle(audioURL: audioURL, apiKey: apiKey,
                                              offsetMs: offsetMs, mode: mode,
                                              initialPrompt: initialPrompt, backend: backend)
        } catch WhisperError.apiFailure(let status, _) where status == 413 && depth < 3 {
            let durationSec = (try? audioDurationSeconds(audioURL: audioURL)) ?? 0
            guard durationSec >= 20 else { throw WhisperError.apiFailure(status: 413, body: "chunk too short to split") }
            FileLogger.log(String(format: "WhisperTranscriber: 413 on a %.0fs chunk, splitting in half (depth %d)", durationSec, depth + 1))
            let dir = FileManager.default.temporaryDirectory
                .appendingPathComponent("corder-whisper-split-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: dir) }
            // Budget = half + the silence-search window, so the quietest-cut
            // search can only shorten the first half and the remainder always
            // fits in ONE second piece (never a third sliver).
            let halves = try sliceWav(audioURL: audioURL, into: dir,
                                      chunkSeconds: durationSec / 2 + chunkCutSearchSec + 1)
            var out: [GeminiTranscriber.Turn] = []
            for h in halves {
                out.append(contentsOf: try await transcribeSplittingOn413(
                    audioURL: h.url, apiKey: apiKey, offsetMs: offsetMs + h.offsetMs,
                    mode: mode, initialPrompt: initialPrompt, backend: backend, depth: depth + 1))
            }
            return out
        }
    }

    /// On-device recovery for ONE chunk whose cloud call hit a network
    /// error. Returns `nil`, telling the caller to rethrow the network
    /// error and fail as before, when recovery is impossible: no
    /// variant requested, not Apple Silicon, or the model isn't already
    /// on disk (the connection just dropped, so we can't download it).
    /// On success the chunk-local timestamps are shifted by `offsetMs`
    /// to line up with the cloud chunks on the shared timeline.
    private static func localChunkFallback(chunkURL: URL,
                                           offsetMs: Int64,
                                           variant: LocalWhisperTranscriber.Variant?,
                                           initialPrompt: String?,
                                           label: String) async throws -> [GeminiTranscriber.Turn]? {
        guard let variant else { return nil }
        guard LocalWhisperTranscriber.isAvailable() else { return nil }
        guard LocalWhisperTranscriber.isModelDownloaded(variant) else {
            FileLogger.log("WhisperTranscriber: \(label) network-failed but local model "
                + "\(variant.rawValue) not on disk, can't fall back offline")
            return nil
        }
        FileLogger.log("WhisperTranscriber: \(label) cloud network-failed → on-device fallback (\(variant.rawValue))")
        // Graceful: if on-device init/transcribe itself fails (e.g. the
        // tokenizer was never cached and we can't fetch it offline), we
        // return nil so the caller rethrows the ORIGINAL network error
        // the meeting fails exactly as it would have without this path,
        // never worse, and never with a confusing local-model error.
        let local: [GeminiTranscriber.Turn]
        do {
            try await LocalWhisperTranscriber.ensureModelReady(variant)
            local = try await LocalWhisperTranscriber.transcribe(
                audioURL: chunkURL, mode: .single, variant: variant, initialPrompt: initialPrompt)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            FileLogger.log("WhisperTranscriber: \(label) on-device fallback failed (\(error)), rethrowing network error")
            return nil
        }
        guard offsetMs != 0 else { return local }
        return local.map {
            GeminiTranscriber.Turn(speakerLabel: $0.speakerLabel,
                                   startMs: $0.startMs + offsetMs,
                                   endMs: $0.endMs + offsetMs,
                                   text: $0.text)
        }
    }

    // MARK: - Single HTTP call

    /// One multipart POST to /v1/audio/transcriptions. `offsetMs` shifts
    /// every returned timestamp onto the parent file's timeline (used by
    /// the chunked path).
    private static func transcribeSingle(audioURL: URL,
                                          apiKey: String,
                                          offsetMs: Int64,
                                          mode: WMode,
                                          initialPrompt: String?,
                                          backend: Backend) async throws -> [GeminiTranscriber.Turn] {
        // Gate every chunk through the process-wide inflight limiter.
        // Tier 1 audio TPM cap is what burns us on parallel requests;
        // single-flight keeps the rate predictable.
        try await inflight.run {
            try await transcribeSingleUnguarded(audioURL: audioURL,
                                                 apiKey: apiKey,
                                                 offsetMs: offsetMs,
                                                 mode: mode,
                                                 initialPrompt: initialPrompt,
                                                 backend: backend)
        }
    }

    private static func transcribeSingleUnguarded(audioURL: URL,
                                                   apiKey: String,
                                                   offsetMs: Int64,
                                                   mode: WMode,
                                                   initialPrompt: String?,
                                                   backend: Backend) async throws -> [GeminiTranscriber.Turn] {
        // Groq already told us it is out of budget: don't knock again,
        // hand this chunk to the fallback route at once. For paid tiers
        // that is OpenAI whisper-1 (metered under the same cap); the
        // Worker answers a free user's whisper call with the tier-gate
        // 403, which the pipeline turns into the on-device model, so a
        // free user is redirected in one request instead of ~15 s of
        // retries per chunk.
        if backend == .groq, let left = groqCoolingDown() {
            FileLogger.log("WhisperTranscriber: Groq rate-limited for another \(Int(left))s, routing \(audioURL.lastPathComponent) to OpenAI whisper-1")
            return try await transcribeSingleUnguarded(audioURL: audioURL, apiKey: apiKey,
                                                       offsetMs: offsetMs, mode: mode,
                                                       initialPrompt: initialPrompt, backend: .openai)
        }
        // Groq exposes only one Whisper variant per request, the
        // diarize-aware OpenAI endpoint doesn't exist there, so we
        // pin the model by backend rather than by mode. The pipeline
        // currently always passes `.single` regardless of provider
        // (FluidAudio decides WHO), so this doesn't change behaviour.
        let model: String = (backend == .openai && mode == .diarize)
            ? modelDiarize
            : backend.modelName

        // Resolve routing: if we have an active Supabase session we
        // ship the audio to our Cloudflare Worker, it holds the
        // OpenAI / Groq key server-side and gates by `app_metadata.tier`.
        // Otherwise we hit OpenAI directly with the user's local
        // key (the legacy path; still used during sign-out / dev).
        let route = try await Self.resolveRoute(apiKey: apiKey, backend: backend)

        let boundary = "----CorderWhisperBoundary-\(UUID().uuidString)"
        guard let endpointURL = URL(string: route.endpoint) else {
            throw WhisperError.network("bad transcription endpoint: \(route.endpoint)")
        }
        var req = URLRequest(url: endpointURL)
        req.httpMethod = "POST"
        req.setValue(route.authHeader, forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        // Report this chunk's audio length so the Worker can meter monthly
        // cloud usage per tier. Best-effort: 0 means "don't count", the
        // server fails open and never blocks on a missing/zero value.
        let chunkSec = (try? audioDurationSeconds(audioURL: audioURL)) ?? 0
        if chunkSec > 0 {
            req.setValue(String(Int(chunkSec.rounded())), forHTTPHeaderField: "X-Corder-Audio-Sec")
        }
        req.timeoutInterval = 600

        var body = Data()
        func appendFormField(name: String, value: String) {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(value)\r\n".data(using: .utf8)!)
        }
        func appendFileField(name: String, filename: String, contentType: String, data: Data) {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(name)\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
            body.append("Content-Type: \(contentType)\r\n\r\n".data(using: .utf8)!)
            body.append(data)
            body.append("\r\n".data(using: .utf8)!)
        }

        let audioBytes = try Data(contentsOf: audioURL)
        appendFileField(name: "file",
                        filename: audioURL.lastPathComponent,
                        contentType: "audio/wav",
                        data: audioBytes)
        appendFormField(name: "model", value: model)
        appendFormField(name: "response_format", value: "verbose_json")
        // verbose_json sometimes omits segment-level breakdowns unless we
        // explicitly ask for them via timestamp_granularities. Word-level
        // timings are requested alongside: they are the acoustic truth the
        // multi-speaker attribution keys off (each word lands on the
        // diarizer's span that covers it), replacing the second-ASR re-lay.
        appendFormField(name: "timestamp_granularities[]", value: "segment")
        appendFormField(name: "timestamp_granularities[]", value: "word")
        if let prompt = initialPrompt, !prompt.isEmpty {
            appendFormField(name: "prompt", value: prompt)
        }
        // Forced language (ISO-639-1) when the user pinned one. Empty =
        // let Whisper auto-detect. Read directly off AppSettings (a
        // nonisolated UserDefaults read) rather than threading it through
        // five chunking call-frames. Stops the Russian→Ukrainian drift.
        let forcedLang = WhisperTranscriber.languageOverride ?? AppSettings.transcriptionLanguage
        if !forcedLang.isEmpty {
            appendFormField(name: "language", value: forcedLang)
        }
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        req.httpBody = body

        // Retry rate-limit hits (429) with exponential backoff. OpenAI
        // Tier 1 limits audio API to 3 RPM; with two parallel tracks
        // and per-track chunking, our dual-track flow can fire 4-6
        // requests in one second and instantly trip the limiter. Real
        // billing exhaustion (402, or 429 with body.error.code
        // == "insufficient_quota") still throws immediately via
        // throwIfBilling so we don't waste retries on a dead key.
        var data = Data()
        var resp: URLResponse?
        let maxAttempts = 5
        var dropRetries = 0
        for attempt in 1...maxAttempts {
            let d: Data, r: URLResponse
            do {
                (d, r) = try await NetworkPolicy.data(for: req, channel: .cloudTranscription, session: Self.transcribeSession)
            } catch let err as URLError where (err.code == .networkConnectionLost || err.code == .timedOut) && dropRetries < 2 && attempt < maxAttempts {
                // A dropped connection on a multi-MB POST (Wi-Fi blip, sleep)
                // used to leave the loop at once and push the chunk to the
                // local fallback, failing the track when no model is on disk.
                dropRetries += 1
                let wait = Double(dropRetries * 2) * Double.random(in: 0.5...1.5)
                FileLogger.log("WhisperTranscriber: \(err.code == .timedOut ? "timed out" : "connection lost"), retry \(dropRetries)/2 after \(String(format: "%.1f", wait))s")
                try await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                continue
            }
            data = d
            resp = r
            let status = (r as? HTTPURLResponse)?.statusCode ?? 0
            let bodyText = String(data: d, encoding: .utf8) ?? ""
            let isRateLimit = (status == 429) && !bodyText.contains("insufficient_quota")
            // Transient upstream/proxy errors (Cloudflare Worker cold start,
            // OpenAI 5xx blip) were treated as PERMANENT and failed the
            // meeting. Retry them with the same backoff as 429.
            let isTransientServer = (status == 502 || status == 503 || status == 504)
                || (status == 500 && bodyText.isEmpty)
            if !isRateLimit && !isTransientServer { break }
            // Retry-After (seconds; the Worker forwards Groq's / OpenAI's
            // header). A per-minute limit says a few seconds and is worth
            // waiting out; the hourly audio cap says minutes, and waiting
            // for that would idle the meeting while the fallback model
            // sits unused, so anything beyond 20 s on Groq skips the
            // ladder and goes straight to the fallback below, remembering
            // the wait so the next chunks don't knock at all.
            let headerWait = (r as? HTTPURLResponse)?
                .value(forHTTPHeaderField: "Retry-After")
                .flatMap(Double.init) ?? 0
            if isRateLimit, backend == .groq, headerWait > 20 {
                markGroqCooldown(seconds: headerWait)
                FileLogger.log("WhisperTranscriber: Groq 429 with Retry-After \(Int(headerWait))s, not waiting, falling back")
                break
            }
            if attempt == maxAttempts {
                if isRateLimit, backend == .groq { markGroqCooldown(seconds: max(60, headerWait)) }
                break
            }
            // Otherwise exponential backoff (1s, 2s, 4s, 8s), never longer
            // than 30 s for a single wait whatever the header says.
            // ±50 % jitter so clients that hit the same Worker cold start
            // don't all come back on the same second.
            let waitSec = min(30, max(headerWait, pow(2.0, Double(attempt - 1)) * Double.random(in: 0.5...1.5)))
            FileLogger.log("WhisperTranscriber: \(status) \(isRateLimit ? "rate-limit" : "transient server"), retry \(attempt)/\(maxAttempts - 1) after \(waitSec)s")
            try await Task.sleep(nanoseconds: UInt64(waitSec * 1_000_000_000))
        }
        try throwIfBilling(http: resp, data: data)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
            let bodyText = String(data: data, encoding: .utf8) ?? ""
            // GROQ RATE-LIMIT → OpenAI whisper-1 FALLBACK. Our Groq key is on
            // the shared free tier, which caps audio-seconds-per-hour; a busy
            // hour 429s (rate-limit, NOT billing/insufficient_quota) and used to
            // just fail the meeting after the retries above. Retry THIS chunk
            // once via OpenAI whisper-1 so the transcript still completes. Only
            // groq→openai (openai never re-falls, no loop). The Worker allows
            // /transcribe/whisper for paid tiers (metered under the same cloud
            // cap); a Free user's fallback 403s and drops through to the local /
            // upsell handling below, so cost stays bounded. whisper-1 is an OLDER
            // model that hallucinates more (see Hallucinations.swift, tuned for
            // its silence artefacts), acceptable as a rare overflow backstop.
            if backend == .groq, status == 429, !bodyText.contains("insufficient_quota") {
                FileLogger.log("WhisperTranscriber: Groq 429 rate-limit exhausted → OpenAI whisper-1 fallback for this chunk")
                return try await transcribeSingleUnguarded(audioURL: audioURL, apiKey: apiKey,
                                                           offsetMs: offsetMs, mode: mode,
                                                           initialPrompt: initialPrompt, backend: .openai)
            }
            FileLogger.log("WhisperTranscriber: HTTP \(status), \(bodyText.prefix(300))")
            // Worker's tier-gate (403 + "tier required") is a known
            // expected condition for free-tier users who somehow ended
            // up with a cloud-provider preference (legacy account
            // downgrade, manual UserDefaults edit). Surface a dedicated
            // error case so the pipeline can fall back to whisperLocal
            // silently instead of treating it as a real failure.
            // Same silent-fallback path for the server-side monthly cap
            // backstop ("monthly_limit"): the Worker says this paid user is
            // over their hidden cloud-hours cap, so use the on-device model
            // for the rest of the month instead of failing the meeting.
            if status == 403 && (bodyText.lowercased().contains("tier required")
                                 || bodyText.lowercased().contains("monthly_limit")) {
                throw WhisperError.tierRequired
            }
            throw WhisperError.apiFailure(status: status, body: bodyText)
        }

        let parsed = try parseVerboseJSON(data: data, mode: mode)
        let timedWords = parsed.reduce(0) { $0 + ($1.words?.count ?? 0) }
        FileLogger.log("WhisperTranscriber: produced \(parsed.count) turns (\(timedWords) timed words) from \(audioURL.lastPathComponent)")
        guard offsetMs != 0 else { return parsed }
        return parsed.map { $0.shifted(by: offsetMs) }
    }

    // MARK: - Response parsing

    /// Decode OpenAI's `verbose_json` into `[GeminiTranscriber.Turn]`.
    /// Shape (relevant fields):
    ///   { "text": "...", "segments": [
    ///       { "id": 0, "start": 0.0, "end": 4.2, "text": "...",
    ///         "speaker": "speaker-1" /* diarize only */ } ] }
    /// `start` / `end` are seconds (Double). We round to ms.
    /// For `.single` mode every speaker label is forced to `"user"`.
    /// For `.diarize` mode we trust whatever the model put in `speaker`,
    /// falling back to `"speaker-1"` so downstream label remapping
    /// always has something to key on.
    private static func parseVerboseJSON(data: Data, mode: WMode) throws -> [GeminiTranscriber.Turn] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw WhisperError.parse("non-JSON response")
        }
        // Language Whisper auto-detected for THIS chunk (verbose_json top
        // level). Fed into the active tally so the pipeline can catch a
        // chunk that drifted to another language and got translated.
        let detectedLang = ((json["language"] as? String) ?? "")
            .lowercased().trimmingCharacters(in: .whitespaces)
        // If `segments` is missing the model returned text-only verbose
        // JSON (no per-segment breakdown). Fall back to one turn covering
        // the whole clip so we don't silently lose the transcript.
        guard let segs = json["segments"] as? [[String: Any]] else {
            if let text = (json["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !text.isEmpty {
                let durationSec = (json["duration"] as? Double) ?? 0
                let endMs = Int64(durationSec * 1000)
                FileLogger.log("WhisperTranscriber: response had no segments, collapsing to one turn")
                languageTally?.add(detectedLang, weight: 1)
                let label = (mode == .single) ? "user" : "speaker-1"
                return [.init(speakerLabel: label, startMs: 0, endMs: endMs, text: text)]
            }
            throw WhisperError.parse("response missing segments + text")
        }

        // Top-level `words` (present when timestamp_granularities[] asked
        // for "word"): {word, start, end} in seconds, in reading order.
        // Each word is attached to the segment whose span contains its
        // midpoint; both lists are sorted, so a single forward walk does
        // it. A word that falls between two segments (float rounding at a
        // boundary) goes to the next one.
        let rawWords: [(text: String, startMs: Int64, endMs: Int64)] =
            ((json["words"] as? [[String: Any]]) ?? []).compactMap { w in
                guard let text = (w["word"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !text.isEmpty,
                      let st = w["start"] as? Double else { return nil }
                let en = (w["end"] as? Double) ?? st
                return (text, Int64(st * 1000), Int64(max(st, en) * 1000))
            }
        var wordCursor = 0
        // Time-anchored pairing (a word belongs to the segment whose span
        // holds its midpoint) with a TEXT correction at each boundary.
        // Boundary stamps are loose in both directions: a segment's last
        // word is often stamped past its end, the next segment's first word
        // before it. The words are the segment texts' tokens, so a boundary
        // word is settled by comparing it with this segment's last token
        // and the next segment's first. Pairing purely by token COUNT was
        // tried and cascades: Groq's word list and the segment texts
        // disagree in count now and then (numbers, hyphens, a 3-token
        // segment carrying 40 words) and once shifted every later segment
        // held its neighbour's words. Time anchoring cannot drift.
        func norm(_ s: String) -> String {
            let lowered = s.lowercased().replacingOccurrences(of: "ё", with: "е")
            return String(String.UnicodeScalarView(
                lowered.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }))
        }
        func tokens(_ i: Int) -> [String] {
            ((segs[i]["text"] as? String) ?? "")
                .split(whereSeparator: { $0.isWhitespace })
                .map { norm(String($0)) }
        }

        var out: [GeminiTranscriber.Turn] = []
        out.reserveCapacity(segs.count)
        for (idx, s) in segs.enumerated() {
            let text = (s["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let startSec = (s["start"] as? Double) ?? 0
            let endSec = (s["end"] as? Double) ?? startSec
            let segStartMs = Int64(startSec * 1000)
            let segEndMs = Int64(endSec * 1000)
            // Consume this segment's words regardless of whether the
            // segment is kept, so a dropped hallucination can't shift the
            // words of every later segment.
            let isLast = idx == segs.count - 1
            var segWords: [GeminiTranscriber.Turn.Word] = []
            while wordCursor < rawWords.count {
                let w = rawWords[wordCursor]
                let mid = (w.startMs + w.endMs) / 2
                if !isLast, mid > segEndMs { break }
                segWords.append(.init(text: w.text, startMs: w.startMs, endMs: w.endMs))
                wordCursor += 1
            }
            if !isLast {
                let mine = tokens(idx)
                let next = tokens(idx + 1)
                // Pull in the word stamped just past the end when it IS this
                // segment's last token (and not the next one's first).
                if let lastTok = mine.last, wordCursor < rawWords.count, segWords.count < mine.count {
                    let w = rawWords[wordCursor]
                    let n = norm(w.text)
                    if !n.isEmpty, n == lastTok, n != next.first, w.startMs <= segEndMs + 1000 {
                        segWords.append(.init(text: w.text, startMs: w.startMs, endMs: w.endMs))
                        wordCursor += 1
                    }
                }
                // Give back a trailing word stamped early that IS the next
                // segment's first token (and not this one's last).
                if let firstNext = next.first, let lastW = segWords.last {
                    let n = norm(lastW.text)
                    if !n.isEmpty, n == firstNext, n != mine.last, lastW.startMs >= segEndMs - 1000 {
                        segWords.removeLast()
                        wordCursor -= 1
                    }
                }
            }
            guard !text.isEmpty else { continue }
            guard !Hallucinations.isHallucination(text) else {
                FileLogger.log("WhisperTranscriber: dropping hallucination: \(text)")
                continue
            }
            let speaker: String
            switch mode {
            case .single:
                speaker = "user"
            case .diarize:
                speaker = (s["speaker"] as? String)?
                    .trimmingCharacters(in: .whitespaces).nilIfEmpty
                    ?? "speaker-1"
            }
            // Keep only words that START plausibly inside the segment (the
            // boundary slack above is 1 s). Ends are left alone even when
            // they reach far past the segment: an inflated end is the
            // pause-absorbing DTW artefact that retimeWordsByEnergy fixes
            // downstream, and it needs the real span to do so.
            let fitted = segWords.filter { $0.startMs >= segStartMs - 1000 && $0.startMs <= segEndMs + 1000 }
            out.append(GeminiTranscriber.Turn(
                speakerLabel: speaker,
                startMs: segStartMs,
                endMs: segEndMs,
                text: text,
                words: fitted.isEmpty ? nil : fitted))
        }
        // Weight this chunk's detected language by the turns it produced, so
        // a long Russian chunk outvotes a short mis-detected English one.
        if let tally = languageTally {
            tally.add(detectedLang, weight: out.count)
            FileLogger.log("WhisperTranscriber: chunk detected language='\(detectedLang.isEmpty ? "?" : detectedLang)' (\(out.count) turns)")
        }
        return out
    }

    // MARK: - Hallucination filter

    // Hallucination filtering lives in the shared `Hallucinations` helper.

    // MARK: - Audio helpers

    private static func audioDurationSeconds(audioURL: URL) throws -> Double {
        let file = try AVAudioFile(forReading: audioURL)
        let sr = file.processingFormat.sampleRate
        guard sr > 0 else { return 0 }
        return Double(file.length) / sr
    }

    /// Same slice routine as `GeminiTranscriber.sliceWav`, copied locally
    /// to keep this provider self-contained (the Gemini one is private).
    /// Slices the input WAV into `chunkSeconds`-long pieces; the last
    /// piece may be shorter. Returns absolute file URLs paired with the
    /// time offset (in ms) on the original timeline.
    /// Boundaries are placed on the QUIETEST 100 ms window within the last
    /// `chunkCutSearchSec` of each nominal chunk, never blindly at the byte
    /// budget: a cut through a word loses that word and often the sentence
    /// around it on BOTH sides (no overlap between chunks). On a
    /// VAD-concatenated file the inserted joins are exact silence, so the
    /// cut lands between utterances.
    nonisolated private static func sliceWav(audioURL: URL, into dir: URL, chunkSeconds: Double) throws -> [(url: URL, offsetMs: Int64)] {
        let inFile = try AVAudioFile(forReading: audioURL)
        let format = inFile.processingFormat
        let totalFrames = inFile.length
        let sampleRate = format.sampleRate
        let chunkFrames = AVAudioFramePosition(sampleRate * chunkSeconds)
        let rmsHop = max(1, Int(sampleRate * 0.1))
        let rms = quietnessProfile(file: inFile, hopFrames: rmsHop)

        func cutPoint(nominal: AVAudioFramePosition, from start: AVAudioFramePosition) -> AVAudioFramePosition {
            guard !rms.isEmpty else { return nominal }
            let searchFrames = AVAudioFramePosition(sampleRate * chunkCutSearchSec)
            // Never shrink a chunk below half its budget hunting for silence.
            let lo = max(start + chunkFrames / 2, nominal - searchFrames)
            let loIdx = Int(lo) / rmsHop, hiIdx = min(rms.count - 1, Int(nominal) / rmsHop)
            guard hiIdx > loIdx else { return nominal }
            var best = hiIdx, bestVal = Float.greatestFiniteMagnitude
            for k in loIdx...hiIdx where rms[k] < bestVal { bestVal = rms[k]; best = k }
            return AVAudioFramePosition(best) * AVAudioFramePosition(rmsHop)
        }

        var out: [(url: URL, offsetMs: Int64)] = []
        var pos: AVAudioFramePosition = 0
        var idx = 0
        while pos < totalFrames {
            let remaining = totalFrames - pos
            var n = AVAudioFrameCount(min(chunkFrames, remaining))
            if remaining > chunkFrames {
                let cut = cutPoint(nominal: pos + chunkFrames, from: pos)
                if cut > pos { n = AVAudioFrameCount(cut - pos) }
            }
            inFile.framePosition = pos
            guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n) else { break }
            try inFile.read(into: buf, frameCount: n)
            let chunkURL = dir.appendingPathComponent("wchunk-\(idx).wav")
            let outFile = try AVAudioFile(forWriting: chunkURL,
                                          settings: format.settings,
                                          commonFormat: format.commonFormat,
                                          interleaved: format.isInterleaved)
            try outFile.write(from: buf)
            let offsetMs = Int64(Double(pos) / sampleRate * 1000.0)
            out.append((url: chunkURL, offsetMs: offsetMs))
            pos += AVAudioFramePosition(n)
            idx += 1
        }
        return out
    }

    /// Per-hop RMS over the whole file, streamed in bounded reads (never the
    /// whole file in memory), all channels averaged. Leaves the file's
    /// read position at 0. Empty on any read failure, which makes the
    /// slicer fall back to plain budget cuts.
    nonisolated private static func quietnessProfile(file: AVAudioFile, hopFrames: Int) -> [Float] {
        let format = file.processingFormat
        let block: AVAudioFrameCount = 1 << 16
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: block) else { return [] }
        var out: [Float] = []
        out.reserveCapacity(Int(file.length) / hopFrames + 1)
        var acc: Float = 0
        var accN = 0
        file.framePosition = 0
        while file.framePosition < file.length {
            do { try file.read(into: buf, frameCount: block) } catch { break }
            let n = Int(buf.frameLength)
            guard n > 0, let chans = buf.floatChannelData else { break }
            let chCount = Int(format.channelCount)
            for i in 0..<n {
                var s: Float = 0
                for c in 0..<chCount { let v = chans[c][i]; s += v * v }
                acc += s / Float(chCount)
                accN += 1
                if accN == hopFrames {
                    out.append(sqrtf(acc / Float(accN)))
                    acc = 0; accN = 0
                }
            }
        }
        if accN > 0 { out.append(sqrtf(acc / Float(accN))) }
        file.framePosition = 0
        return out
    }

    // MARK: - Errors / network

    /// Own session for uploads: `URLSession.shared` has a 7-day resource
    /// timeout, so a connection that trickles bytes (never idle long enough
    /// for the per-request timeout) held the single Whisper permit, and with
    /// it every meeting's transcription, indefinitely.
    nonisolated static let transcribeSession: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 120
        c.timeoutIntervalForResource = 15 * 60
        c.waitsForConnectivity = false
        return URLSession(configuration: c, delegate: PolicyRedirectDelegate(), delegateQueue: nil)
    }()

    private static func isNetworkError(_ err: URLError) -> Bool {
        switch err.code {
        case .notConnectedToInternet,
             .networkConnectionLost,
             .timedOut,
             .cannotFindHost,
             .cannotConnectToHost,
             .dataNotAllowed,
             .dnsLookupFailed,
             .internationalRoamingOff,
             .cannotLoadFromNetwork,
             .secureConnectionFailed,          // captive portal (hotel Wi-Fi)
             .serverCertificateUntrusted:
            return true
        default:
            return false
        }
    }

    /// Surface 402 / "insufficient_quota" as a typed billing error
    /// so the UI can show "OpenAI quota exhausted" instead of a raw
    /// 4xx. Plain 429 is NOT billing (rate-limit, retried in
    /// `postChunk`). Only 402, 401, or a body whose `error.code`
    /// literally equals "insufficient_quota" trips this.
    private static func throwIfBilling(http: URLResponse?, data: Data) throws {
        guard let h = http as? HTTPURLResponse else { return }
        let body = String(data: data, encoding: .utf8) ?? ""
        if h.statusCode == 402 {
            FileLogger.log("WhisperTranscriber: 402 body, \(body.prefix(500))")
            throw WhisperError.quotaOrBilling("OpenAI quota exhausted (402). Top up the API project's billing.")
        }
        // Strict check, only treat body as billing when it carries the
        // OpenAI-defined error code "insufficient_quota". The previous
        // loose `body.contains(...)` matched help-text references to
        // the same string in unrelated errors.
        if isInsufficientQuotaBody(body) {
            FileLogger.log("WhisperTranscriber: insufficient_quota, \(body.prefix(500))")
            throw WhisperError.quotaOrBilling("OpenAI quota exhausted. Top up the API project's billing.")
        }
        if h.statusCode == 401 {
            FileLogger.log("WhisperTranscriber: 401 body, \(body.prefix(500))")
            throw WhisperError.quotaOrBilling("OpenAI API key rejected (401). Check ~/.config/corder/openai_key.")
        }
    }

    /// True iff the response JSON has `error.code == "insufficient_quota"`.
    /// Avoids false-positives from message text mentioning the literal.
    private static func isInsufficientQuotaBody(_ body: String) -> Bool {
        guard let data = body.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let err = json["error"] as? [String: Any],
              let code = err["code"] as? String else {
            return false
        }
        return code == "insufficient_quota"
    }

    // MARK: - API key

    /// Legacy `~/.config/corder/openai_key` and `$OPENAI_API_KEY`
    /// reads are gone, production goes through the Cloudflare
    /// Worker proxy (`/transcribe/whisper`) with the user's Supabase
    /// JWT. Returning nil here funnels every direct-to-OpenAI code
    /// path into the existing noKey fallback that re-routes the run
    /// to `whisperLocal`. We keep the property so call-sites stay
    /// stable.
    static var apiKey: String? { nil }

    /// Route resolver: prefer the Cloudflare Worker proxy (server
    /// key, JWT auth, tier-gated) when the user is signed in.
    /// Otherwise the legacy direct-to-OpenAI path with whichever
    /// local key the caller already loaded.
    private struct Route {
        let endpoint: String
        let authHeader: String
    }
    private static func resolveRoute(apiKey: String, backend: Backend = .openai) async throws -> Route {
        let jwt = try await Self.currentJWT()
        if !jwt.isEmpty {
            return Route(endpoint: backend.proxyPath, authHeader: "Bearer \(jwt)")
        }
        // No-session fallback: only `openai` keeps a direct path with a
        // user-supplied key. `groq` always goes through the worker
        // we don't ship a local Groq-key field on purpose (key hygiene).
        return Route(endpoint: backend.directEndpoint, authHeader: "Bearer \(apiKey)")
    }

    /// Pulls the current Supabase access token off the main actor.
    /// The Supabase SDK's session accessor is async; we wrap in
    /// `try?` so a signed-out build just returns "".
    private static func currentJWT() async throws -> String {
        // The ASYNC session accessor refreshes an expired access token before
        // returning; `currentSession` hands back whatever is in memory, and
        // after an hour idle that token is dead — the Worker then 401s the
        // proxy call (same stale-capture bug as ShareService, 2026-09-08).
        // Signed out → throws → "".
        //
        // A refresh that fails for a transient reason (offline, DNS, 5xx,
        // the Mac just woke up) while the user IS signed in is a network
        // error, not "no key": it used to become "" and surface as "OpenAI
        // API key is not configured" (or a 401 "billing" off the direct
        // route), and the meeting was never retried when the network came
        // back. `.network` is what NetworkMonitor retries.
        do {
            return try await SupabaseClientHolder.shared.auth.session.accessToken
        } catch {
            let hasIdentity = AppSettings.isSignedIn || SupabaseClientHolder.shared.auth.currentUser != nil
            if hasIdentity && !AuthSessionLoss.isDefinitive(error) {
                throw WhisperError.network("No internet connection: couldn't refresh the sign-in (\(error.localizedDescription)).")
            }
            return ""
        }
    }
    private static func hasSupabaseSession() async throws -> Bool {
        try await !Self.currentJWT().isEmpty
    }
}

/// Process-wide concurrency gate for Whisper API calls. OpenAI Tier 1
/// audio TPM ceiling is low enough that dual-track + chunking blows
/// it on the first burst of parallel requests. Serialising to one
/// in-flight at a time costs ~2 seconds per chunk but keeps every
/// chunk under the limiter. After the org auto-upgrades to Tier 2
/// (≥ $50 cumulative spend) the cap rises ~10× and this gate can be
/// relaxed or removed.
actor WhisperInflightLimiter {
    private let semaphore: AsyncSemaphore
    init(maxConcurrent: Int) {
        self.semaphore = AsyncSemaphore(value: maxConcurrent)
    }
    func run<T>(_ work: () async throws -> T) async rethrows -> T {
        await semaphore.wait()
        // Release the permit STRUCTURALLY (awaited), not in a detached
        // `Task`. The old `defer { Task { … } }` released asynchronously
        // after `run` returned, so a back-to-back caller could reach
        // `wait()` before the prior `signal()` Task was scheduled, briefly
        // exceeding maxConcurrent=1, the exact TPM gate this exists to hold.
        do {
            let result = try await work()
            await semaphore.signal()
            return result
        } catch {
            await semaphore.signal()
            throw error
        }
    }
}

/// Async-friendly counting semaphore.
actor AsyncSemaphore {
    private var permits: Int
    private var waiters: [CheckedContinuation<Void, Never>] = []
    init(value: Int) { self.permits = value }
    func wait() async {
        if permits > 0 { permits -= 1; return }
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            waiters.append(cont)
        }
    }
    func signal() {
        if let next = waiters.first {
            waiters.removeFirst()
            next.resume()
        } else {
            permits += 1
        }
    }
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

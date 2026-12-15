import Foundation
import AVFoundation
@preconcurrency import WhisperKit

/// Local on-device Whisper provider (stage 3 of the Whisper integration).
///
/// Uses Argmax's WhisperKit (Core ML under the hood) so a transcript costs
/// $0/hour after the one-time model download. Apple Silicon only, the
/// underlying Core ML packages don't have Intel-compatible artefacts and
/// rolling our own would defeat the point of "drop in WhisperKit and ship".
/// Intel callers get a graceful fallback at the pipeline level (see
/// `TranscriptionPipeline.geminiRawTurns`).
///
/// Contract mirrors `WhisperTranscriber.transcribe(audioURL:mode:initialPrompt:)`:
///   • Returns `[GeminiTranscriber.Turn]` so the rest of the pipeline
///     (forced alignment, diarize-first re-labeling) is provider-agnostic.
///   • Reuses the same `VoiceActivityDetector` pre-pass and hallucination
///     filter as the cloud Whisper provider.
///   • Mode `.single` labels every segment as "user" (mic track).
///   • Mode `.diarize` is NOT supported here, WhisperKit ships a CRF VAD
///     but no diarization. The pipeline already runs FluidAudio downstream
///     for WHO on the system track, so we hand back `.single` labels and
///     let the existing diarize-first re-labeling do its job.
///
/// Model: a multilingual ~1.5 GB Whisper turbo Core ML bundle, downloaded
/// on first use into `AppPaths.modelsDir`. Download is resumable (HTTP
/// range), so a partial fetch on a previous launch picks up where it left
/// off. Progress is broadcast via `downloadProgress` AsyncStream for the
/// (future) UI toast/modal.
@MainActor
enum LocalWhisperTranscriber {

    enum WMode {
        case single   // one speaker label "user", only supported mode
        case diarize  // not supported locally (see file header)
    }

    /// One WhisperKit Core ML bundle the user can pick. Sizes are
    /// approximate (HuggingFace download size, decompressed Core ML
    /// packages on disk are a touch larger). The string raw value
    /// matches the directory WhisperKit creates under
    /// `<downloadBase>/argmaxinc/whisperkit-coreml/<repoName>/`.
    /// Pinned with `exact:` in Package.swift: `decodeChunked` leans on
    /// WhisperKit internals (VADAudioChunker, seek offsets), so a silent
    /// minor bump could change decoding. Logged with every decode summary.
    static let whisperKitVersion = "1.0.0"

    enum Variant: String, CaseIterable {
        /// OpenAI Whisper large-v3-turbo (the September 2024 release: the
        /// large-v3 encoder with a 4-layer decoder), the default on-device
        /// model and the same model family the cloud path runs on Groq.
        /// In WhisperKit's naming this is `large-v3-v20240930`; the `_turbo`
        /// SUFFIX there means Argmax's compressed variant of whatever model
        /// precedes it, NOT OpenAI's turbo. Until 0.15.75 Corder loaded
        /// `openai_whisper-large-v3_turbo` believing it was turbo: that is
        /// the FULL large-v3 with a 32-layer decoder (config.json
        /// `decoder_layers: 32`, 1.7 GB TextDecoder), which is why on-device
        /// decoding ran 5 to 10 times slower than whisper.cpp with the real
        /// turbo. See `largeV3` below.
        case turbo = "openai_whisper-large-v3-v20240930_turbo"
        /// Same turbo model, further compressed by Argmax (626 MB on disk).
        /// Candidate for 8 GB Macs; admin-only until measured.
        case turboCompact = "openai_whisper-large-v3-v20240930_626MB"
        /// The full large-v3 (32-layer decoder) that shipped as "Turbo" up to
        /// 0.15.74. Kept selectable for admins (A/B against `turbo`) and so a
        /// folder already on disk still resolves; it is NOT a default anymore.
        case largeV3 = "openai_whisper-large-v3_turbo"

        /// Display name shown in the (admin-only) picker / download button.
        var label: String {
            switch self {
            case .turbo: return "Whisper Turbo"
            case .turboCompact: return "Whisper Turbo compact"
            case .largeV3: return "Whisper Large v3 (full, legacy)"
            }
        }
        /// Human-readable approximate download size (HuggingFace).
        var sizeLabel: String {
            switch self {
            case .turbo: return "1.5 GB"
            case .turboCompact: return "600 MB"
            case .largeV3: return "3 GB"
            }
        }
        /// Integer MB for sorting / UI conditionals.
        var sizeMB: Int {
            switch self {
            case .turbo: return 1555
            case .turboCompact: return 596
            case .largeV3: return 3000
            }
        }
    }

    enum LocalWhisperError: Error, LocalizedError {
        case notAvailableOnIntel
        case modelNotReady
        case missingFile(String)
        case diarizeNotSupported
        case transcribeFailed(String)
        /// The on-disk model failed to load on BOTH encoders (a corrupt or
        /// partially-downloaded bundle) and has just been wiped. The
        /// `transcribe` entry catches this to re-download + retry the load once
        /// so the meeting self-heals instead of landing in `.failed`.
        case modelCorruptWiped(String)
        /// The model couldn't COMPILE within budget (a slow Mac's cold compile,
        /// not corruption). The model is kept; the load is still progressing in
        /// the background. Distinct from `modelCorruptWiped` so callers can wait
        /// for the in-flight compile instead of treating it as corruption.
        case modelLoadTimedOut
        /// The ~1.5 GB model download itself failed (flaky wifi, CDN hiccup,
        /// disk full) after a resumable retry. Carries a connection-aware
        /// message so the toast points at the network instead of a generic
        /// "send a report"; the partial bytes are resumable on the next attempt.
        case modelDownloadFailed(String)

        var errorDescription: String? {
            switch self {
            case .notAvailableOnIntel:
                return "Local Whisper is only available on Apple Silicon Macs."
            case .modelNotReady:
                return "Local Whisper model isn't ready yet, it needs to download (~1.5 GB) first."
            case .missingFile(let p):
                return "Audio file missing at \(p)."
            case .diarizeNotSupported:
                return "Local Whisper doesn't support diarize mode, pipeline should route .diarize through Gemini."
            case .transcribeFailed(let msg):
                return "Local Whisper failed: \(msg)"
            case .modelCorruptWiped:
                return "The on-device model was incomplete and has been removed; it re-downloads automatically."
            case .modelLoadTimedOut:
                return "The on-device model is still preparing (first-time compile). It will finish shortly."
            case .modelDownloadFailed:
                return "Couldn't download the on-device model. Check your connection, Corder retries automatically."
            }
        }

        /// True when the on-device model genuinely could NOT run on THIS Mac
        /// (slow/old hardware whose cold compile never landed, a corrupt bundle
        /// a re-download couldn't fix, or an init failure), i.e. the cases
        /// where a cloud fallback is the right safety net. NOT the logic errors
        /// (`diarizeNotSupported`, `missingFile`) or the Intel guard, which a
        /// cloud retry wouldn't fix and which are handled elsewhere.
        var isModelUnavailable: Bool {
            switch self {
            case .modelLoadTimedOut, .modelCorruptWiped, .transcribeFailed, .modelNotReady, .modelDownloadFailed:
                return true
            case .notAvailableOnIntel, .missingFile, .diarizeNotSupported:
                return false
            }
        }
    }

    // MARK: - Tunables

    /// Default (and only) variant. Turbo everywhere now, Whisper Small was
    /// dropped, including the old ≤8 GB-RAM auto-downgrade. Verified fine on
    /// an 8 GB Mac, so we no longer scale by RAM.
    nonisolated static var defaultVariant: Variant { .turbo }

    /// VAD pre-pass thresholds, mirror cloud Whisper. Talk-heavy meetings
    /// sail through unchanged; idle mic tracks get squeezed.
    private static let vadMinSavings: Double = 0.10
    private static let vadEmptyFloorMs: Int64 = 500
    /// Silence inserted between concatenated speech islands so Whisper still
    /// hears sentence boundaries, same value as the cloud path
    /// (`WhisperTranscriber.vadJoinGapMs`). The local pass used to butt the
    /// islands together (0 ms), which merges short replies into run-on
    /// segments and cuts windows mid-sentence.
    private static let vadJoinGapMs: Int64 = 250

    /// Lazily-initialised WhisperKit instance plus the variant it was
    /// loaded for, so a variant switch tears down the old pipe and
    /// reloads. Kept alive for the process lifetime per variant so we
    /// don't pay the Core ML compile cost twice for the same model.
    private static var pipe: WhisperKit?
    private static var pipeVariant: Variant?

    /// Single-flight guard for the WhisperKit init. Dual-track
    /// transcription calls `ensureModelReady` TWICE in parallel (mic +
    /// system track). `WhisperKit(cfg)` with `download: true` fetches
    /// the tokenizer sidecar at init; two concurrent inits race on the
    /// same `.incomplete` download in the same folder and corrupt each
    /// other, surfacing as `Required configuration file missing:
    /// tokenizer.json` or `"…tokenizer.json.<hash>.incomplete" couldn't
    /// be moved`. Funnelling both callers through one Task makes the
    /// second await the first instead of starting a competing download.
    private static var initTask: Task<Void, Error>?
    /// True when the in-flight `initTask` is a download-time PREWARM (long
    /// budget, no GPU fallback) vs a transcribe (short budget, GPU fallback).
    /// A second transcribe must NOT inherit a prewarm's ~40-min wait, but it
    /// MUST fully await another transcribe's load, starting its own GPU load
    /// alongside one already running crashes Metal (concurrent MPSGraph
    /// inference → SIGABRT). See the in-flight branch in `stageAndLoad`.
    private static var initTaskIsPrewarm = false
    /// Single-flight tokenizer staging. The prewarm and both tracks of a
    /// transcription reach `stageAndLoad` at the same moment on a fresh
    /// install; three concurrent `loadTokenizer` calls raced on the same
    /// `.incomplete` file ("couldn't be moved") and failed a new user's very
    /// first transcript (bug report #73, 0.15.132). Callers now await one task.
    private static var tokenizerTask: Task<Void, Error>?
    /// The GPU load a transcribe starts while a prewarm ANE compile is still
    /// running (see `stageAndLoad`). Shared so concurrent callers await one
    /// load instead of each starting their own.
    private static var gpuFallbackTask: Task<Void, Error>?

    /// Per-variant in-flight download progress (0.0…1.0). Read by the
    /// HTTP `/api/whisper-local/status` poll so the React DownloadButton
    /// can paint the green progress fill. Absent key = not downloading.
    /// `nonisolated(unsafe)` because the swifter routes (background
    /// thread) only READ this; writes are funnelled through `MainActor`
    /// in `ensureModelReady`.
    nonisolated(unsafe) private static var inflightProgress: [String: Double] = [:]
    /// Variants currently in the SILENT "preparing" phase: bytes are fully
    /// downloaded and we're staging the tokenizer / paying the one-time ANE
    /// Core ML compile (can take minutes on a slow Mac, no byte callbacks).
    /// Progress is pinned at 0.99 in this phase, so without this flag the UI
    /// shows a frozen "Downloading model · 99%" that reads as a stuck download.
    /// The frontend reads this to swap to a "Preparing model…" / indeterminate
    /// state instead. Guarded by the same `inflightLock`.
    nonisolated(unsafe) private static var inflightPreparing: Set<String> = []
    nonisolated(unsafe) private static var inflightLock = NSLock()

    nonisolated static func currentProgress(_ variant: Variant) -> Double? {
        inflightLock.lock(); defer { inflightLock.unlock() }
        return inflightProgress[variant.rawValue]
    }
    nonisolated static func isPreparing(_ variant: Variant) -> Bool {
        inflightLock.lock(); defer { inflightLock.unlock() }
        return inflightPreparing.contains(variant.rawValue)
    }
    nonisolated static func allInflight() -> [String: Double] {
        inflightLock.lock(); defer { inflightLock.unlock() }
        return inflightProgress
    }
    nonisolated private static func setProgress(_ variant: Variant, _ value: Double?) {
        inflightLock.lock()
        if let v = value { inflightProgress[variant.rawValue] = v }
        else { inflightProgress.removeValue(forKey: variant.rawValue) }
        // Any download/load transition can change what is on disk.
        filesCompleteCache.removeValue(forKey: variant.rawValue)
        inflightLock.unlock()
    }

    /// `modelFilesComplete` walks the whole model tree; /api/settings asks
    /// for it twice per request and the Library polls settings, so the
    /// answer is kept for a few seconds (and dropped on every progress
    /// change above, and when the model folder is wiped).
    nonisolated(unsafe) private static var filesCompleteCache: [String: (value: Bool, at: Date)] = [:]
    nonisolated static func invalidateModelFilesCache() {
        inflightLock.lock(); filesCompleteCache.removeAll(); inflightLock.unlock()
    }
    /// Mark/unmark the silent post-download "preparing" (tokenizer staging +
    /// ANE compile) phase. Paired with the 0.99 progress pin at the two call
    /// sites below.
    nonisolated private static func setPreparing(_ variant: Variant, _ on: Bool) {
        inflightLock.lock()
        if on { inflightPreparing.insert(variant.rawValue) }
        else { inflightPreparing.remove(variant.rawValue) }
        inflightLock.unlock()
    }

    // MARK: - Availability + model state

    /// Apple Silicon check. Core ML on Intel doesn't have the bf16 / ANE
    /// kernels these models rely on, so even if the package compiled the
    /// runtime cost would be unusable. Cheaper to fail fast. Marked
    /// `nonisolated` because it's a compile-time-constant arch check
    /// no state, no I/O, so the off-MainActor Swifter handlers can
    /// read it without hopping for a thread context switch.
    nonisolated static func isAvailable() -> Bool {
        #if arch(arm64)
        return true
        #else
        return false
        #endif
    }

    /// Local existence check, true iff the variant's model directory
    /// contains the minimal set of files WhisperKit needs to load
    /// offline. We check for the audio encoder / text decoder Core ML
    /// packages by name; presence of the folder alone isn't enough
    /// because a partial download leaves the folder empty.
    nonisolated static func isModelDownloaded(_ variant: Variant) -> Bool {
        // 1. If a download is currently in flight, we are not "ready"
        // by definition, even if WhisperKit has already materialised
        // some of the required `.mlmodelc` folders, they may still be
        // empty/incomplete. The old logic flipped to true the instant
        // those folders appeared and bounced the UI to "ready" while
        // the bytes were still streaming in.
        if currentProgress(variant) != nil { return false }
        return modelFilesComplete(variant)
    }

    /// The on-disk half of `isModelDownloaded`, ignoring the progress flag.
    /// That flag stays lit (0.99, "preparing") through the minutes-long
    /// compile AFTER the download finished, so a transcribe that arrives
    /// during the compile must not read it as "files missing".
    nonisolated static func modelFilesComplete(_ variant: Variant) -> Bool {
        inflightLock.lock()
        let cached = filesCompleteCache[variant.rawValue]
        inflightLock.unlock()
        if let cached, Date().timeIntervalSince(cached.at) < 5 { return cached.value }
        let value = scanModelFiles(variant)
        inflightLock.lock()
        filesCompleteCache[variant.rawValue] = (value, Date())
        inflightLock.unlock()
        return value
    }

    nonisolated private static func scanModelFiles(_ variant: Variant) -> Bool {
        let dir = modelFolderURL(variant)
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue else {
            return false
        }
        // 2. HuggingFace-Hub.swift writes `<file>.incomplete` markers
        // while it's downloading and removes them on success. If any
        // marker is still present anywhere in the model folder tree,
        // the download didn't finish.
        if let walker = fm.enumerator(at: dir, includingPropertiesForKeys: nil) {
            for case let url as URL in walker {
                if url.lastPathComponent.hasSuffix(".incomplete") { return false }
            }
        }
        // 3. Every variant publishes a full set of Core ML packages
        // and a config.json. Missing any of them = partial download.
        let required = [
            "AudioEncoder.mlmodelc",
            "TextDecoder.mlmodelc",
            "MelSpectrogram.mlmodelc",
            "config.json",
        ]
        for name in required {
            let url = dir.appendingPathComponent(name)
            if !fm.fileExists(atPath: url.path) { return false }
        }
        // 4. Each `.mlmodelc` package must contain a NON-EMPTY
        // `weights/weight.bin`. WhisperKit creates the package shell +
        // `model.mil` first, then streams the (large) weight blob in last, so
        // a download interrupted near the end leaves a package that LOOKS
        // complete (model.mil present, dir non-empty) but whose weights are
        // missing or zero-length. Core ML then fails the load with
        // "Could not open …/weights/weight.bin" on BOTH encoders and the
        // meeting fails. The old check only asserted the package dir was
        // non-empty, which a half-downloaded package passes. Validating the
        // weight blob here catches that corruption so the model re-downloads
        // instead of attempting a doomed load (and failing the recording).
        for name in ["AudioEncoder.mlmodelc", "TextDecoder.mlmodelc", "MelSpectrogram.mlmodelc"] {
            let pkg = dir.appendingPathComponent(name, isDirectory: true)
            let contents = (try? fm.contentsOfDirectory(atPath: pkg.path)) ?? []
            if contents.isEmpty { return false }
            let weight = pkg.appendingPathComponent("weights/weight.bin")
            let size = ((try? fm.attributesOfItem(atPath: weight.path))?[.size] as? Int) ?? 0
            if size <= 0 { return false }
        }
        return true
    }

    /// Concrete on-disk URL for the variant's model folder under
    /// `<modelsDir>/models/argmaxinc/whisperkit-coreml/<variant>/`.
    /// WhisperKit's `download(...)` helper preserves the HuggingFace
    /// repo path AND adds an extra `models/` segment under whatever you
    /// pass as `downloadBase`, so the final folder lives **two** levels
    /// deeper than `downloadBase`, not one. Reflect that here so
    /// `isModelDownloaded` finds the bytes WhisperKit just wrote, the
    /// earlier single-segment path silently mis-reported every download
    /// as incomplete and bounced the UI back to "Download model" the
    /// instant the (no-op fast) re-download returned.
    /// The best on-device model ALREADY downloaded, in descending
    /// quality order, or nil if none are present. Used to pick the
    /// offline-fallback model for a cloud transcribe that loses its
    /// connection mid-run, we can only fall back to a model that's
    /// already on disk (the network just dropped).
    nonisolated static func firstDownloadedVariant() -> Variant? {
        for v in [Variant.turbo, .turboCompact, .largeV3] where isModelDownloaded(v) {
            return v
        }
        return nil
    }

    /// Offline safety net for cloud users. Now just Turbo, Small (the old
    /// lighter fallback) was dropped, so the single on-device model doubles
    /// as the emergency fallback too.
    nonisolated static var offlineFallbackVariant: Variant { .turbo }

    /// Variant to use for a mid-run network-loss fallback: the offline model
    /// if it's on disk, else whatever IS downloaded.
    nonisolated static func fallbackVariant() -> Variant? {
        if isModelDownloaded(offlineFallbackVariant) { return offlineFallbackVariant }
        return firstDownloadedVariant()
    }

    /// Up to 0.15.74 the on-device model was the full large-v3 (3 GB on
    /// disk, see `Variant.largeV3`). Once the real turbo default is on disk
    /// and nobody picked the legacy model, its folder and HuggingFace download
    /// cache are dead weight on every Mac that updated, so they are reclaimed
    /// at launch and right after the prewarm download. An admin who picks
    /// `largeV3` again simply re-downloads it. Never runs while the default
    /// model is still downloading (the legacy model is the only one that could
    /// serve a transcript until then).
    nonisolated static func reclaimLegacyModelIfUnused() {
        let legacy = Variant.largeV3
        guard AppSettings.whisperLocalVariant != legacy,
              currentProgress(defaultVariant) == nil,
              isModelDownloaded(defaultVariant) else { return }
        let fm = FileManager.default
        let targets = [modelFolderURL(legacy), huggingFaceDownloadCacheURL(legacy)]
            .filter { fm.fileExists(atPath: $0.path) }
        guard !targets.isEmpty else { return }
        var bytes: Int64 = 0
        for url in targets {
            if let walker = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) {
                for case let file as URL in walker {
                    bytes += Int64((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
                }
            }
            try? fm.removeItem(at: url)
        }
        FileLogger.log("LocalWhisper: removed the legacy full large-v3 model (\(legacy.rawValue)), freed \(bytes / 1_000_000) MB")
    }

    nonisolated private static var downloadBaseURL: URL { AppPaths.modelsDir }
    nonisolated static func modelFolderURL(_ variant: Variant) -> URL {
        downloadBaseURL
            .appendingPathComponent("models", isDirectory: true)
            .appendingPathComponent("argmaxinc", isDirectory: true)
            .appendingPathComponent("whisperkit-coreml", isDirectory: true)
            .appendingPathComponent(variant.rawValue, isDirectory: true)
    }

    // MARK: - Public API

    /// Idempotent download + load for `variant`. Safe to call before
    /// every transcribe, when the model is already on disk it just
    /// spins up the WhisperKit instance (or no-ops if it's already
    /// running for THIS variant). Switching variants tears down the
    /// previous WhisperKit pipe and reloads. Progress is published to
    /// `currentProgress(variant)` so the React DownloadButton can poll.
    static func ensureModelReady(_ variant: Variant) async throws {
        try NetworkPolicy.require(.modelDownload)
        guard isAvailable() else { throw LocalWhisperError.notAvailableOnIntel }
        try FileManager.default.createDirectory(at: AppPaths.modelsDir,
                                                withIntermediateDirectories: true)

        // Wait out any in-flight prewarm download for the same variant
        // before kicking our own, otherwise the launch-time prefetch
        // and a fast post-record transcribe end up calling
        // `WhisperKit.download` concurrently and racing on the same
        // model folder.
        if !isModelDownloaded(variant), currentProgress(variant) != nil {
            FileLogger.log("LocalWhisper: \(variant.rawValue) prewarm in flight, waiting")
            // Wait on the prewarm download by STALL, not a flat timeout. A flat
            // 10-min cap abandoned a slow-but-PROGRESSING download and let the
            // on-demand path below start a SECOND concurrent WhisperKit.download
            // into the same folder, which raced to *.incomplete corruption on a
            // slow link. Instead we only give up if the prewarm makes NO
            // progress for 120 s (a genuinely stalled CDN/network), so a
            // legitimately slow download runs to completion on a single writer
            // and the transcription never spins forever on a wedged fetch.
            var lastProg = currentProgress(variant) ?? 0
            var lastAdvance = Date()
            // Heartbeat the download into the log. Bug reports are just this
            // log, and a user who gave up waiting produced NOTHING between
            // "prewarm in flight" and his cancel — so we couldn't tell a
            // 2 MB/s link from a stalled one, which is exactly what we needed
            // to know. One line per 10% (or per 15 s of silence) is enough to
            // reconstruct the wait afterwards.
            let waitStart = Date()
            var lastLoggedDecile = -1
            var lastLogAt = Date()
            while let p = currentProgress(variant) {
                // Download finished, the prewarm is compiling. The files are
                // complete; the single-flight load below coordinates with
                // the compile, so stop waiting on bytes that won't move.
                if isPreparing(variant), modelFilesComplete(variant) { break }
                if p > lastProg { lastProg = p; lastAdvance = Date() }
                let decile = Int(p * 10)
                if decile > lastLoggedDecile || Date().timeIntervalSince(lastLogAt) >= 15 {
                    lastLoggedDecile = decile
                    lastLogAt = Date()
                    FileLogger.log("LocalWhisper: waiting on prewarm \(Int(p * 100))% after \(Int(Date().timeIntervalSince(waitStart)))s")
                }
                if Date().timeIntervalSince(lastAdvance) >= 120 {
                    FileLogger.log("LocalWhisper: prewarm download stalled 120s (\(Int(lastProg * 100))%), proceeding without it")
                    break
                }
                try await Task.sleep(nanoseconds: 500_000_000)
            }
        }

        if !modelFilesComplete(variant) {
            FileLogger.log("LocalWhisper: model not on disk, downloading \(variant.rawValue) into \(downloadBaseURL.path)")
            setProgress(variant, 0.0)
            defer { setProgress(variant, nil) }
            @Sendable func doDownload() async throws {
                _ = try await WhisperKit.download(
                    variant: variant.rawValue,
                    downloadBase: downloadBaseURL,
                    useBackgroundSession: false,
                    progressCallback: { progress in
                        let f = progress.totalUnitCount > 0
                            ? max(0.0, min(1.0, progress.fractionCompleted))
                            : 0.0
                        setProgress(variant, f)
                    }
                )
            }
            do {
                try await doDownload()
            } catch {
                // One resumable retry. The HuggingFace cache keeps the partial
                // bytes, so a transient blip (flaky wifi, CDN hiccup) usually
                // completes on the second try without re-fetching what landed.
                // A second failure surfaces as a typed, connection-aware error
                // so the toast points at the network, not a generic bug report.
                FileLogger.log("LocalWhisper: download failed (\(variant.rawValue)), \(error); retrying once")
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                do {
                    try await doDownload()
                } catch {
                    FileLogger.log("LocalWhisper: download failed again (\(variant.rawValue)), \(error)")
                    throw LocalWhisperError.modelDownloadFailed(error.localizedDescription)
                }
            }
            FileLogger.log("LocalWhisper: download complete (\(variant.rawValue))")
        }

        // Transcribe path: TINY ANE budget + GPU fallback. A warm ANE cache
        // loads in ~2.7 s, so 30 s catches it with margin; a cold machine
        // (cache not built yet) busts in 30 s and falls back to GPU so the
        // user gets a transcript fast, we deliberately do NOT wait out the
        // ~12 min cold compile here. That compile keeps running in the
        // background and caches, so a later transcribe loads warm. The big
        // budget is spent ONCE up-front at download time (see `downloadOnly`).
        try await stageAndLoad(variant, aneBudget: 30, allowGPUFallback: true)
    }

    /// Fetches the tokenizer once for all concurrent callers, under a deadline,
    /// with one retry after a short pause for a transient failure.
    private static func stageTokenizer(_ variant: Variant) async throws {
        if let running = tokenizerTask {
            FileLogger.log("LocalWhisper: tokenizer fetch already running, waiting for it")
            try await running.value
            return
        }
        let task = Task<Void, Error> { @MainActor in
            FileLogger.log("LocalWhisper: tokenizer missing, pre-fetching (bounded) for \(variant.rawValue)")
            setProgress(variant, 0.99)   // model bytes are there; this is the last piece
            setPreparing(variant, true)  // not a download anymore, UI shows "Preparing model…"
            defer { setProgress(variant, nil); setPreparing(variant, false) }
            var lastError: Error?
            for attempt in 1...2 {
                do {
                    try await withDeadline(120) {
                        _ = try await ModelUtilities.loadTokenizer(
                            for: tokenizerModelVariant(variant),
                            tokenizerFolder: downloadBaseURL,
                            additionalSearchPaths: [modelFolderURL(variant)]
                        )
                    }
                    FileLogger.log("LocalWhisper: tokenizer staged for \(variant.rawValue)")
                    return
                } catch is DeadlineError {
                    FileLogger.log("LocalWhisper: tokenizer fetch timed out (>120s), failing this run, model kept")
                    throw LocalWhisperError.transcribeFailed("tokenizer download timed out")
                } catch {
                    lastError = error
                    FileLogger.log("LocalWhisper: tokenizer fetch failed (attempt \(attempt)/2): \(error)")
                    if attempt == 1 { try? await Task.sleep(nanoseconds: 2_000_000_000) }
                }
            }
            FileLogger.log("LocalWhisper: tokenizer fetch failed, failing this run, model kept")
            throw LocalWhisperError.transcribeFailed("tokenizer download failed: \(lastError?.localizedDescription ?? "unknown")")
        }
        tokenizerTask = task
        defer { tokenizerTask = nil }
        try await task.value
    }

    /// Stage the tokenizer (separate HF repo, fetched here under a deadline
    /// so the load can't hang on the network) then load/compile the model
    /// through the single-flight `initTask`. Shared by `ensureModelReady`
    /// (transcribe) and `downloadOnly` (proactive prewarm) so both honour
    /// the same single-flight + tokenizer invariants, differing only in the
    /// ANE compile budget + whether a GPU fallback is allowed.
    private static func stageAndLoad(_ variant: Variant,
                                     aneBudget: Double,
                                     allowGPUFallback: Bool) async throws {
        // The Core ML packages live in `argmaxinc/whisperkit-coreml`, but the
        // tokenizer ships in a separate `openai/whisper-<size>` repo that
        // WhisperKit otherwise fetches lazily INSIDE `WhisperKit(cfg)` at load
        // with NO timeout, a stalled fetch wedged the whole load for 40+ min.
        // Staging it here (bounded, under the progress banner) makes the load
        // purely-local. Idempotent + fast when already staged.
        if !isTokenizerDownloaded(variant) {
            try await stageTokenizer(variant)
        }

        // Variant switch invalidates the cached WhisperKit instance.
        if pipe != nil, pipeVariant != variant {
            FileLogger.log("LocalWhisper: variant changed (\(pipeVariant?.rawValue ?? "?") → \(variant.rawValue)), reloading")
            pipe = nil
            pipeVariant = nil
        }

        // Already loaded for this variant, nothing to do.
        guard pipe == nil else { return }

        // Single-flight: if an init is already running, coordinate with it.
        // Two cases, and the distinction matters (a regression here SIGABRT'd
        // Metal, two concurrent GPU model loads → MPSGraph assert):
        //
        //  • The in-flight is ANOTHER TRANSCRIBE (its own 30s ANE + GPU
        //    fallback, bounded). AWAIT IT FULLY and reuse its `pipe`. We must
        //    NOT start our own load here, a second GPU load running next to
        //    the first crashes Metal. The in-flight resolves in bounded time.
        //
        //  • The in-flight is a download-time PREWARM (aneBudget 2400, no GPU
        //    fallback). We must NOT inherit its ~40-min wait, so give up at
        //    OUR budget and load GPU directly. That GPU load runs alongside
        //    the prewarm's leaked ANE compile, which is SAFE, different
        //    engines (Neural Engine vs Metal), no Metal contention.
        if let inFlight = initTask {
            if !initTaskIsPrewarm {
                do {
                    try await inFlight.value
                    if pipe != nil { return }         // reuse the in-flight's pipe
                    // it finished without a usable pipe, fall through to load
                } catch {
                    // it failed, fall through to our own load (it's done now)
                    FileLogger.log("LocalWhisper: in-flight transcribe load failed (\(error)), loading ourselves")
                }
            } else if ProcessInfo.processInfo.physicalMemory / 1_073_741_824 <= 8 {
                // On <=8 GB the prewarm itself loads through the GPU (see
                // loadPipe), so a GPU load of ours would be the second Metal
                // load at once. Ride the prewarm to the end instead.
                FileLogger.log("LocalWhisper: prewarm in flight on a <=8 GB Mac (GPU load), waiting for it")
                do { try await inFlight.value } catch {
                    FileLogger.log("LocalWhisper: in-flight prewarm failed (\(error)), loading ourselves")
                }
                if pipe != nil { return }
            } else {
                do {
                    try await withDeadline(aneBudget) { try await inFlight.value }
                    return   // the prewarm produced `pipe` within our budget
                } catch {
                    if !allowGPUFallback {
                        throw LocalWhisperError.modelLoadTimedOut
                    }
                    FileLogger.log("LocalWhisper: in-flight prewarm didn't finish in \(Int(aneBudget))s, trying GPU directly (safe alongside the ANE compile)")
                    do {
                        // Single-flight across callers: mic and system tracks
                        // transcribe concurrently and both land here, and two
                        // GPU loads at once is the MPSGraph SIGABRT.
                        if let gpu = gpuFallbackTask {
                            try await gpu.value
                        } else {
                            let gpu = Task<Void, Error> { try await loadGPU(variant) }
                            gpuFallbackTask = gpu
                            defer { gpuFallbackTask = nil }
                            try await gpu.value
                        }
                        guard pipe != nil else { throw LocalWhisperError.modelLoadTimedOut }
                        return
                    } catch LocalWhisperError.modelLoadTimedOut {
                        // Slow Mac: the GPU encoder ALSO couldn't compile inside
                        // its budget. Don't fail the meeting, ride the in-flight
                        // prewarm ANE compile to completion. It WILL cache a
                        // working model (measured ~16 min cold on a slow machine),
                        // and once it lands `pipe` is set. One-time cold-compile
                        // cost; the user can start new recordings meanwhile.
                        FileLogger.log("LocalWhisper: GPU also timed out, waiting up to 25 min for the in-flight prewarm ANE compile to land")
                        if pipe == nil {
                            try? await withDeadline(1500) { try await inFlight.value }
                        }
                        guard pipe != nil else { throw LocalWhisperError.modelLoadTimedOut }
                        pipeVariant = variant
                        return
                    }
                }
            }
        }
        let task = Task<Void, Error> { try await loadPipe(variant, aneBudget: aneBudget, allowGPUFallback: allowGPUFallback) }
        initTask = task
        initTaskIsPrewarm = !allowGPUFallback
        defer { initTask = nil }
        try await task.value
    }

    /// Build the WhisperKit config for `variant`. `useANE` picks the audio
    /// encoder's compute units: Neural Engine (fast decode, but a slow
    /// one-time compile) vs GPU (reliable ~50 s compile, ~2× slower decode).
    /// `download: true` lets WhisperKit fetch the tokenizer sidecar if it's
    /// somehow not staged (idempotent, model files on disk are reused).
    /// `prewarm: false` skips the redundant second compile we don't need for
    /// batch transcription.
    private static func makeConfig(_ variant: Variant, useANE: Bool) -> WhisperKitConfig {
        let compute = useANE
            ? ModelComputeOptions(audioEncoderCompute: .cpuAndNeuralEngine)
            : ModelComputeOptions(audioEncoderCompute: .cpuAndGPU)
        return WhisperKitConfig(
            model: variant.rawValue,
            downloadBase: downloadBaseURL,
            modelFolder: modelFolderURL(variant).path,
            computeOptions: compute,
            // GPU predictions without Core ML's own output allocation: on
            // macOS 27 that path aborts the app (bug report #76), see
            // SafeGPUModels.swift.
            featureExtractor: SafeFeatureExtractor(),
            audioEncoder: SafeAudioEncoder(),
            verbose: false,
            logLevel: .error,
            prewarm: false,
            load: true,
            download: true
        )
    }

    /// Actual WhisperKit construction. Runs exactly once at a time
    /// (gated by `initTask`). Sweeps stale partial-download fragments
    /// first, a previously-raced or crash-interrupted tokenizer fetch
    /// leaves `*.incomplete` files that Hub's resume can't always
    /// recover, then reports the final file as "missing". A clean slate
    /// forces a correct fresh fetch.
    ///
    /// **Neural Engine first, GPU fallback.** Measured (M1/16 GB): the ANE
    /// path decodes ~2× faster and, once Core ML caches the specialised
    /// graph, loads in ~2.4 s, BUT the first ANE compile is slow (~12 min,
    /// longer on weaker Macs) and uncancellable. It completes and CACHES to
    /// disk, so it's a one-time cost we pay up-front at download time
    /// (`downloadOnly`, generous `aneBudget`, no fallback). The transcribe
    /// path passes a SHORT `aneBudget` + `allowGPUFallback: true`: a warm
    /// cache loads in ~2.4 s; a cold machine busts the budget and falls back
    /// to the GPU encoder so the user gets a transcript NOW, while the leaked
    /// ANE compile keeps running in the background and caches for next time
    /// (self-healing). `prewarm:false` + GPU was the previous reliable-but-
    /// slow default; this keeps that as the floor and adds ANE on top.
    private static func loadPipe(_ variant: Variant,
                                 aneBudget: Double,
                                 allowGPUFallback: Bool) async throws {
        purgeIncompleteDownloads(variant)
        clearStaleTokenizer(variant)
        // Keep the "preparing model" progress lit through the whole load so
        // the button shows activity instead of a frozen Stop during the
        // compile. This is the SILENT ANE compile (no byte callbacks, minutes
        // on a slow Mac), flag it so the UI says "Preparing model…" with an
        // indeterminate fill instead of a frozen "Downloading model · 99%".
        // Cleared once a pipe is live (either path).
        setProgress(variant, 0.99)
        setPreparing(variant, true)
        defer { setProgress(variant, nil); setPreparing(variant, false) }

        // On a RAM-constrained Mac (≤8 GB) skip the ANE leak-and-fallback
        // entirely. A busted ANE budget leaves an uncancellable compile
        // running while we ALSO load the GPU model, two model loads in
        // memory at once, which can swap-storm an 8 GB machine (worst with a
        // manual turbo pick). Load GPU directly: reliable, single load, no
        // leak. The ANE speed-up isn't worth the OOM risk on these Macs.
        //
        // Budget here is GENEROUS (1500s), NOT the 180s used on the >8 GB
        // fallback path. The 180s cap exists only to stop a GPU compile from
        // thrashing ALONGSIDE a leaked ANE compile (double heat), but on ≤8 GB
        // ANE never started, so the GPU compile runs ALONE with nothing to
        // race. A slow cold compile just needs time; capping it at 180s here
        // would hard-fail the very first transcript on exactly the weak Macs
        // this branch is meant to protect. Single engine, no contention, no
        // OOM. If even 1500s isn't enough the run fails and the Free cloud
        // fallback (TranscriptionPipeline) picks it up.
        let ramGB = ProcessInfo.processInfo.physicalMemory / 1_073_741_824
        if ramGB <= 8 {
            FileLogger.log("LocalWhisper: \(ramGB) GB RAM, loading GPU directly, generous budget (skip ANE leak-and-fallback)")
            try await loadGPU(variant, budget: 1500)
            return
        }

        // 1. Neural Engine.
        FileLogger.log("LocalWhisper: loading WhisperKit (ANE) from \(modelFolderURL(variant).path), budget \(Int(aneBudget))s")
        do {
            let t0 = Date()
            pipe = try await Self.withDeadline(aneBudget) { try await WhisperKit(makeConfig(variant, useANE: true)) }
            FileLogger.log(String(format: "LocalWhisper: WhisperKit loaded in %.1fs (%@, encoder=ANE)",
                                  Date().timeIntervalSince(t0), variant.rawValue))
            pipeVariant = variant
            return
        } catch is DeadlineError {
            // ANE compile didn't finish in budget. The withDeadline loser
            // (the WhisperKit init) keeps compiling in the background and
            // caches when done, so the NEXT load is fast. For THIS run:
            if !allowGPUFallback {
                FileLogger.log("LocalWhisper: ANE compile over \(Int(aneBudget))s (prewarm), leaving it to finish + cache in background")
                throw LocalWhisperError.modelLoadTimedOut
            }
            FileLogger.log("LocalWhisper: ANE compile over \(Int(aneBudget))s, falling back to GPU encoder for this run")
            // fall through to the GPU path
        } catch {
            // A real init ERROR (not a timeout). DON'T delete the ~1.5 GB
            // model here, an ANE-only error can be transient (OOM, Core ML
            // hiccup), and the GPU path below often loads the SAME files
            // fine. Only `loadGPU` deletes, and only when GPU ALSO fails
            // (both encoders failing = genuinely corrupt bundle).
            if !allowGPUFallback {
                FileLogger.log("LocalWhisper: ANE init error (\(error)) (prewarm, no GPU fallback), model kept, failing this run")
                throw LocalWhisperError.transcribeFailed("model init failed: \(error.localizedDescription)")
            }
            FileLogger.log("LocalWhisper: ANE init error (\(error)), trying GPU encoder")
            // fall through to the GPU path
        }

        // 2. GPU fallback (reliable ~50 s compile, identical transcript).
        do {
            try await loadGPU(variant)
        } catch LocalWhisperError.modelLoadTimedOut {
            // Slowest-class Mac: even the 900s GPU compile couldn't land in
            // time (heavy contention with the leaked ANE compile started in
            // step 1). Rather than fail the meeting, ride that leaked ANE
            // compile to completion, it caches its artifact to disk
            // (~16 min cold, measured), after which an ANE load is warm. This
            // mirrors the download-prewarm rescue above for the case where the
            // model was ALREADY downloaded (no prewarm task to await), which
            // previously had no rescue and just hard-failed. One-time cold
            // cost; the banner shows "Preparing model…" throughout.
            FileLogger.log("LocalWhisper: GPU also timed out, riding the leaked ANE compile to completion (up to 25 min)")
            let t0 = Date()
            pipe = try await Self.withDeadline(1500) { try await WhisperKit(makeConfig(variant, useANE: true)) }
            FileLogger.log(String(format: "LocalWhisper: WhisperKit loaded in %.1fs (%@, encoder=ANE, post-GPU-timeout ride)",
                                  Date().timeIntervalSince(t0), variant.rawValue))
            pipeVariant = variant
        }
    }

    /// Load the model on the GPU encoder. Sets `pipe`. Reached as the
    /// fallback when ANE busts its budget or errors, and called directly by
    /// `stageAndLoad` when a transcribe gives up waiting on an in-flight
    /// (prewarm) compile. On a real init error here the model has failed
    /// BOTH encoders, so it's treated as corrupt and wiped for a clean
    /// re-download; a load timeout keeps the model (slow compile ≠ corruption).
    private static func loadGPU(_ variant: Variant, budget: TimeInterval = 180) async throws {
        let t0 = Date()
        do {
            // Default 180s, used on the >8 GB fallback path where the GPU
            // compile races a LEAKED ANE compile. The GPU compile is ~50s on a
            // typical Mac, so 180s gives comfortable margin for the fast/mid
            // path. We DON'T wait longer there: on a genuinely slow Mac the GPU
            // compile never lands (measured: it ran the FULL 900s without
            // finishing), it just thrashes ALONGSIDE the leaked ANE compile and
            // DOUBLES the heat for 15 min. Failing fast there drops to the ANE
            // ride below (the path that actually completes on slow Macs,
            // ~15-18 min), so the slow case compiles on ONE engine instead of
            // two. Don't bump THIS (the 180s default) back up, long GPU budget
            // racing ANE = cooked laptop with nothing to show. The ≤8 GB caller
            // overrides with a GENEROUS budget because there ANE never started,
            // so the GPU runs alone with nothing to race (see loadPipe).
            pipe = try await Self.withDeadline(budget) { try await WhisperKit(makeConfig(variant, useANE: false)) }
            FileLogger.log(String(format: "LocalWhisper: WhisperKit loaded in %.1fs (%@, encoder=GPU), footprint %d MB",
                                  Date().timeIntervalSince(t0), variant.rawValue, CrashForensics.footprintMB()))
            pipeVariant = variant
        } catch is DeadlineError {
            FileLogger.log("LocalWhisper: GPU load timed out (>\(Int(budget))s), slow cold compile")
            throw LocalWhisperError.modelLoadTimedOut
        } catch {
            FileLogger.log("LocalWhisper: GPU init error (\(error)), both encoders failed, deleting model + HF download cache for a clean re-download")
            try? FileManager.default.removeItem(at: modelFolderURL(variant))
            // Also nuke the HuggingFace download cache for this variant. It's a
            // SIBLING of the model folder (`…/whisperkit-coreml/.cache/huggingface/
            // download/<variant>`), so deleting the model alone leaves it behind,
            // and if a completed-but-corrupt blob sits there, Hub's resume
            // treats the file as done and re-serves the SAME corruption forever.
            // Clearing it forces the next download to refetch from scratch.
            try? FileManager.default.removeItem(at: huggingFaceDownloadCacheURL(variant))
            invalidateModelFilesCache()
            throw LocalWhisperError.modelCorruptWiped("model init failed: \(error.localizedDescription)")
        }
    }

    private enum DeadlineError: Error { case timedOut }

    /// Thread-safe single-shot guard so a deadline race resumes its
    /// continuation exactly once.
    private final class DeadlineOnce: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        func claim() -> Bool { lock.lock(); defer { lock.unlock() }
            if done { return false }; done = true; return true }
    }

    /// Run `op`, but give up after `seconds` even if `op` is wedged in a
    /// call that ignores cancellation (e.g. a Core ML model load). The op's
    /// task is left to finish or leak in the background; we just stop
    /// waiting for it and throw `DeadlineError.timedOut`.
    private static func withDeadline<T: Sendable>(
        _ seconds: Double,
        _ op: @escaping @Sendable () async throws -> T
    ) async throws -> T {
        let once = DeadlineOnce()
        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<T, Error>) in
            let sleeper = Task.detached {
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                if once.claim() { cont.resume(throwing: DeadlineError.timedOut) }
            }
            Task.detached {
                do { let r = try await op(); if once.claim() { cont.resume(returning: r) } }
                catch { if once.claim() { cont.resume(throwing: error) } }
                // The op won (or lost): the deadline timer has nothing left to
                // do, don't leave it sleeping for up to 25 minutes.
                sleeper.cancel()
            }
        }
    }

    /// Remove leftover `*.incomplete` HuggingFace-Hub download markers for
    /// THIS variant only (its model folder + its tokenizer repo folder).
    /// These accumulate when a fetch is interrupted (crash, cancel, the
    /// dual-init race we serialize) and block the next clean download with
    /// `"…couldn't be moved"` / `"configuration file missing"`.
    /// Scoped to the variant on purpose: a blanket walk of the whole models
    /// dir would delete a CONCURRENT prewarm's in-flight `.incomplete`.
    nonisolated private static func purgeIncompleteDownloads(_ variant: Variant) {
        let fm = FileManager.default
        for root in [modelFolderURL(variant), tokenizerRepoFolderURL(variant)] {
            guard let walker = fm.enumerator(at: root, includingPropertiesForKeys: nil) else { continue }
            for case let url as URL in walker where url.lastPathComponent.hasSuffix(".incomplete") {
                try? fm.removeItem(at: url)
                FileLogger.log("LocalWhisper: purged stale download fragment \(url.lastPathComponent)")
            }
        }
    }

    /// HuggingFace/Hub download-staging cache for a variant's Core ML repo.
    /// Hub keeps per-file `.metadata` + partial/completed blobs here under
    /// `…/whisperkit-coreml/.cache/huggingface/download/<variant>` (a SIBLING
    /// of the model folder), and uses it to decide what's "already fetched".
    /// We wipe it when a corrupt model is detected so a re-download can't
    /// resume from the same bad bytes.
    nonisolated private static func huggingFaceDownloadCacheURL(_ variant: Variant) -> URL {
        modelFolderURL(variant)
            .deletingLastPathComponent()                          // …/whisperkit-coreml
            .appendingPathComponent(".cache", isDirectory: true)
            .appendingPathComponent("huggingface", isDirectory: true)
            .appendingPathComponent("download", isDirectory: true)
            .appendingPathComponent(variant.rawValue, isDirectory: true)
    }

    /// HuggingFace tokenizer repo for a variant, a SEPARATE repo from
    /// the Core ML model. Mirrors WhisperKit's `tokenizerNameForVariant`.
    nonisolated private static func tokenizerRepoFolderURL(_ variant: Variant) -> URL {
        let repo: String
        switch variant {
        case .turbo, .turboCompact, .largeV3: repo = "openai/whisper-large-v3"
        }
        return downloadBaseURL
            .appendingPathComponent("models", isDirectory: true)
            .appendingPathComponent(repo, isDirectory: true)
    }

    /// Our `Variant` → WhisperKit `ModelVariant` for the tokenizer fetch.
    /// Turbo shares the large-v3 tokenizer (`openai/whisper-large-v3`).
    /// Mirrors WhisperKit's internal `tokenizerNameForVariant`.
    nonisolated private static func tokenizerModelVariant(_ variant: Variant) -> ModelVariant {
        // large-v3-turbo shares large-v3's vocabulary (51866 tokens), so every
        // variant stages the same `openai/whisper-large-v3` tokenizer.
        switch variant {
        case .turbo, .turboCompact, .largeV3: return .largev3
        }
    }

    /// True iff `tokenizer.json` is already on disk in one of the folders
    /// WhisperKit's `loadTokenizer` searches (its Hub repo folder, or the
    /// model folder itself). The Core ML model packages come from
    /// `argmaxinc/whisperkit-coreml`, but the TOKENIZER lives in a separate
    /// `openai/whisper-<size>` repo that `isModelDownloaded` does NOT cover
    /// so a model can be "downloaded" yet still need a network fetch for the
    /// tokenizer at load time. We pre-stage it so the load is fully offline.
    nonisolated static func isTokenizerDownloaded(_ variant: Variant) -> Bool {
        let candidates = [
            tokenizerRepoFolderURL(variant).appendingPathComponent("tokenizer.json"),
            modelFolderURL(variant).appendingPathComponent("tokenizer.json"),
        ]
        return candidates.contains { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// If the tokenizer repo folder exists but is missing `tokenizer.json`,
    /// remove the WHOLE folder so Hub re-downloads it cleanly. An
    /// interrupted fetch leaves `tokenizer_config.json` +
    /// `.cache/huggingface/download/tokenizer.json.metadata` but no
    /// actual `tokenizer.json`; the stale metadata makes Hub believe the
    /// file is already accounted for, so it never re-fetches and init
    /// keeps failing with `Required configuration file missing:
    /// tokenizer.json`. Nuking the folder clears the poisoned metadata.
    nonisolated private static func clearStaleTokenizer(_ variant: Variant) {
        let fm = FileManager.default
        let folder = tokenizerRepoFolderURL(variant)
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: folder.path, isDirectory: &isDir), isDir.boolValue else { return }
        let tokenizerJSON = folder.appendingPathComponent("tokenizer.json")
        if !fm.fileExists(atPath: tokenizerJSON.path) {
            try? fm.removeItem(at: folder)
            FileLogger.log("LocalWhisper: cleared stale tokenizer repo (no tokenizer.json) at \(folder.path)")
        }
    }

    /// Pre-fetch AND compile a variant proactively, the "pay the one-time
    /// cost up-front" path. Used by the Settings UI's `Download model` button
    /// and the picker's select-a-local-model action (fire-and-forget on the
    /// server, progress polled). Downloads the bytes, then runs the SLOW
    /// first ANE compile here (generous budget, no GPU fallback) so it caches
    /// to disk and the user's first real transcribe loads warm (~2.4 s)
    /// instead of compiling. A very slow machine that busts even the generous
    /// budget keeps compiling in the background and the first transcribe
    /// falls back to GPU in the meantime, never a hang.
    static func downloadOnly(_ variant: Variant) async throws {
        try NetworkPolicy.require(.modelDownload)
        guard isAvailable() else { throw LocalWhisperError.notAvailableOnIntel }
        try FileManager.default.createDirectory(at: AppPaths.modelsDir,
                                                withIntermediateDirectories: true)
        defer { setProgress(variant, nil) }
        if !isModelDownloaded(variant) {
            setProgress(variant, 0.0)
            FileLogger.log("LocalWhisper: pre-fetch \(variant.rawValue)")
            _ = try await WhisperKit.download(
                variant: variant.rawValue,
                downloadBase: downloadBaseURL,
                useBackgroundSession: false,
                progressCallback: { progress in
                    let f = progress.totalUnitCount > 0
                        ? max(0.0, min(1.0, progress.fractionCompleted))
                        : 0.0
                    setProgress(variant, f)
                }
            )
            FileLogger.log("LocalWhisper: pre-fetch complete (\(variant.rawValue))")
        }
        // Compile now (the one-time ANE cost), so the first transcribe is fast.
        try await stageAndLoad(variant, aneBudget: 2400, allowGPUFallback: false)
    }

    /// Whole-file transcription. Mirrors `WhisperTranscriber.transcribe`:
    /// VAD pre-pass → WhisperKit call → projection back onto the original
    /// timeline. Returns `[GeminiTranscriber.Turn]` so the rest of the
    /// pipeline stays provider-agnostic.
    static func transcribe(audioURL: URL,
                           mode: WMode,
                           variant: Variant,
                           initialPrompt: String?,
                           onProgress: (@Sendable (Double) -> Void)? = nil,
                           slowRescue: SlowRescue? = nil) async throws -> [GeminiTranscriber.Turn] {
        guard isAvailable() else { throw LocalWhisperError.notAvailableOnIntel }
        guard mode == .single else { throw LocalWhisperError.diarizeNotSupported }
        guard FileManager.default.fileExists(atPath: audioURL.path) else {
            throw LocalWhisperError.missingFile(audioURL.path)
        }

        // The on-disk model can be corrupt (e.g. a weight blob that never
        // finished downloading). `ensureModelReady` wipes such a bundle + its
        // download cache and throws `modelCorruptWiped`; rather than fail the
        // meeting and make the user hit Re-transcribe, re-download clean and
        // retry the load ONCE. A second failure propagates (no infinite loop).
        do {
            try await ensureModelReady(variant)
        } catch LocalWhisperError.modelCorruptWiped(let detail) {
            FileLogger.log("LocalWhisper: corrupt model wiped (\(detail)), re-downloading and retrying load once")
            try await ensureModelReady(variant)
        }
        guard let pipe = pipe else { throw LocalWhisperError.modelNotReady }

        let durationSec = (try? audioDurationSeconds(audioURL: audioURL)) ?? 0
        let durationMs = Int64(durationSec * 1000)
        FileLogger.log("LocalWhisperTranscriber: \(audioURL.lastPathComponent) duration ≈ \(Int(durationSec))s")

        // VAD pre-pass, same trade-off as Gemini / cloud Whisper: skip
        // the whole compute if there's <500 ms of speech, otherwise
        // compress only when the savings clear the 10 % floor.
        let segments = VoiceActivityDetector.detect(audioURL: audioURL)
        let speechMs = segments.map { VoiceActivityDetector.totalSpeechMs($0) } ?? durationMs

        if let segs = segments, segs.isEmpty || speechMs < vadEmptyFloorMs {
            FileLogger.log("LocalWhisperTranscriber: VAD <\(vadEmptyFloorMs)ms speech in \(audioURL.lastPathComponent), skipping")
            return []
        }

        let savingsRatio = durationMs > 0 ? 1.0 - Double(speechMs) / Double(durationMs) : 0.0
        let useVad = (segments != nil) && savingsRatio >= vadMinSavings

        let workURL: URL
        let projection: VoiceActivityDetector.Projection?
        let tmpDir: URL?

        if useVad, let segs = segments {
            let dir = FileManager.default.temporaryDirectory
                .appendingPathComponent("corder-local-whisper-vad-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let concat = dir.appendingPathComponent("speech.wav")
            do {
                let proj = try VoiceActivityDetector.concatenateSpeech(
                    audioURL: audioURL, segments: segs, outURL: concat, gapMs: vadJoinGapMs)
                workURL = concat
                projection = proj
                tmpDir = dir
                FileLogger.log(String(format: "LocalWhisperTranscriber: VAD compressed %ds → %ds (%.0f%% saved, %d segments, %dms joins)",
                                      Int(durationSec), Int(speechMs / 1000), savingsRatio * 100, segs.count, Int(vadJoinGapMs)))
            } catch {
                try? FileManager.default.removeItem(at: dir)
                FileLogger.log("LocalWhisperTranscriber: VAD concat failed (\(error)), using original")
                workURL = audioURL
                projection = nil
                tmpDir = nil
            }
        } else {
            workURL = audioURL
            projection = nil
            tmpDir = nil
        }
        defer {
            if let dir = tmpDir { try? FileManager.default.removeItem(at: dir) }
        }

        // Vocabulary bias via promptTokens (same `prompt=` lever Whisper
        // cloud uses, but local Whisper needs us to tokenise first). The
        // tokenizer might be nil if the model hasn't been fully loaded
        // yet; in that case we just skip the prompt rather than blocking.
        // Forced language (ISO-639-1) when the user pinned one in
        // Settings; empty → auto-detect as before. Pinning stops the
        // Russian→Ukrainian misdetection (the two are close enough that
        // auto-detect renders Russian speech as Ukrainian words).
        let forcedLang = WhisperTranscriber.languageOverride ?? AppSettings.transcriptionLanguage.nilIfEmpty
        var decodeOpts = DecodingOptions(
            verbose: false,
            task: .transcribe,
            language: forcedLang,                 // nil = auto-detect (matches Gemini)
            detectLanguage: forcedLang == nil,
            skipSpecialTokens: true,
            withoutTimestamps: false,
            // Word timing lets a speaker change inside one Whisper segment be
            // cut at the right word (attributeByOverlap works per word). Off,
            // a whole segment went to one speaker: on an imported two-person
            // file a short reply ("How much is a little?") and the tail of a
            // sentence landed on the neighbour (05.12). Cloud Whisper has
            // sent words since 0.15.63; this brings on-device to the same.
            wordTimestamps: true,
            chunkingStrategy: .vad
        )
        if let prompt = initialPrompt,
           !prompt.isEmpty,
           let tokenizer = pipe.tokenizer {
            decodeOpts.promptTokens = tokenizer.encode(text: " " + prompt)
        }
        let promptTokenCount = decodeOpts.promptTokens?.count ?? 0
        FileLogger.log("LocalWhisperTranscriber: \(audioURL.lastPathComponent) language=\(forcedLang ?? "auto") promptTokens=\(promptTokenCount), footprint \(CrashForensics.footprintMB()) MB")
        if promptTokenCount > 223 {
            // WhisperKit 1.0.0 keeps only the LAST 223 prompt tokens
            // (TextDecoder maxPromptLen), so a long vocabulary silently
            // loses its first terms. Log-only until a benchmark says how
            // to cap it.
            FileLogger.log("LocalWhisperTranscriber: vocabulary prompt is \(promptTokenCount) tokens, WhisperKit keeps the last 223, the first terms are dropped")
        }

        // Decode through our own chunk scheduler instead of WhisperKit's
        // built-in chunked path (see `decodeChunked`): bounded concurrency,
        // per-chunk progress and a way out to the cloud on a Mac that
        // decodes slower than real time.
        let results: [TranscriptionResult]
        do {
            switch try await decodeChunked(pipe: pipe,
                                           workURL: workURL,
                                           options: decodeOpts,
                                           label: audioURL.lastPathComponent,
                                           onProgress: onProgress,
                                           slowRescue: slowRescue) {
            case .rescued(let turns):
                return turns
            case .decoded(let decoded):
                results = decoded
            }
        } catch is CancellationError {
            // User-initiated cancel, bubble a clean CancellationError
            // so `TranscriptionPipeline.transcribe()` catches it in its
            // `catch is CancellationError` arm and stays silent. Without
            // this re-throw the WhisperKit error would have been wrapped
            // as `transcribeFailed("The operation couldn't be completed.
            // (Swift.CancellationError error 1.)")` and surfaced as a
            // long, scary error toast for what the user explicitly asked
            // for.
            throw CancellationError()
        } catch let urlErr as URLError where urlErr.code == .cancelled {
            throw CancellationError()
        } catch {
            // Treat the cancel-by-string variants as cancellation too
            // WhisperKit sometimes surfaces them as NSError with the
            // localized "operation couldn't be completed" wording when
            // a chunk gets killed mid-flight.
            // Only when the task really was cancelled: "operation couldn't be
            // completed" is the generic NSError wording for ANY failure, and
            // turning a real decoder failure into a silent cancel left the
            // meeting stuck in "transcribing" with no error.
            let raw = error.localizedDescription.lowercased()
            if Task.isCancelled && (raw.contains("cancel") || raw.contains("operation couldn't be completed")) {
                throw CancellationError()
            }
            throw LocalWhisperError.transcribeFailed(error.localizedDescription)
        }

        // Report the language WhisperKit detected per window into the
        // pipeline's per-track tally, exactly as the cloud parser does, so the
        // language-drift guard (majority language, forced re-pass of a track
        // with a few windows misheard as English, polish and title in the
        // meeting's language) works for on-device transcripts too. Before
        // 0.15.75 the local path dropped `result.language`, so the tally
        // stayed empty, the meeting language read as '?' and the guard that
        // 0.15.39 / 0.15.70 added only ever protected cloud users. The tally
        // is keyed by language NAME; WhisperKit reports ISO codes.
        if let tally = WhisperTranscriber.languageTally {
            for r in results where !r.segments.isEmpty {
                tally.add(WhisperTranscriber.languageName(forISO: r.language), weight: r.segments.count)
            }
        }

        // WhisperKit's chunked transcribe returns an array of results, one
        // per window. Flatten segments across all windows; each segment
        // already carries absolute start/end in seconds (Float).
        var rawTurns: [GeminiTranscriber.Turn] = []
        rawTurns.reserveCapacity(results.reduce(0) { $0 + $1.segments.count })
        for r in results {
            for s in r.segments {
                let text = s.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { continue }
                guard !Hallucinations.isHallucination(text) else {
                    FileLogger.log("LocalWhisperTranscriber: dropping hallucination: \(text)")
                    continue
                }
                let words: [GeminiTranscriber.Turn.Word] = (s.words ?? []).compactMap { w in
                    let t = w.word.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !t.isEmpty else { return nil }
                    let st = Int64(Double(w.start) * 1000)
                    return GeminiTranscriber.Turn.Word(text: t, startMs: st,
                                                       endMs: max(st, Int64(Double(w.end) * 1000)))
                }
                rawTurns.append(GeminiTranscriber.Turn(
                    speakerLabel: "user",
                    startMs: Int64(Double(s.start) * 1000),
                    endMs: Int64(Double(s.end) * 1000),
                    text: text,
                    words: words.isEmpty ? nil : words))
            }
        }
        FileLogger.log("LocalWhisperTranscriber: produced \(rawTurns.count) turns from \(audioURL.lastPathComponent)")

        // Project compressed timestamps back onto the original timeline
        // if VAD chopped silence out. Identical to the Gemini / cloud
        // Whisper paths.
        guard let proj = projection else { return rawTurns }
        // A start inside an inserted gap snaps to the island it opens, an
        // end to the island it closes (see `Projection.toOriginal`).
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
        // Monotonic clamp pass, same as cloud Whisper. A turn near the
        // tail can over-shoot the real duration after projection;
        // collapsing it back to a strictly-increasing schedule inside the
        // duration bound keeps the last line from jumping past EOF.
        let origDurationMs = Int64(durationSec * 1000)
        var bound = origDurationMs
        var out = projected
        for i in stride(from: out.count - 1, through: 0, by: -1) {
            let s = min(out[i].startMs, bound)
            let e = max(s, min(out[i].endMs, origDurationMs))
            out[i] = GeminiTranscriber.Turn(speakerLabel: out[i].speakerLabel,
                                            startMs: s, endMs: e, text: out[i].text,
                                            words: out[i].words)
            bound = max(0, s - 1)
        }
        return out
    }

    // MARK: - Decode scheduling

    /// Asked once per track when this Mac decodes slower than real time.
    /// Returns the whole track's turns from another source (the cloud), or
    /// nil to keep decoding on-device.
    typealias SlowRescue = @Sendable () async -> [GeminiTranscriber.Turn]?

    /// How many ~30 s chunks decode at once, PROCESS-WIDE. WhisperKit's own
    /// chunked path runs 16 per call, and a dual-track meeting makes two
    /// calls, so 32 decodes ran at once (64+ after a second Re-transcribe).
    /// Measured on an M1 / 16 GB, two 400 s tracks, wall time and peak
    /// memory footprint:
    ///   GPU encoder:    stock 2x16  163 s, 3.5 GB
    ///                   16 total    170 s, 3.0 GB
    ///                    2 total    204 s, 2.3 GB
    ///   Neural Engine:  stock 2x16  180 s, 1.7 GB
    ///                    8 total    171 s, 0.9 GB
    /// The engine is the bottleneck, so concurrency buys little speed and
    /// costs over a gigabyte, which an 8 GB Mac does not have to spare (one
    /// took 83 minutes over 12 minutes of speech). So 8 GB Macs get 2 and the
    /// rest get 8.
    nonisolated static let decodeWorkers: Int =
        ProcessInfo.processInfo.physicalMemory / 1_073_741_824 <= 8 ? 2 : 8

    /// A track is handed to `slowRescue` when, this long into continuous
    /// decoding, the Mac has produced less than `slowRealtimeFloor` seconds
    /// of audio per wall second. A healthy Apple Silicon Mac runs at 2-5x.
    private nonisolated static let slowProbeAfter: TimeInterval = 180
    private nonisolated static let slowRealtimeFloor: Double = 0.5

    private nonisolated static let decodeGate = DecodeGate(permits: decodeWorkers)

    /// FIFO counting semaphore. One instance guards every on-device decode
    /// in the process, so tracks and meetings interleave chunk by chunk
    /// instead of multiplying the worker count.
    /// Total time this decode spent waiting for a DecodeGate permit across
    /// its concurrent chunk tasks. Log-only, feeds the decode summary.
    private final class GateWaitMeter: @unchecked Sendable {
        private let lock = NSLock()
        private var total: TimeInterval = 0
        func add(_ seconds: TimeInterval) { lock.lock(); total += seconds; lock.unlock() }
        var seconds: TimeInterval { lock.lock(); defer { lock.unlock() }; return total }
    }

    private actor DecodeGate {
        private var free: Int
        private var waiters: [CheckedContinuation<Void, Never>] = []
        init(permits: Int) { free = permits }
        func acquire() async {
            if free > 0 { free -= 1; return }
            await withCheckedContinuation { waiters.append($0) }
        }
        func release() {
            if waiters.isEmpty { free += 1 } else { waiters.removeFirst().resume() }
        }
    }

    /// Wall-clock bookkeeping shared by every on-device decode: when a token
    /// was last produced (the transcribe watchdog's liveness signal) and how
    /// fast the current busy stretch is decoding (the slow-Mac test).
    private enum DecodeMeter {
        private static let lock = NSLock()
        nonisolated(unsafe) private static var nextID = 0
        /// Chunks decoding right now: when each started and how much audio it holds.
        nonisolated(unsafe) private static var inFlight: [Int: (start: Date, audioSec: Double)] = [:]
        nonisolated(unsafe) private static var windowStart: Date?
        nonisolated(unsafe) private static var doneAudioSec = 0.0
        nonisolated(unsafe) private static var doneWallSec = 0.0
        nonisolated(unsafe) private static var idleSince: Date?
        nonisolated(unsafe) private static var lastActivity: Date?

        static func began(audioSec: Double) -> Int {
            lock.lock(); defer { lock.unlock() }
            let now = Date()
            // A new busy stretch starts after the decoder sat idle; chunks
            // that follow each other within seconds belong to the same one.
            if inFlight.isEmpty, windowStart == nil || now.timeIntervalSince(idleSince ?? .distantPast) > 10 {
                windowStart = now
                doneAudioSec = 0
                doneWallSec = 0
            }
            nextID += 1
            inFlight[nextID] = (now, audioSec)
            lastActivity = now
            return nextID
        }
        static func ended(_ id: Int) {
            lock.lock(); defer { lock.unlock() }
            let now = Date()
            if let chunk = inFlight.removeValue(forKey: id) {
                doneAudioSec += chunk.audioSec
                doneWallSec += now.timeIntervalSince(chunk.start)
            }
            if inFlight.isEmpty { idleSince = now }
            lastActivity = now
        }
        static func touch() {
            lock.lock(); lastActivity = Date(); lock.unlock()
        }
        static func secondsSinceActivity() -> TimeInterval? {
            lock.lock(); defer { lock.unlock() }
            return lastActivity.map { Date().timeIntervalSince($0) }
        }
        /// Audio seconds decoded per wall second over the current busy
        /// stretch, nil until the stretch is `minElapsed` old. Finished
        /// chunks alone would lag by a whole round (with 8 in flight the
        /// first results land a minute or more in), so the rate is taken per
        /// decode slot and scaled by how many slots were busy. The oldest chunk
        /// still decoding counts as finishing right now, which keeps the
        /// estimate on the generous side.
        static func realtimeFactor(minElapsed: TimeInterval) -> Double? {
            lock.lock(); defer { lock.unlock() }
            let now = Date()
            guard let start = windowStart,
                  let oldest = inFlight.values.min(by: { $0.start < $1.start }) else { return nil }
            let elapsed = now.timeIntervalSince(start)
            guard elapsed >= minElapsed else { return nil }
            let inFlightWall = inFlight.values.reduce(0.0) { $0 + now.timeIntervalSince($1.start) }
            let slotsBusy = (doneWallSec + inFlightWall) / elapsed
            let audio = doneAudioSec + oldest.audioSec
            let wall = doneWallSec + now.timeIntervalSince(oldest.start)
            guard wall > 0 else { return nil }
            return audio / wall * slotsBusy
        }
    }

    /// Seconds since the on-device decoder last produced a token, nil if it
    /// never ran. Read by the transcribe watchdog: a slow Mac that is still
    /// decoding is not a hang.
    /// Drops the loaded WhisperKit (about 1.5 GB) when nothing has decoded
    /// for `idleSeconds` and nothing is recording, loading or transcribing.
    /// The menu-bar app runs for weeks and used to hold the model the whole
    /// time after the last meeting. The ANE compile is cached on disk, so
    /// the next load is the warm one (seconds).
    static func unloadIfIdle(idleSeconds: TimeInterval, reason: String) {
        guard pipe != nil, initTask == nil, gpuFallbackTask == nil else { return }
        guard AppContext.shared.recordingState == .idle, !TranscriptionPipeline.shared.isBusy else { return }
        let idle = secondsSinceDecodeActivity() ?? .infinity
        guard idle >= idleSeconds else { return }
        FileLogger.log("LocalWhisper: unloading the model (\(reason), idle \(idle.isFinite ? "\(Int(idle)) s" : "since launch"))")
        pipe = nil
        pipeVariant = nil
    }

    nonisolated static func secondsSinceDecodeActivity() -> TimeInterval? {
        DecodeMeter.secondsSinceActivity()
    }

    private enum DecodeOutcome {
        case decoded([TranscriptionResult])
        case rescued([GeminiTranscriber.Turn])
    }

    private enum DecodeEvent: Sendable {
        case chunk(Int, Result<[TranscriptionResult], Error>)
        case tick
    }

    /// Decode `workURL` chunk by chunk. Same chunker, same per-chunk call
    /// and same timestamp stitching as `WhisperKit.transcribe(audioPath:)`
    /// with `.vad` chunking (verified: identical text), but the chunk loop
    /// is ours. WhisperKit's loop only reports a batch index, so with 16
    /// workers the progress fraction moved once per 8 minutes of audio; on a
    /// slow Mac that read as "no forward progress for 45 min" and the
    /// watchdog failed transcripts that were still decoding.
    private nonisolated static func decodeChunked(pipe: WhisperKit,
                                                  workURL: URL,
                                                  options: DecodingOptions,
                                                  label: String,
                                                  onProgress: (@Sendable (Double) -> Void)?,
                                                  slowRescue: SlowRescue?) async throws -> DecodeOutcome {
        let decodeStart = Date()
        let gateWait = GateWaitMeter()
        let audio = try AudioProcessor.loadAudioAsFloatArray(fromPath: workURL.path)
        let window = pipe.featureExtractor.windowSamples ?? Constants.defaultWindowSamples
        let chunker = VADAudioChunker()
        let chunks = try await chunker.chunkAll(audioArray: audio, maxChunkLength: window, decodeOptions: options)
        // The audio is already cut, so per-chunk options carry no seek clips
        // (mirrors WhisperKit's chunked path).
        var chunkOptions = options
        chunkOptions.clipTimestamps = []

        // WhisperKit swaps its shared `progress` object out whenever it
        // reports finished, unsynchronised, from whichever chunk task got
        // there. A total it can never reach keeps that object in place.
        pipe.progress.totalUnitCount = 1_000_000_000_000

        let heartbeat: TranscriptionCallback = { _ in
            DecodeMeter.touch()
            return nil   // never request cancellation from here
        }
        let tickNs: UInt64 = 30 * 1_000_000_000
        let total = chunks.count
        var slots = [Result<[TranscriptionResult], Error>?](repeating: nil, count: total)
        var rescue = slowRescue

        return try await withThrowingTaskGroup(of: DecodeEvent.self) { group in
            var next = 0
            var inFlight = 0
            var done = 0
            // The timer lets the slow-Mac test run even when no chunk has
            // finished yet (a Mac slow enough to need minutes per chunk).
            if rescue != nil {
                group.addTask { try? await Task.sleep(nanoseconds: tickNs); return .tick }
            }
            while done < total {
                while inFlight < decodeWorkers, next < total {
                    let index = next
                    let samples = chunks[index].audioSamples
                    next += 1
                    inFlight += 1
                    group.addTask {
                        let gateT0 = Date()
                        await decodeGate.acquire()
                        gateWait.add(Date().timeIntervalSince(gateT0))
                        if Task.isCancelled {
                            await decodeGate.release()
                            return .chunk(index, .failure(CancellationError()))
                        }
                        let ticket = DecodeMeter.began(audioSec: Double(samples.count) / Double(WhisperKit.sampleRate))
                        let result: Result<[TranscriptionResult], Error>
                        do {
                            result = .success(try await pipe.transcribe(audioArray: samples,
                                                                        decodeOptions: chunkOptions,
                                                                        callback: heartbeat))
                        } catch {
                            result = .failure(error)
                        }
                        DecodeMeter.ended(ticket)
                        await decodeGate.release()
                        return .chunk(index, result)
                    }
                }
                guard let event = try await group.next() else { break }
                switch event {
                case .chunk(let index, let result):
                    slots[index] = result
                    inFlight -= 1
                    done += 1
                    onProgress?(min(0.99, Double(done) / Double(total)))
                case .tick:
                    if rescue != nil {
                        group.addTask { try? await Task.sleep(nanoseconds: tickNs); return .tick }
                    }
                }
                try Task.checkCancellation()

                if let ask = rescue,
                   let factor = DecodeMeter.realtimeFactor(minElapsed: slowProbeAfter),
                   factor < slowRealtimeFloor {
                    rescue = nil   // one attempt per track
                    FileLogger.log(String(format: "LocalWhisperTranscriber: %@ decoding at %.2fx real time (%d/%d chunks), this Mac is too slow, asking for a cloud rescue",
                                          label, factor, done, total))
                    if let turns = await ask() {
                        group.cancelAll()
                        return .rescued(turns)
                    }
                    try Task.checkCancellation()
                    FileLogger.log("LocalWhisperTranscriber: \(label) no cloud rescue, staying on-device")
                }
            }
            group.cancelAll()   // stops the timer

            // WhisperKit drops a failed chunk without a word, so its 30 s of
            // speech just go missing from the transcript. A busy Neural
            // Engine does reject single requests ("Program Inference error",
            // seen with 32 decodes queued on it: a tenth of the text was
            // lost), and the same chunk decodes fine a moment later, so each
            // failure gets one more try, alone.
            var ordered = slots.map { $0 ?? .failure(CancellationError()) }
            var firstError: Error?
            var failed = 0
            for index in ordered.indices {
                guard case .failure(let error) = ordered[index] else { continue }
                try Task.checkCancellation()
                let gateT0 = Date()
                await decodeGate.acquire()
                gateWait.add(Date().timeIntervalSince(gateT0))
                let retry = try? await pipe.transcribe(audioArray: chunks[index].audioSamples,
                                                       decodeOptions: chunkOptions,
                                                       callback: heartbeat)
                await decodeGate.release()
                if let retry {
                    ordered[index] = .success(retry)
                } else {
                    failed += 1
                    if firstError == nil { firstError = error }
                }
            }
            try Task.checkCancellation()
            // A hole or two is survivable (gap recovery re-transcribes voiced
            // stretches that came back empty), but every chunk failing must
            // not pass for an empty transcript.
            if let error = firstError {
                guard failed < total else { throw error }
                FileLogger.log("LocalWhisperTranscriber: \(label) \(failed)/\(total) chunks failed twice (\(error.localizedDescription)), keeping the rest")
            }
            logDecodeSummary(label: label, chunks: total, audioSamples: audio.count,
                             results: ordered.compactMap { try? $0.get() }.flatMap { $0 },
                             since: decodeStart, gateWait: gateWait.seconds)
            return .decoded(chunker.updateSeekOffsetsForResults(chunkedResults: ordered, audioChunks: chunks))
        }
    }

    /// One line per decoded track with what WhisperKit measured: wall time
    /// against audio time, encoder and decoder seconds, decoder loops and
    /// temperature fallbacks, and the language it detected per window. This
    /// is the evidence a slow-transcription report needs; before 0.15.75 the
    /// log had only the chunk count, so nothing distinguished a heavy model
    /// from a fallback storm or a mis-detected language.
    private nonisolated static func logDecodeSummary(label: String,
                                                     chunks: Int,
                                                     audioSamples: Int,
                                                     results: [TranscriptionResult],
                                                     since start: Date,
                                                     gateWait: TimeInterval) {
        let audioSec = Double(audioSamples) / Double(WhisperKit.sampleRate)
        let wall = Date().timeIntervalSince(start)
        var languages: [String: Int] = [:]
        var encode = 0.0, decode = 0.0, loops = 0.0, fallbacks = 0.0
        for r in results {
            languages[r.language, default: 0] += 1
            encode += r.timings.encoding
            decode += r.timings.decodingLoop
            loops += r.timings.totalDecodingLoops
            fallbacks += r.timings.totalDecodingFallbacks
        }
        let langs = languages.sorted { $0.value > $1.value }
            .map { "\($0.key) \($0.value)" }.joined(separator: ", ")
        let thermal = ProcessInfo.processInfo.thermalState.rawValue
        FileLogger.log(String(format: "LocalWhisperTranscriber: %@ decoded %d chunks, %.0f s of audio in %.1f s (%.2fx real time), encode %.1f s, decode %.1f s, %.0f decoder loops, %.0f fallbacks, gate wait %.1f s, thermal %d, WhisperKit %@, languages: %@",
                              label, chunks, audioSec, wall, audioSec / max(wall, 0.001),
                              encode, decode, loops, fallbacks, gateWait, thermal, whisperKitVersion, langs.isEmpty ? "none" : langs))
    }

    // Hallucination filtering lives in the shared `Hallucinations` helper.

    // MARK: - Helpers

    private static func audioDurationSeconds(audioURL: URL) throws -> Double {
        let file = try AVAudioFile(forReading: audioURL)
        let sr = file.processingFormat.sampleRate
        guard sr > 0 else { return 0 }
        return Double(file.length) / sr
    }
}

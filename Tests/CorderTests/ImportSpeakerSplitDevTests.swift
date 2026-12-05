import XCTest
@testable import Corder

/// Developer check for single-track speaker attribution on the on-device
/// path. Skipped unless `CORDER_SPLIT_AUDIO` points at a two-person wav.
/// Runs the real local Whisper + on-device diarizer + overlap attribution
/// and prints the labelled turns.
final class ImportSpeakerSplitDevTests: XCTestCase {
    func testSplit() async throws {
        guard let path = ProcessInfo.processInfo.environment["CORDER_SPLIT_AUDIO"] else {
            throw XCTSkip("set CORDER_SPLIT_AUDIO to run")
        }
        let url = URL(fileURLWithPath: path)
        let variant = AppSettings.whisperLocalVariant
        try await LocalWhisperTranscriber.ensureModelReady(variant)
        let t0 = Date()
        let raw = try await LocalWhisperTranscriber.transcribe(
            audioURL: url, mode: .single, variant: variant, initialPrompt: nil)
        print("SPLIT asr sec \(Date().timeIntervalSince(t0))")
        let timed = raw.filter { $0.hasWordTiming }.count
        print("SPLIT raw turns \(raw.count), word-timed \(timed)")
        let diar = try await SpeakerDiarizer.shared.diarize(wavURL: url, numSpeakers: Int(ProcessInfo.processInfo.environment["CORDER_SPLIT_N"] ?? ""))
        for d in diar { print("SPLIT diar \(d.speakerId) \(d.startMs)-\(d.endMs)") }
        let out = await TranscriptionPipeline.mergeSentenceSplitSpeakers(
            TranscriptionPipeline.attributeByOverlap(asr: raw, diar: diar))
        for t in out { print("SPLIT [\(t.startMs / 1000)s] \(t.speakerLabel): \(t.text)") }
        XCTAssertGreaterThan(timed, 0)
    }
}

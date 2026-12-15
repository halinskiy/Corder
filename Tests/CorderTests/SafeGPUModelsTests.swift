import CoreML
import XCTest
@preconcurrency import WhisperKit
@testable import Corder

/// The GPU mel spectrogram and audio encoder behind bug report #76 must give
/// the same numbers and the same transcript as WhisperKit's own classes.
/// Needs the on-device model on disk and two GPU loads (about two minutes and
/// 3 GB), so it runs only with CORDER_GPU_SAFE_MODEL set to the model folder
/// (…/openai_whisper-large-v3-v20240930_turbo) and CORDER_GPU_SAFE_AUDIO to a
/// short 16 kHz speech wav.
final class SafeGPUModelsTests: XCTestCase {
    func testSafeGPUPathMatchesWhisperKit() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let folder = env["CORDER_GPU_SAFE_MODEL"], let audioPath = env["CORDER_GPU_SAFE_AUDIO"] else {
            throw XCTSkip("set CORDER_GPU_SAFE_MODEL and CORDER_GPU_SAFE_AUDIO to compare the GPU paths")
        }
        func config(safe: Bool) -> WhisperKitConfig {
            WhisperKitConfig(modelFolder: folder,
                             computeOptions: ModelComputeOptions(audioEncoderCompute: .cpuAndGPU),
                             featureExtractor: safe ? SafeFeatureExtractor() : nil,
                             audioEncoder: safe ? SafeAudioEncoder() : nil,
                             verbose: false, logLevel: .error,
                             prewarm: false, load: true, download: false)
        }
        let options = DecodingOptions(task: .transcribe, language: "ru", temperature: 0,
                                      skipSpecialTokens: true, withoutTimestamps: false)
        let audio = try AudioProcessor.loadAudioAsFloatArray(fromPath: audioPath)

        let safe = try await WhisperKit(config(safe: true))
        let mel = try XCTUnwrap(safe.featureExtractor as? SafeFeatureExtractor)
        let encoder = try XCTUnwrap(safe.audioEncoder as? SafeAudioEncoder)
        XCTAssertEqual(mel.computeUnits, .cpuAndGPU)
        XCTAssertEqual(encoder.computeUnits, .cpuAndGPU)
        XCTAssertNotNil(SafeGPUPrediction.outputBacking(for: try XCTUnwrap(mel.model), output: "melspectrogram_features"))
        XCTAssertNotNil(SafeGPUPrediction.outputBacking(for: try XCTUnwrap(encoder.model), output: "encoder_output_embeds"))
        XCTAssertEqual(mel.windowSamples, 480_000)
        XCTAssertEqual(mel.melCount, 128)
        XCTAssertEqual(encoder.embedSize, 1280)

        // Same model object, our call against WhisperKit's async one.
        let window = Array(audio.prefix(480_000)) + Array(repeating: Float(0), count: max(0, 480_000 - audio.count))
        let input = try XCTUnwrap(AudioProcessor.padOrTrimAudio(fromArray: window, startAt: 0, toLength: 480_000))
        let melModel = try XCTUnwrap(mel.model)
        let encModel = try XCTUnwrap(encoder.model)
        let melSafeOut = try await mel.logMelSpectrogram(fromAudio: input)
        let melSafe = try XCTUnwrap(melSafeOut as? MLMultiArray)
        let melStockOut = try await melModel.asyncPrediction(from: MelSpectrogramInput(audio: input))
        let melStock = MelSpectrogramOutput(features: melStockOut).melspectrogramFeatures
        XCTAssertEqual(maxDiff(melSafe, melStock), 0, accuracy: 1e-3)
        let encSafeOut = try await encoder.encodeFeatures(melSafe)
        let encSafe = try XCTUnwrap(encSafeOut as? MLMultiArray)
        let encStockOut = try await encModel.asyncPrediction(from: AudioEncoderInput(melspectrogram_features: melSafe))
        let encStock = AudioEncoderOutput(features: encStockOut).encoder_output_embeds
        XCTAssertEqual(encSafe.shape, encStock.shape)
        XCTAssertEqual(maxDiff(encSafe, encStock), 0, accuracy: 1e-2)

        // Two chunks at once, the way two tracks decode on an 8 GB Mac.
        async let a = safe.transcribe(audioArray: audio, decodeOptions: options)
        async let b = safe.transcribe(audioArray: audio, decodeOptions: options)
        let (ra, rb) = try await (a, b)
        let safeText = ra.map(\.text).joined()
        XCTAssertEqual(safeText, rb.map(\.text).joined())
        await safe.unloadModels()

        let stock = try await WhisperKit(config(safe: false))
        let stockText = try await stock.transcribe(audioArray: audio, decodeOptions: options).map(\.text).joined()
        await stock.unloadModels()
        print("SafeGPUModelsTests safe:  \(safeText)")
        print("SafeGPUModelsTests stock: \(stockText)")
        XCTAssertFalse(safeText.isEmpty)
        XCTAssertEqual(safeText, stockText)
    }

    private func maxDiff(_ a: MLMultiArray, _ b: MLMultiArray) -> Float {
        XCTAssertEqual(a.count, b.count)
        var worst: Float = 0
        for i in 0..<min(a.count, b.count) {
            worst = max(worst, abs(a[i].floatValue - b[i].floatValue))
        }
        return worst
    }
}

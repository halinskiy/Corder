@preconcurrency import CoreML
import Foundation
@preconcurrency import WhisperKit

/// macOS 27 Core ML can abort the whole process on a GPU prediction whose
/// output Core ML allocates itself, most often the first predictions after a
/// cold load: an uncaught NSException on `com.apple.coreml.DefaultAsyncPredictionQueue`
/// from `-[MLE5ExecutionStream prepareAsyncSubmissionForInputFeatures:...]`
/// ("Failed to add operation to E5 stream. E5RT: MPSGraph tensor shape is
/// missing or has unexpected rank"). Bug report #76 (M1 8 GB, macOS 27.2.1)
/// hit it in WhisperKit's GPU path a few seconds into a transcript, and the
/// auto-resume on the next launch hit it again. Other apps on macOS 27 see the
/// same stack (FluidVoice issue 1413), and the FluidUse project measured the
/// way out: a preallocated output backing with the synchronous prediction API
/// aborted 0 times in 20 cold runs, against about 1 in 3 with Core ML's own
/// output allocation. The exception is raised on Core ML's queue, where Swift
/// cannot catch it, so the only fix is to stay off that path.
///
/// WhisperKit runs the mel spectrogram on the GPU on every Mac, and the audio
/// encoder on the GPU on 8 GB Macs and after a Neural Engine timeout. These
/// two classes replace WhisperKit's own for those models: GPU predictions go
/// through `SafeGPUPrediction`, Neural Engine ones keep WhisperKit's async
/// call unchanged.
enum SafeGPUPrediction {
    /// Synchronous predictions block their thread for the whole GPU pass, so
    /// they run here instead of on Swift's cooperative pool, which has one
    /// thread per core and would starve every other task while 8 decode
    /// workers wait on the GPU.
    private static let queue = DispatchQueue(label: "com.3mpq.corder.gpu-predict",
                                             qos: .userInitiated,
                                             attributes: .concurrent)

    static func usesGPU(_ units: MLComputeUnits) -> Bool {
        units == .cpuAndGPU || units == .all
    }

    /// `model.prediction` on a private queue, with `output` written into a
    /// buffer allocated here. A model that does not describe `output` as a
    /// fixed multiarray still runs synchronously, just without the backing.
    static func predict(model: MLModel,
                        input: MLFeatureProvider,
                        output: String) async throws -> MLFeatureProvider {
        let options = MLPredictionOptions()
        if let backing = outputBacking(for: model, output: output) {
            options.outputBackings = [output: backing]
        }
        return try await withCheckedThrowingContinuation { cont in
            queue.async {
                do { cont.resume(returning: try model.prediction(from: input, options: options)) }
                catch { cont.resume(throwing: error) }
            }
        }
    }

    /// A fresh buffer per prediction: the result outlives the call (the
    /// decoder reads the encoder output later), and concurrent chunks must
    /// not share one.
    static func outputBacking(for model: MLModel, output: String) -> MLMultiArray? {
        guard let desc = model.modelDescription.outputDescriptionsByName[output],
              desc.type == .multiArray,
              let constraint = desc.multiArrayConstraint,
              !constraint.shape.isEmpty,
              constraint.shape.allSatisfy({ $0.intValue > 0 })
        else { return nil }
        return try? MLMultiArray(shape: constraint.shape, dataType: constraint.dataType)
    }

    static func fixedShape(of model: MLModel?, output: String, input: Bool = false) -> [Int]? {
        let byName = input ? model?.modelDescription.inputDescriptionsByName
                           : model?.modelDescription.outputDescriptionsByName
        guard let desc = byName?[output], desc.type == .multiArray,
              let constraint = desc.multiArrayConstraint else { return nil }
        return constraint.shape.map { $0.intValue }
    }
}

/// Loads like WhisperKit's default (`WhisperMLModel.loadModel`), and remembers
/// the compute units the model was loaded with.
private func loadWhisperModel(at path: URL, computeUnits: MLComputeUnits) async throws -> MLModel {
    let config = MLModelConfiguration()
    config.computeUnits = computeUnits
    return try await MLModel.load(contentsOf: path, configuration: config)
}

/// WhisperKit's `FeatureExtractor`, with GPU predictions made safe.
final class SafeFeatureExtractor: FeatureExtracting, WhisperMLModel, @unchecked Sendable {
    var model: MLModel?
    private(set) var computeUnits: MLComputeUnits = .cpuAndGPU

    func loadModel(at modelPath: URL, computeUnits: MLComputeUnits, prewarmMode: Bool) async throws {
        let loaded = try await loadWhisperModel(at: modelPath, computeUnits: computeUnits)
        self.computeUnits = computeUnits
        model = prewarmMode ? nil : loaded
    }

    var melCount: Int? {
        SafeGPUPrediction.fixedShape(of: model, output: "melspectrogram_features").flatMap { $0.count > 1 ? $0[1] : nil }
    }

    var windowSamples: Int? {
        SafeGPUPrediction.fixedShape(of: model, output: "audio", input: true).flatMap { $0.first }
    }

    func logMelSpectrogram(fromAudio inputAudio: any AudioProcessorOutputType) async throws -> (any FeatureExtractorOutputType)? {
        guard let audio = inputAudio as? MLMultiArray else {
            throw WhisperError.audioProcessingFailed("FeatureExtractor input must be MLMultiArray")
        }
        guard let model else { throw WhisperError.modelsUnavailable() }
        try Task.checkCancellation()
        let input = MelSpectrogramInput(audio: audio)
        let features = SafeGPUPrediction.usesGPU(computeUnits)
            ? try await SafeGPUPrediction.predict(model: model, input: input, output: "melspectrogram_features")
            : try await model.asyncPrediction(from: input, options: MLPredictionOptions())
        return MelSpectrogramOutput(features: features).melspectrogramFeatures
    }
}

/// WhisperKit's `AudioEncoder`, with GPU predictions made safe.
final class SafeAudioEncoder: AudioEncoding, WhisperMLModel, @unchecked Sendable {
    var model: MLModel?
    private(set) var computeUnits: MLComputeUnits = .cpuAndNeuralEngine

    func loadModel(at modelPath: URL, computeUnits: MLComputeUnits, prewarmMode: Bool) async throws {
        let loaded = try await loadWhisperModel(at: modelPath, computeUnits: computeUnits)
        self.computeUnits = computeUnits
        model = prewarmMode ? nil : loaded
    }

    var embedSize: Int? {
        SafeGPUPrediction.fixedShape(of: model, output: "encoder_output_embeds").flatMap { $0.count > 1 ? $0[1] : nil }
    }

    func encodeFeatures(_ features: any FeatureExtractorOutputType) async throws -> (any AudioEncoderOutputType)? {
        guard let features = features as? MLMultiArray else {
            throw WhisperError.audioProcessingFailed("AudioEncoder input must be MLMultiArray")
        }
        guard let model else { throw WhisperError.modelsUnavailable() }
        try Task.checkCancellation()
        let input = AudioEncoderInput(melspectrogram_features: features)
        let output = SafeGPUPrediction.usesGPU(computeUnits)
            ? try await SafeGPUPrediction.predict(model: model, input: input, output: "encoder_output_embeds")
            : try await model.asyncPrediction(from: input, options: MLPredictionOptions())
        return AudioEncoderOutput(features: output).encoder_output_embeds
    }
}

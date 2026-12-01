import Foundation
@preconcurrency import Supabase

/// Uploads a share link's screen video in the background, after the link
/// itself already exists (product decision 2026-11-30: the link is handed out
/// at once, the page plays audio until the video lands).
///
/// Video is 100-600 MB, far over Supabase Storage's free 50 MB cap, so it goes
/// to a private Backblaze B2 bucket through a presigned PUT minted by the
/// Worker (`POST /share/video-url`; the key is derived there from the JWT).
/// The share page asks the Worker per load whether the object exists, so no
/// row has to be flipped when the upload finishes.
///
/// State is lock-protected, not MainActor: Swifter handlers read it from their
/// own threads for the Share modal's progress line.
final class ShareVideoUploader: @unchecked Sendable {
    static let shared = ShareVideoUploader()

    enum State: Equatable {
        case preparing
        case uploading(Double)
        case done
        case failed(String)
        /// The Worker has no B2 configured (503) or the user is not an admin
        /// (403): nothing to show.
        case unavailable
    }

    private let lock = NSLock()
    private var states: [String: State] = [:]

    private static let videoURLEndpoint =
        URL(string: "https://corder-api.empqwork.workers.dev/share/video-url")!

    private static func key(_ meetingId: String, _ clip: ShareService.Clip?) -> String {
        clip.map { "\(meetingId)-\($0.startMs)-\($0.endMs)" } ?? meetingId
    }

    func state(meetingId: String, clip: ShareService.Clip?) -> State? {
        lock.withLock { states[Self.key(meetingId, clip)] }
    }

    private func set(_ s: State, _ k: String) {
        lock.withLock { states[k] = s }
    }

    /// Starts the upload unless one for the same meeting and range is running.
    /// Returns false when the meeting has no video on disk.
    @discardableResult
    func start(meetingId: String, videoPath: String, clip: ShareService.Clip?) -> Bool {
        // Video in share links is admin-only for now; the Worker refuses others (403).
        guard AppSettings.isAdmin else { return false }
        guard !videoPath.isEmpty, FileManager.default.fileExists(atPath: videoPath) else { return false }
        let k = Self.key(meetingId, clip)
        let begin: Bool = lock.withLock {
            switch states[k] {
            case .preparing?, .uploading?: return false
            default:
                states[k] = .preparing
                return true
            }
        }
        if begin {
            Task.detached(priority: .utility) { [self] in
                await self.run(meetingId: meetingId, videoPath: videoPath, clip: clip, key: k)
            }
        }
        return true
    }

    private func run(meetingId: String, videoPath: String, clip: ShareService.Clip?, key k: String) async {
        let range = clip.map { (startMs: $0.startMs, endMs: $0.endMs) }
        guard let file = MediaExporter.shareVideoMP4(meetingId: meetingId, videoPath: videoPath, clip: range) else {
            set(.failed("Could not prepare the video."), k)
            return
        }
        let size = ((try? FileManager.default.attributesOfItem(atPath: file.path))?[.size] as? NSNumber)?.int64Value ?? 0
        var lastError = "Could not upload the video."
        for attempt in 1...3 {
            do {
                try await uploadOnce(meetingId: meetingId, clip: clip, file: file, size: size, key: k)
                set(.done, k)
                FileLogger.log("ShareVideoUploader: \(k) uploaded (\(size / 1_048_576) MB)")
                return
            } catch UploadError.unavailable {
                set(.unavailable, k)
                FileLogger.log("ShareVideoUploader: video sharing not configured on the Worker")
                return
            } catch {
                lastError = "Could not upload the video."
                FileLogger.log("ShareVideoUploader: \(k) attempt \(attempt) failed: \(error)")
                if attempt < 3 { try? await Task.sleep(nanoseconds: UInt64(attempt) * 5_000_000_000) }
            }
        }
        set(.failed(lastError), k)
    }

    private enum UploadError: Error { case unavailable, sign(String), put(Int, String) }

    private func uploadOnce(meetingId: String, clip: ShareService.Clip?, file: URL, size: Int64, key k: String) async throws {
        let jwt = try await SupabaseClientHolder.shared.auth.session.accessToken

        var req = URLRequest(url: Self.videoURLEndpoint)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(jwt)", forHTTPHeaderField: "Authorization")
        req.timeoutInterval = 30
        var body: [String: Any] = ["meeting_id": meetingId, "size": size]
        if let clip {
            body["clip_start_ms"] = clip.startMs
            body["clip_end_ms"] = clip.endMs
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await NetworkPolicy.data(for: req, channel: .share)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? -1
        if status == 503 || status == 403 { throw UploadError.unavailable }
        struct SignResp: Decodable { let ok: Bool; let exists: Bool?; let upload_url: String? }
        guard (200..<300).contains(status),
              let signed = try? JSONDecoder().decode(SignResp.self, from: data), signed.ok else {
            throw UploadError.sign(String(data: data, encoding: .utf8)?.prefix(200).description ?? "")
        }
        if signed.exists == true { return }
        guard let s = signed.upload_url, let putURL = URL(string: s) else { throw UploadError.sign("no url") }

        set(.uploading(0), k)
        var put = URLRequest(url: putURL)
        put.httpMethod = "PUT"
        put.setValue("video/mp4", forHTTPHeaderField: "Content-Type")
        // Generous: hundreds of MB on a home uplink.
        put.timeoutInterval = 600
        let progress = ProgressDelegate { [weak self] fraction in self?.set(.uploading(fraction), k) }
        let (putData, putResp) = try await NetworkPolicy.upload(
            for: put, fromFile: file, channel: .share, delegate: progress)
        let putStatus = (putResp as? HTTPURLResponse)?.statusCode ?? -1
        guard (200..<300).contains(putStatus) else {
            throw UploadError.put(putStatus, String(data: putData, encoding: .utf8)?.prefix(200).description ?? "")
        }
    }

    private final class ProgressDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
        let onProgress: (Double) -> Void
        init(_ onProgress: @escaping (Double) -> Void) { self.onProgress = onProgress }
        func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64,
                        totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
            guard totalBytesExpectedToSend > 0 else { return }
            onProgress(min(1, Double(totalBytesSent) / Double(totalBytesExpectedToSend)))
        }
    }
}

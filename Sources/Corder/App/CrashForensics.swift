import Foundation
import Darwin

/// Puts the reason of an abrupt exit into the log on the NEXT launch.
///
/// A bug report is only `/tmp/corder.log`, and a crashed process writes
/// nothing on its way out: report #74/#75 (M1 8 GB, 0.15.143) just stopped
/// four seconds into an on-device transcription and resumed with
/// `applicationDidFinishLaunching`, with no way to tell a crash from a Force
/// Quit or a memory kill. So at launch we leave a marker that a clean quit
/// removes; if the next launch still finds it, the previous run died, and we
/// look for the crash report macOS wrote for it in
/// `~/Library/Logs/DiagnosticReports` and log its gist (exception, the
/// crashed thread's top frames, the abort message). No report next to an
/// unclean exit means a Force Quit or the system killing the process.
enum CrashForensics {
    nonisolated static var markerURL: URL {
        AppPaths.supportRoot.appendingPathComponent("running.json")
    }

    nonisolated static var reportDirs: [URL] {
        let logs = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Logs/DiagnosticReports", isDirectory: true)
        return [logs, logs.appendingPathComponent("Retired", isDirectory: true)]
    }

    /// Call once, first thing at launch: report on the previous run, then
    /// arm the marker for this one.
    static func launch(version: String) {
        let fm = FileManager.default
        if let data = try? Data(contentsOf: markerURL),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let pid = (obj["pid"] as? NSNumber)?.int32Value ?? 0
            let launched = (obj["launched"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) }
            let prevVersion = obj["version"] as? String ?? "?"
            // A previous instance that is STILL running (this launch will reap
            // it) did not crash, it just has not quit yet.
            if pid > 0, pid != getpid(), kill(pid, 0) == 0 {
                FileLogger.log("CrashForensics: previous run pid \(pid) is still alive, not an unclean exit")
            } else {
                let since = launched.map { ISO8601DateFormatter().string(from: $0) } ?? "?"
                FileLogger.log("CrashForensics: unclean exit, the previous run (pid \(pid), \(prevVersion), launched \(since)) ended without a clean quit")
                if let report = findReport(in: reportDirs, since: launched ?? Date().addingTimeInterval(-86_400)),
                   let text = try? String(contentsOf: report, encoding: .utf8),
                   let lines = summarize(ips: text) {
                    FileLogger.log("CrashForensics: crash report \(report.lastPathComponent)")
                    for line in lines { FileLogger.log("CrashForensics:   \(line)") }
                } else {
                    FileLogger.log("CrashForensics: no crash report from macOS: a Force Quit, the system killing it (memory) or a power loss")
                }
            }
        }
        try? fm.createDirectory(at: AppPaths.supportRoot, withIntermediateDirectories: true)
        let me: [String: Any] = [
            "pid": Int(getpid()),
            "launched": Date().timeIntervalSince1970,
            "version": version,
        ]
        if let data = try? JSONSerialization.data(withJSONObject: me) {
            try? data.write(to: markerURL, options: .atomic)
        }
    }

    /// Clean quit: drop the marker, but only our own (a newer instance that
    /// reaped us has already written its own).
    static func cleanQuit() {
        guard let data = try? Data(contentsOf: markerURL),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (obj["pid"] as? NSNumber)?.int32Value == getpid() else { return }
        try? FileManager.default.removeItem(at: markerURL)
    }

    /// This process's physical memory footprint (what Activity Monitor shows
    /// as Memory and what a memory kill is judged by), in MB. 0 if unknown.
    nonisolated static func footprintMB() -> Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return 0 }
        return Int(info.phys_footprint / 1_048_576)
    }

    /// Newest `Corder*.ips` written at or after `since` (a little slack for
    /// clock rounding), across the given folders.
    nonisolated static func findReport(in dirs: [URL], since: Date) -> URL? {
        let fm = FileManager.default
        var best: (url: URL, date: Date)?
        for dir in dirs {
            guard let items = try? fm.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: [.contentModificationDateKey]) else { continue }
            for url in items where url.pathExtension == "ips" && url.lastPathComponent.hasPrefix("Corder") {
                let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate ?? .distantPast
                guard date >= since.addingTimeInterval(-5) else { continue }
                if best == nil || date > best!.date { best = (url, date) }
            }
        }
        return best?.url
    }

    /// The gist of a macOS `.ips` report: one header line (kind, exception,
    /// termination), the abort / assertion messages, then the top frames of
    /// the crashed thread (or of the last exception backtrace). Nil when the
    /// text is not an `.ips` report.
    nonisolated static func summarize(ips: String, maxFrames: Int = 12) -> [String]? {
        // An .ips is a one-line JSON header, a newline, then a JSON body.
        guard let split = ips.firstIndex(of: "\n") else { return nil }
        let headerText = String(ips[..<split])
        let bodyText = String(ips[ips.index(after: split)...])
        guard let header = (try? JSONSerialization.jsonObject(with: Data(headerText.utf8))) as? [String: Any] else {
            return nil
        }
        let body = (try? JSONSerialization.jsonObject(with: Data(bodyText.utf8))) as? [String: Any] ?? [:]

        var out: [String] = []
        let kind = header["bug_type"] as? String ?? "?"
        let when = header["timestamp"] as? String ?? "?"
        let ver = header["app_version"] as? String ?? "?"
        var head = "bug_type \(kind), \(ver), at \(when)"
        if let ex = body["exception"] as? [String: Any] {
            let type = ex["type"] as? String ?? "?"
            let signal = ex["signal"] as? String
            let subtype = ex["subtype"] as? String
            head += ", \(type)"
            if let signal { head += " (\(signal))" }
            if let subtype { head += " \(subtype)" }
        }
        if let term = body["termination"] as? [String: Any] {
            let ind = term["indicator"] as? String ?? (term["code"].map { "\($0)" } ?? "?")
            let by = term["byProc"] as? String
            head += ", termination \(ind)" + (by.map { " by \($0)" } ?? "")
        }
        out.append(head)

        // Application-specific info: abort() / assertion / fatalError text.
        if let asi = body["asi"] as? [String: Any] {
            for (image, value) in asi.sorted(by: { $0.key < $1.key }) {
                let msgs = (value as? [String]) ?? [String(describing: value)]
                for msg in msgs.prefix(3) {
                    out.append("asi \(image): \(msg.prefix(300))")
                }
            }
        }

        let images = (body["usedImages"] as? [[String: Any]]) ?? []
        func frameLine(_ i: Int, _ f: [String: Any]) -> String {
            let idx = (f["imageIndex"] as? NSNumber)?.intValue ?? -1
            let image = (idx >= 0 && idx < images.count ? images[idx]["name"] as? String : nil) ?? "?"
            if let sym = f["symbol"] as? String {
                let loc = (f["symbolLocation"] as? NSNumber)?.intValue ?? 0
                return "#\(i) \(image) \(sym.prefix(160)) + \(loc)"
            }
            let off = (f["imageOffset"] as? NSNumber)?.intValue ?? 0
            return "#\(i) \(image) +\(off)"
        }

        if let bt = body["lastExceptionBacktrace"] as? [[String: Any]], !bt.isEmpty {
            out.append("last exception backtrace:")
            for (i, f) in bt.prefix(maxFrames).enumerated() { out.append(frameLine(i, f)) }
        }
        let threads = (body["threads"] as? [[String: Any]]) ?? []
        let faulting = (body["faultingThread"] as? NSNumber)?.intValue
            ?? threads.firstIndex(where: { ($0["triggered"] as? Bool) == true })
        if let t = faulting, t >= 0, t < threads.count {
            let thread = threads[t]
            let queue = thread["queue"] as? String
            out.append("crashed thread \(t)" + (queue.map { " (\($0))" } ?? ""))
            let frames = (thread["frames"] as? [[String: Any]]) ?? []
            for (i, f) in frames.prefix(maxFrames).enumerated() { out.append(frameLine(i, f)) }
        }
        return out
    }
}

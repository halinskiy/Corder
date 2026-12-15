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
///
/// Report #76 (0.15.144) showed the gaps: a crash 14 s before the relaunch
/// had no report yet (macOS writes it a little later), and the Core ML abort
/// carried its reason only in the exception, not in `asi`. So the reason of an
/// uncaught Objective-C exception is now logged by the dying process itself,
/// the report is looked for again a while after launch, and a memory kill is
/// told apart by the JetsamEvent report macOS writes for it.
enum CrashForensics {
    /// The previous run ended without `applicationWillTerminate` (crash,
    /// Force Quit, memory kill, power loss). Set by `launch`.
    nonisolated(unsafe) private(set) static var previousRunEndedUncleanly = false

    nonisolated static var markerURL: URL {
        AppPaths.supportRoot.appendingPathComponent("running.json")
    }

    nonisolated static var reportDirs: [URL] {
        let logs = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first!
            .appendingPathComponent("Logs/DiagnosticReports", isDirectory: true)
        return [logs, logs.appendingPathComponent("Retired", isDirectory: true)]
    }

    /// Where macOS puts JetsamEvent (memory kill) reports. Readable by an
    /// admin user; a standard user just gets no verdict.
    nonisolated static var systemReportDirs: [URL] {
        let logs = URL(fileURLWithPath: "/Library/Logs/DiagnosticReports", isDirectory: true)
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
                previousRunEndedUncleanly = true
                let since = launched.map { ISO8601DateFormatter().string(from: $0) } ?? "?"
                FileLogger.log("CrashForensics: unclean exit, the previous run (pid \(pid), \(prevVersion), launched \(since)) ended without a clean quit")
                let start = launched ?? Date().addingTimeInterval(-86_400)
                if !logReport(since: start, late: false) {
                    if let jetsam = jetsamVerdict(in: systemReportDirs, since: start, pid: pid) {
                        FileLogger.log("CrashForensics: \(jetsam)")
                    } else {
                        FileLogger.log("CrashForensics: no crash report from macOS yet: a Force Quit, the system killing it (memory) or a power loss")
                    }
                    // macOS writes the report some seconds after the crash; a
                    // quick relaunch gets here first. Look again later.
                    for delay in [30.0, 120.0] {
                        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + delay) {
                            lateCheck(since: start, pid: pid)
                        }
                    }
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

    nonisolated(unsafe) private static var lateFound = false
    private static let lateLock = NSLock()

    private nonisolated static func lateCheck(since: Date, pid: Int32) {
        lateLock.lock(); defer { lateLock.unlock() }
        guard !lateFound else { return }
        if logReport(since: since, late: true) { lateFound = true; return }
        if let jetsam = jetsamVerdict(in: systemReportDirs, since: since, pid: pid) {
            FileLogger.log("CrashForensics: (late) \(jetsam)")
            lateFound = true
        }
    }

    /// Logs the gist of the newest Corder crash report since `since`.
    /// False when there is none (yet).
    @discardableResult
    private nonisolated static func logReport(since: Date, late: Bool) -> Bool {
        guard let report = findReport(in: reportDirs, since: since),
              let text = try? String(contentsOf: report, encoding: .utf8),
              let lines = summarize(ips: text) else { return false }
        FileLogger.log("CrashForensics: crash report \(report.lastPathComponent)\(late ? " (written after this launch)" : "")")
        for line in lines { FileLogger.log("CrashForensics:   \(line)") }
        return true
    }

    /// One line when a JetsamEvent report since `since` lists the previous
    /// run (by pid, or by name when the pid is unknown) as killed.
    nonisolated static func jetsamVerdict(in dirs: [URL], since: Date, pid: Int32) -> String? {
        let fm = FileManager.default
        for dir in dirs {
            guard let items = try? fm.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: [.contentModificationDateKey]) else { continue }
            for url in items where url.pathExtension == "ips" && url.lastPathComponent.hasPrefix("JetsamEvent") {
                let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate ?? .distantPast
                guard date >= since.addingTimeInterval(-5),
                      let text = try? String(contentsOf: url, encoding: .utf8),
                      let verdict = jetsamVerdict(ips: text, pid: pid) else { continue }
                return "\(verdict) (\(url.lastPathComponent))"
            }
        }
        return nil
    }

    nonisolated static func jetsamVerdict(ips: String, pid: Int32) -> String? {
        guard let split = ips.firstIndex(of: "\n"),
              let body = (try? JSONSerialization.jsonObject(
                with: Data(ips[ips.index(after: split)...].utf8))) as? [String: Any],
              let procs = body["processes"] as? [[String: Any]] else { return nil }
        let match = procs.first { p in
            guard p["reason"] != nil else { return false }
            if pid > 0, let pp = (p["pid"] as? NSNumber)?.int32Value { return pp == pid }
            return (p["name"] as? String) == "Corder"
        }
        guard let p = match else { return nil }
        let reason = p["reason"] as? String ?? "?"
        let mb = ((p["rpages"] as? NSNumber)?.intValue ?? 0) * Int(getpagesize()) / 1_048_576
        let largest = body["largestProcess"] as? String
        return "macOS killed it for memory (\(reason), \(mb) MB resident"
            + (largest.map { ", largest process \($0)" } ?? "") + ")"
    }

    /// Logs an uncaught Objective-C exception (name, reason, top of the
    /// stack) from the dying process. Core ML raises its aborts as exceptions
    /// on its own queues (report #76) and the crash report keeps the reason
    /// only in a field older macOS versions do not write.
    static func installExceptionLogger() {
        NSSetUncaughtExceptionHandler { exception in
            let frames = exception.callStackSymbols.prefix(8).joined(separator: " | ")
            FileLogger.logNow("CrashForensics: uncaught exception \(exception.name.rawValue): \(exception.reason ?? "?"), stack: \(frames)")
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

        // The uncaught exception's own reason (Core ML's aborts carry it here,
        // not in asi).
        if let reason = body["exceptionReason"] as? [String: Any] {
            let name = reason["name"] as? String ?? reason["type"] as? String ?? "?"
            let msg = reason["composed_message"] as? String ?? reason["format_string"] as? String ?? "?"
            out.append("exception \(name): \(msg.prefix(400))")
        }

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
        // What else was running: a Core ML compile on another queue at the
        // moment of an abort points to a race (FluidVoice issue 1413).
        var queues: [String] = []
        for (i, thread) in threads.enumerated() where i != faulting {
            if let q = thread["queue"] as? String, !queues.contains(q) { queues.append(q) }
        }
        if !queues.isEmpty {
            out.append("other queues: " + queues.prefix(12).joined(separator: ", "))
        }
        return out
    }
}

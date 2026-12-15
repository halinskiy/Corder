import Foundation
import XCTest
@testable import Corder

final class CrashForensicsTests: XCTestCase {
    private let sample = """
    {"app_name":"Corder","timestamp":"2026-12-14 14:49:13.00 +0400","app_version":"0.15.143","bug_type":"309","name":"Corder"}
    {"exception":{"type":"EXC_CRASH","signal":"SIGABRT"},"termination":{"indicator":"Abort trap: 6","byProc":"Corder"},\
    "asi":{"MetalPerformanceShadersGraph":["failed assertion `MPSGraph out of memory'"]},\
    "faultingThread":1,"threads":[{"frames":[]},{"triggered":true,"queue":"com.apple.root.user-initiated-qos.cooperative",\
    "frames":[{"imageOffset":100,"symbol":"__pthread_kill","symbolLocation":8,"imageIndex":0},\
    {"imageOffset":200,"imageIndex":1},{"imageOffset":300,"symbol":"abort","symbolLocation":4,"imageIndex":9}]}],\
    "usedImages":[{"name":"libsystem_kernel.dylib"},{"name":"MetalPerformanceShadersGraph"}]}
    """

    func testSummarizePicksExceptionAssertionAndCrashedThread() throws {
        let lines = try XCTUnwrap(CrashForensics.summarize(ips: sample))
        XCTAssertEqual(lines.first, "bug_type 309, 0.15.143, at 2026-12-14 14:49:13.00 +0400, EXC_CRASH (SIGABRT), termination Abort trap: 6 by Corder")
        XCTAssertTrue(lines.contains("asi MetalPerformanceShadersGraph: failed assertion `MPSGraph out of memory'"))
        XCTAssertTrue(lines.contains("crashed thread 1 (com.apple.root.user-initiated-qos.cooperative)"))
        XCTAssertTrue(lines.contains("#0 libsystem_kernel.dylib __pthread_kill + 8"))
        XCTAssertTrue(lines.contains("#1 MetalPerformanceShadersGraph +200"))
        // Image index outside usedImages must not crash the summary.
        XCTAssertTrue(lines.contains("#2 ? abort + 4"))
    }

    func testSummarizeRejectsNonIPS() {
        XCTAssertNil(CrashForensics.summarize(ips: "not a crash report"))
        XCTAssertNil(CrashForensics.summarize(ips: "plain text\nmore"))
    }

    func testFindReportTakesNewestCorderReportSinceLaunch() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("crashforensics-\(UUID().uuidString)")
        let retired = dir.appendingPathComponent("Retired")
        try fm.createDirectory(at: retired, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }

        let launched = Date().addingTimeInterval(-600)
        func write(_ url: URL, age: TimeInterval) throws {
            try sample.write(to: url, atomically: true, encoding: .utf8)
            try fm.setAttributes([.modificationDate: Date().addingTimeInterval(-age)], ofItemAtPath: url.path)
        }
        try write(dir.appendingPathComponent("Corder-old.ips"), age: 3600)     // before launch
        try write(dir.appendingPathComponent("Qeepl-new.ips"), age: 10)        // other app
        try write(dir.appendingPathComponent("Corder-mid.ips"), age: 300)
        try write(retired.appendingPathComponent("Corder-new.ips"), age: 60)

        let found = CrashForensics.findReport(in: [dir, retired], since: launched)
        XCTAssertEqual(found?.lastPathComponent, "Corder-new.ips")
        XCTAssertNil(CrashForensics.findReport(in: [dir], since: Date()))
    }

    /// Report #76: the Core ML abort's reason lives in exceptionReason, and a
    /// compile on another queue is the clue to a race.
    func testSummarizeLogsExceptionReasonAndOtherQueues() throws {
        let ips = """
        {"app_name":"Corder","timestamp":"2026-12-15 10:14:09.00 +0000","app_version":"0.15.144","bug_type":"309"}
        {"exception":{"type":"EXC_CRASH","signal":"SIGABRT"},\
        "exceptionReason":{"name":"NSGenericException","type":"objc-exception",\
        "composed_message":"Failed to add operation to E5 stream. E5RT: MPSGraph tensor shape is missing or has unexpected rank (expected 3, got 0) (2)"},\
        "faultingThread":1,"threads":[{"queue":"com.apple.main-thread","frames":[]},\
        {"triggered":true,"queue":"com.apple.coreml.DefaultAsyncPredictionQueue","frames":[]},\
        {"queue":"com.apple.coreml.MLE5ProgramLibrary.lazyInitQueue","frames":[]},\
        {"queue":"com.apple.main-thread","frames":[]}],"usedImages":[]}
        """
        let lines = try XCTUnwrap(CrashForensics.summarize(ips: ips))
        XCTAssertTrue(lines.contains("exception NSGenericException: Failed to add operation to E5 stream. E5RT: MPSGraph tensor shape is missing or has unexpected rank (expected 3, got 0) (2)"))
        XCTAssertTrue(lines.contains("crashed thread 1 (com.apple.coreml.DefaultAsyncPredictionQueue)"))
        XCTAssertEqual(lines.last, "other queues: com.apple.main-thread, com.apple.coreml.MLE5ProgramLibrary.lazyInitQueue")
    }

    func testJetsamVerdictFindsTheKilledRun() {
        let ips = """
        {"bug_type":"298","timestamp":"2026-12-15 10:20:55.00 +0000"}
        {"largestProcess":"Corder","processes":[{"name":"WindowServer","pid":150,"rpages":9000},\
        {"name":"Corder","pid":82614,"rpages":131072,"reason":"vm-pageshortage"},\
        {"name":"Safari","pid":700,"rpages":100,"reason":"per-process-limit"}]}
        """
        let mb = 131_072 * Int(getpagesize()) / 1_048_576
        XCTAssertEqual(CrashForensics.jetsamVerdict(ips: ips, pid: 82614),
                       "macOS killed it for memory (vm-pageshortage, \(mb) MB resident, largest process Corder)")
        XCTAssertNil(CrashForensics.jetsamVerdict(ips: ips, pid: 1234))      // another run
        XCTAssertNil(CrashForensics.jetsamVerdict(ips: "plain", pid: 82614))
    }

    func testFootprintIsPositive() {
        XCTAssertGreaterThan(CrashForensics.footprintMB(), 0)
    }
}

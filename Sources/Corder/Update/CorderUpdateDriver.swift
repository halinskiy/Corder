import AppKit
import Sparkle

/// Sparkle `SPUUserDriver` implementation that drives the React-side
/// update modal living inside the Library WKWebView. Every phase
/// builds a fresh `UpdateModalState` and pushes it through
/// `UpdateBridge`; the WebView posts back `primary` / `dismiss`
/// actions, which the bridge routes to the reply callbacks we stash
/// here.
@MainActor
final class CorderUpdateDriver: NSObject, SPUUserDriver {

    private var bridge: UpdateBridge { UpdateBridge.shared }
    private var pendingUserInitiatedCheck = false
    /// Cached version + release notes so we can keep the modal
    /// up-to-date through download / extract phases without losing
    /// the headline the user already saw.
    private var lastVersion: String = ""
    private var lastReleaseNotes: String? = nil
    /// True while the CURRENT update flow should proceed SILENTLY in the
    /// background and install on the next quit (no modal, no mid-session
    /// relaunch): a non-user-initiated check when "Automatic updates" is on OR
    /// the update is CRITICAL (which forces it even with the toggle off). Set
    /// in `showUpdateFound` (the one entry point that carries the state + item)
    /// and read by the download / extract / ready callbacks, which don't get
    /// the state. A user-INITIATED check never sets this, the modal shows so
    /// the click has visible feedback.
    private var flowSilent = false
    /// Silent flow: the downloaded update's reply, held until a quiet moment.
    private var pendingQuietInstall: ((SPUUserUpdateChoice) -> Void)?
    private var quietInstallTimer: Timer?
    /// Build number (CFBundleVersion) of the update Sparkle is holding.
    private var heldBuild = 0
    /// Quiet-timer ticks since the held update was last compared to the feed.
    private var ticksSinceFreshCheck = 0

    // MARK: - Stale download guard
    //
    // Sparkle keeps an update it downloaded (or began installing) and hands
    // THAT one back on the next check or quit, without asking whether a newer
    // release came out meanwhile. Someone a few releases behind got the next
    // build first and the latest only on the check after it: two updates in a
    // row (05.12: 0.15.133 installed while 0.15.135 was already out, 0.15.135
    // offered 40 s later). Before installing a held update we now compare it
    // with the feed; if a newer build is there, the held one is cancelled and
    // a fresh check fetches the latest instead.

    /// Highest `sparkle:version` in the appcast, nil when it can't be read.
    static func latestBuildInFeed() async -> Int? {
        guard let s = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String,
              let url = URL(string: s) else { return nil }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let xml = String(data: data, encoding: .utf8),
              xml.contains("<item>") else { return nil }
        // Only builds this Mac can run count: an item that needs a newer
        // macOS would otherwise look "newer" forever and loop the guard.
        let os = ProcessInfo.processInfo.operatingSystemVersion
        func fits(_ v: String) -> Bool {
            let p = v.split(separator: ".").compactMap { Int($0) } + [0, 0, 0]
            return (p[0], p[1], p[2]) <= (os.majorVersion, os.minorVersion, os.patchVersion)
        }
        func tag(_ name: String, in item: String) -> String? {
            guard let a = item.range(of: "<\(name)>"),
                  let b = item.range(of: "</\(name)>", range: a.upperBound..<item.endIndex) else { return nil }
            return String(item[a.upperBound..<b.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return xml.components(separatedBy: "<item>").dropFirst()
            .filter { fits(tag("sparkle:minimumSystemVersion", in: $0) ?? "0") }
            .compactMap { tag("sparkle:version", in: $0).flatMap { Int($0) } }
            .max()
    }

    /// True when the feed has a newer build than `build`.
    private static func isStale(_ build: Int) async -> Bool {
        guard build > 0, let latest = await latestBuildInFeed() else { return false }
        return latest > build
    }

    /// Cancel the held update (`.skip` on a ready/installing update cancels it
    /// without skipping that version) and check again, which finds the latest.
    private func replaceStale(_ reply: (SPUUserUpdateChoice) -> Void, userInitiated: Bool) {
        FileLogger.log("UpdateDriver: held update \(heldBuild) is stale, a newer build is in the feed → cancel it and fetch the latest")
        heldBuild = 0
        reply(.skip)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if userInitiated { UpdateController.shared.checkForUpdates(nil) }
            else { UpdateController.shared.checkInBackground() }
        }
    }

    private func installIfQuiet() {
        guard let reply = pendingQuietInstall else {
            quietInstallTimer?.invalidate(); quietInstallTimer = nil
            return
        }
        guard RecordingStateSnapshot.read() == .idle, !AppContext.shared.recordingStarting,
              !TranscriptionPipeline.shared.isBusy,
              !(LibraryWindow.shared.isOnScreen) else { return }
        // kCGAnyInputEventType: seconds since the last key, click or move.
        let anyInput = CGEventType(rawValue: ~0) ?? .null
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        guard idle >= 15 * 60 else { return }
        FileLogger.log("UpdateDriver: quiet moment (idle \(Int(idle)) s, nothing recording or transcribing), installing the downloaded update")
        pendingQuietInstall = nil
        quietInstallTimer?.invalidate(); quietInstallTimer = nil
        Task { @MainActor [weak self] in
            guard let self else { return }
            if await Self.isStale(self.heldBuild) { self.replaceStale(reply, userInitiated: false) }
            else { reply(.install) }
        }
    }

    /// Quiet timer tick: install if quiet; about once an hour also make sure
    /// the held update is still the latest, so a quit never installs an old one.
    private func quietTick() {
        ticksSinceFreshCheck += 1
        if ticksSinceFreshCheck >= 12, pendingQuietInstall != nil {
            ticksSinceFreshCheck = 0
            Task { @MainActor [weak self] in
                guard let self, await Self.isStale(self.heldBuild),
                      let reply = self.pendingQuietInstall else { return }
                self.pendingQuietInstall = nil
                self.quietInstallTimer?.invalidate(); self.quietInstallTimer = nil
                self.replaceStale(reply, userInitiated: false)
            }
            return
        }
        installIfQuiet()
    }

    /// The user clicked the pill while a silent update waits for a quiet
    /// moment. Sparkle ignores a new check while that session is open, so
    /// the click must answer the held reply or it does nothing.
    func installPendingNow() -> Bool {
        guard let reply = pendingQuietInstall else { return false }
        guard RecordingStateSnapshot.read() == .idle, !AppContext.shared.recordingStarting else { return false }
        pendingQuietInstall = nil
        quietInstallTimer?.invalidate(); quietInstallTimer = nil
        FileLogger.log("UpdateDriver: pill clicked with a downloaded silent update, installing now")
        Task { @MainActor [weak self] in
            guard let self else { return }
            if await Self.isStale(self.heldBuild) { self.replaceStale(reply, userInitiated: true) }
            else { reply(.install) }
        }
        return true
    }

    /// The app is about to quit with a silent update still waiting for a
    /// quiet moment: hand it back to Sparkle as "install after quit".
    func releasePendingInstallForQuit() {
        guard let reply = pendingQuietInstall else { return }
        pendingQuietInstall = nil
        quietInstallTimer?.invalidate(); quietInstallTimer = nil
        FileLogger.log("UpdateDriver: quitting with a pending silent update, installing it after quit")
        reply(.dismiss)
    }

    // MARK: - Permission request

    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        reply(.init(automaticUpdateChecks: true, sendSystemProfile: false))
    }

    // MARK: - User-initiated check

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        pendingUserInitiatedCheck = true
        bridge.onDismiss = { cancellation() }
        bridge.onPrimary = { }
        // A check usually answers well under a second, so flashing a
        // placeholder card first and swapping it for the result looked
        // broken. Show the result straight away; only a slow check gets a
        // neutral "Checking" card (no Install button) after a beat.
        checkingCard?.cancel()
        checkingCard = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard let self, !Task.isCancelled, self.pendingUserInitiatedCheck else { return }
            self.push(visible: true, phase: "available", primaryLabel: "",
                      primaryEnabled: false, statusLine: nil,
                      showsProgress: false, progress: 0,
                      versionOverride: "Checking for updates")
        }
    }

    private var checkingCard: Task<Void, Never>?

    // MARK: - Update found

    func showUpdateFound(with appcastItem: SUAppcastItem, state updateState: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {
        checkingCard?.cancel(); checkingCard = nil
        pendingUserInitiatedCheck = false
        lastVersion = appcastItem.displayVersionString
        lastReleaseNotes = htmlToPlain(appcastItem.itemDescription ?? "")
        FileLogger.log("UpdateDriver: showUpdateFound stage=\(updateState.stage.rawValue) version=\(appcastItem.displayVersionString)")
        heldBuild = Int(appcastItem.versionString) ?? 0

        // A resumed download or install from earlier: make sure it is still
        // the latest before offering or installing it (see the stale guard).
        if updateState.stage != .notDownloaded {
            Task { @MainActor [weak self] in
                guard let self else { return }
                if await Self.isStale(self.heldBuild) {
                    self.replaceStale(reply, userInitiated: updateState.userInitiated)
                } else {
                    self.presentUpdateFound(appcastItem, state: updateState, reply: reply)
                }
            }
            return
        }
        presentUpdateFound(appcastItem, state: updateState, reply: reply)
    }

    private func presentUpdateFound(_ appcastItem: SUAppcastItem, state updateState: SPUUserUpdateState, reply: @escaping (SPUUserUpdateChoice) -> Void) {

        // SILENT background flow: a non-user-initiated check when Automatic
        // updates is on, OR a CRITICAL update (forced even with the toggle
        // off). Download silently and install on the NEXT quit (see showReady),
        // never showing the modal. A user-initiated check ALWAYS shows the
        // modal below so the click has visible feedback. No recording guard is
        // needed here: the install is deferred to quit, so nothing relaunches
        // mid-session; only a background download runs now, which is harmless.
        flowSilent = !updateState.userInitiated
            && (AppSettings.autoUpdate || appcastItem.isCriticalUpdate)
        if flowSilent {
            FileLogger.log("UpdateDriver: SILENT flow (auto=\(AppSettings.autoUpdate) critical=\(appcastItem.isCriticalUpdate)) → background download + install on quit, no modal")
            reply(.install)
            return
        }

        // The button label is ALWAYS "Install" through the whole flow
        // never a frozen "Installing…" verb. Progress is shown inside
        // the button (an in-button fill), not by swapping the text.
        let phase: String
        let readyToInstall: Bool
        switch updateState.stage {
        case .notDownloaded:
            phase = "available";       readyToInstall = false
        case .downloaded:
            phase = "readyToInstall";  readyToInstall = true
        case .installing:
            // A resumed install. Present it as a RESTING "ready to
            // install" card (enabled "Install", no spinner), NOT an
            // in-progress one. The modal must not animate before the
            // user clicks; the click resumes the install. (Showing this
            // as "installing" made the progress bar fill on its own at
            // rest, which read as "it's doing something I didn't ask
            // for".)
            phase = "readyToInstall";  readyToInstall = true
        @unknown default:
            phase = "available";       readyToInstall = false
        }

        bridge.onPrimary = { [weak self] in
            // NEVER install while a recording is live. Installing terminates +
            // relaunches the app (see showInstallingUpdate), which KILLS the
            // in-flight recording, a tester lost a meeting exactly this way
            // (RecordingRecovery logged it "unsalvageable (0ms)"). Defer: keep
            // the update pill lit (appcast still offers it) and tell the user to
            // finish first. The install runs when they click again after Stop.
            if RecordingStateSnapshot.read() != .idle {
                FileLogger.log("UpdateDriver: onPrimary while RECORDING → deferring install, not terminating")
                self?.pushPhase(phase, primaryLabel: "Install", primaryEnabled: true)
                LibraryWindow.shared.postToast(
                    title: L.notif("notif_update_recording_title"),
                    body: L.notif("notif_update_recording_body"),
                    kind: "error")
                reply(.dismiss)
                self?.armFreshCheckAfterDismiss()
                return
            }
            FileLogger.log("UpdateDriver: onPrimary(showUpdateFound) phase=\(phase) → reply(.install)")
            // Reflect that work started (button shows the in-button
            // progress fill, label stays "Install", button disabled).
            self?.pushPhase(readyToInstall ? "installing" : "downloading",
                            primaryLabel: "Install", primaryEnabled: false)
            // Hand off to Sparkle. Sparkle drives download → extract →
            // install and terminates US via `showInstallingUpdate`
            // (proven to terminate + relaunch cleanly). We must NOT call
            // NSApp.terminate here too: a second termination races
            // Sparkle's install/relaunch handshake and wedges the update
            // at "Installing…" forever, that was the real hang.
            reply(.install)
        }
        bridge.onDismiss = { reply(.dismiss) }

        push(visible: true, phase: phase, primaryLabel: "Install",
             primaryEnabled: true,
             statusLine: phase == "available"
                ? "Tap Install to download and install."
                : "Ready to install. We'll relaunch Corder.",
             showsProgress: false, progress: 0)
    }

    // MARK: - Release notes

    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {
        let text = String(data: downloadData.data, encoding: .utf8) ?? ""
        lastReleaseNotes = htmlToPlain(text)
        if flowSilent { return }
        // Re-push so React picks up the freshly-loaded notes.
        push(visible: true, phase: "available",
             primaryLabel: "Update", primaryEnabled: true,
             statusLine: "Tap Update to download and install.",
             showsProgress: false, progress: 0)
    }

    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: Error) { _ = error }

    // MARK: - No update found

    func showUpdateNotFoundWithError(_ error: Error, acknowledgement: @escaping () -> Void) {
        checkingCard?.cancel(); checkingCard = nil
        _ = error
        guard pendingUserInitiatedCheck else { acknowledgement(); return }
        pendingUserInitiatedCheck = false
        lastVersion = ""
        lastReleaseNotes = nil
        bridge.onPrimary = { [weak self] in
            acknowledgement()
            self?.hide()
        }
        bridge.onDismiss = { [weak self] in
            acknowledgement()
            self?.hide()
        }
        // No-update modal: title states the conclusion ("You're up to
        // date"), the status line just confirms with the current
        // version, and the only action is "OK", there's nothing to
        // install, so the previous "Update available" / "Update now"
        // labels were straight-up misleading (Костя caught this).
        // No-update modal: just a confirmation card. Primary (Update
        // now / OK) is suppressed, there's literally nothing to do
        // here, so the only affordance is the secondary "Later" which
        // dismisses the dialog. Empty `primaryLabel` is the contract
        // the React side reads to hide the primary slot.
        let current = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? ""
        push(visible: true, phase: "upToDate",
             primaryLabel: "", primaryEnabled: false,
             statusLine: current.isEmpty ? nil : "Corder \(current)",
             showsProgress: false, progress: 0,
             versionOverride: "You're up to date")
    }

    // MARK: - Updater error

    func showUpdaterError(_ error: Error, acknowledgement: @escaping () -> Void) {
        checkingCard?.cancel(); checkingCard = nil
        bridge.onPrimary = { [weak self] in
            acknowledgement()
            self?.hide()
        }
        bridge.onDismiss = { [weak self] in
            acknowledgement()
            self?.hide()
        }
        push(visible: true, phase: "error",
             primaryLabel: "OK", primaryEnabled: true,
             statusLine: error.localizedDescription,
             showsProgress: false, progress: 0,
             errorMessage: error.localizedDescription)
    }

    // MARK: - Download

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        if flowSilent { return }
        bridge.onDismiss = { cancellation() }
        pushPhase("downloading", primaryLabel: "Downloading…", primaryEnabled: false,
                  statusLine: "Downloading the update", showsProgress: true, progress: 0)
    }

    private var expectedBytes: UInt64 = 0
    private var receivedBytes: UInt64 = 0

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        expectedBytes = expectedContentLength
        receivedBytes = 0
    }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        receivedBytes += length
        if flowSilent { return }
        let p = expectedBytes > 0 ? min(1.0, Double(receivedBytes) / Double(expectedBytes)) : 0
        let mb = expectedBytes > 0 ? Double(expectedBytes) / 1_048_576.0 : 0
        let line = expectedBytes > 0 ? String(format: "Downloading %.1f MB", mb) : "Downloading the update"
        pushPhase("downloading", primaryLabel: "Downloading…", primaryEnabled: false,
                  statusLine: line, showsProgress: true, progress: p)
    }

    // MARK: - Extraction

    func showDownloadDidStartExtractingUpdate() {
        if flowSilent { return }
        pushPhase("extracting", primaryLabel: "Preparing…", primaryEnabled: false,
                  statusLine: "Unpacking the update", showsProgress: true, progress: 0)
    }

    func showExtractionReceivedProgress(_ progress: Double) {
        if flowSilent { return }
        pushPhase("extracting", primaryLabel: "Preparing…", primaryEnabled: false,
                  statusLine: "Unpacking the update", showsProgress: true, progress: progress)
    }

    // MARK: - Ready to install

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        // SILENT flow: defer the install to the next quit instead of relaunching
        // now. Per Sparkle, a `.dismiss` here keeps the downloaded update and
        // installs it automatically after the app terminates, so the user gets
        // the new version next time they quit, with no modal and no interruption.
        if flowSilent {
            // Install at the next QUIET moment instead of waiting for a quit:
            // Corder lives in the menu bar for weeks, so "on next quit" kept
            // people on old builds (and old bugs) indefinitely. Quiet = no
            // recording, nothing transcribing, Library hidden and the Mac
            // untouched for 15 minutes. A quit before then still installs
            // (`releasePendingInstallForQuit`).
            FileLogger.log("UpdateDriver: showReady SILENT → install at the next quiet moment (or on quit)")
            pendingQuietInstall = reply
            ticksSinceFreshCheck = 0
            quietInstallTimer?.invalidate()
            quietInstallTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { _ in
                Task { @MainActor [weak self] in self?.quietTick() }
            }
            return
        }
        FileLogger.log("UpdateDriver: showReady(toInstallAndRelaunch) → auto-install (single-click flow)")
        // Don't make the user press Install a SECOND time after the download.
        // They already committed by pressing Install once; once the bytes are
        // unpacked we auto-proceed straight to the installer + relaunch. We show
        // the "Installing" state (immediately superseded by showInstallingUpdate,
        // the single terminate point) and reply .install ourselves.
        // SAFETY: showReady is only reached after a USER-INITIATED download, a
        // resumed already-downloaded update comes through
        // showUpdateFound(readyToInstall) and still needs an explicit click, so
        // this never relaunches the app unprompted on launch.
        // A recording can START during the download window (user clicked
        // Install while idle, then began a meeting). Auto-installing now would
        // terminate + kill that recording, defer instead.
        if RecordingStateSnapshot.read() != .idle {
            FileLogger.log("UpdateDriver: showReady while RECORDING → deferring install, not terminating")
            pushPhase("readyToInstall", primaryLabel: "Install", primaryEnabled: true)
            LibraryWindow.shared.postToast(
                title: L.notif("notif_update_recording_title"),
                body: L.notif("notif_update_recording_body"),
                kind: "error")
            reply(.dismiss)
            armFreshCheckAfterDismiss()
            return
        }
        bridge.onDismiss = { reply(.dismiss) }
        pushPhase("installing", primaryLabel: "Install", primaryEnabled: false,
                  statusLine: "Installing. Corder will relaunch.",
                  showsProgress: true, progress: 1)
        reply(.install)
    }

    /// After a deferred `reply(.dismiss)` (recording in progress) that
    /// Sparkle session is over; calling its `reply` again from the still-
    /// wired buttons is undefined. The next Install click starts a fresh,
    /// user-initiated check instead, which arrives back here with a new
    /// reply (and re-checks the recording guard).
    private func armFreshCheckAfterDismiss() {
        bridge.onPrimary = {
            FileLogger.log("UpdateDriver: Install after a deferred update, starting a fresh check")
            UpdateController.shared.checkForUpdates(nil)
        }
        bridge.onDismiss = { }
    }

    // MARK: - Installing

    func showInstallingUpdate(withApplicationTerminated applicationTerminated: Bool, retryTerminatingApplication: @escaping () -> Void) {
        FileLogger.log("UpdateDriver: showInstallingUpdate applicationTerminated=\(applicationTerminated)")
        pushPhase("installing", primaryLabel: "Install", primaryEnabled: false,
                  statusLine: "Installing. Corder will relaunch.", showsProgress: false, progress: 0)
        // THE single place we terminate. With a custom SPUUserDriver,
        // quitting the host so Sparkle's installer can swap the bundle is
        // our responsibility. Sparkle then relaunches the new version.
        // Verified end-to-end: this one terminate quits + relaunches in
        // ~1 s. Do NOT add a second terminate in the onPrimary handlers
        // two terminations race the install/relaunch handshake and wedge
        // the update at "Installing…" forever. Nothing in this app vetoes
        // termination (applicationShouldTerminate returns .terminateNow).
        if !applicationTerminated {
            DispatchQueue.main.async { NSApplication.shared.terminate(nil) }
        }
    }

    // MARK: - Installed

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) {
        _ = relaunched
        acknowledgement()
        hide()
    }

    // MARK: - Dismiss / focus

    func dismissUpdateInstallation() { checkingCard?.cancel(); checkingCard = nil; hide() }
    func showUpdateInFocus() { /* WebView is already focused if Library is open */ }

    // MARK: - Helpers

    private func pushPhase(_ phase: String, primaryLabel: String, primaryEnabled: Bool,
                           statusLine: String? = nil, showsProgress: Bool = false,
                           progress: Double = 0) {
        push(visible: true, phase: phase, primaryLabel: primaryLabel,
             primaryEnabled: primaryEnabled,
             statusLine: statusLine, showsProgress: showsProgress, progress: progress)
    }

    private func push(visible: Bool, phase: String, primaryLabel: String,
                      primaryEnabled: Bool, statusLine: String?,
                      showsProgress: Bool, progress: Double,
                      versionOverride: String? = nil,
                      errorMessage: String? = nil) {
        let state = UpdateModalState(
            visible: visible,
            phase: phase,
            version: versionOverride ?? (lastVersion.isEmpty ? "Update available" : "Version \(lastVersion)"),
            releaseNotes: lastReleaseNotes,
            progress: progress,
            primaryLabel: primaryLabel,
            primaryEnabled: primaryEnabled,
            phaseStatusLine: statusLine,
            showsProgress: showsProgress,
            errorMessage: errorMessage
        )
        bridge.push(state)
    }

    private func hide() {
        let state = UpdateModalState(
            visible: false, phase: "available", version: "",
            releaseNotes: nil, progress: 0, primaryLabel: "",
            primaryEnabled: false, phaseStatusLine: nil,
            showsProgress: false, errorMessage: nil
        )
        bridge.push(state)
    }

    /// Quick HTML → plain text for the appcast description CDATA. The
    /// modal title already shows "Version X.Y.Z", so we strip the
    /// changelog's leading version heading and collapse the stray
    /// whitespace it leaves behind, the notes should read as plain
    /// text, not a sparse indented outline.
    private func htmlToPlain(_ html: String) -> String {
        var s = html
        // Drop every heading (the changelog prefixes each entry with the
        // version as <h3>); it only duplicates the title above.
        s = s.replacingOccurrences(of: "<h[1-6][^>]*>.*?</h[1-6]>",
                                   with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "&nbsp;", with: " ")
        s = s.replacingOccurrences(of: "&amp;", with: "&")
        s = s.replacingOccurrences(of: "&lt;", with: "<")
        s = s.replacingOccurrences(of: "&gt;", with: ">")
        s = s.replacingOccurrences(of: "&quot;", with: "\"")
        s = s.replacingOccurrences(of: "&#39;", with: "'")
        s = s.replacingOccurrences(of: "</p>", with: "\n")
        s = s.replacingOccurrences(of: "<br>", with: "\n")
        s = s.replacingOccurrences(of: "<br/>", with: "\n")
        s = s.replacingOccurrences(of: "<br />", with: "\n")
        // List items → plain lines (NO bullet prefix, the notes must
        // read as plain text, no "•"/"-"/"·" markers).
        s = s.replacingOccurrences(of: "<li[^>]*>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "</li>", with: "\n")
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        // Trim per-line indentation and collapse blank-line runs so a
        // single-bullet changelog renders as one tight line.
        let lines = s.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        var out: [String] = []
        for line in lines {
            if line.isEmpty && (out.last?.isEmpty ?? true) { continue }
            out.append(line)
        }
        return out.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

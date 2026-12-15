import AppKit
import Combine
import AVFoundation
import CoreGraphics
import UserNotifications
@preconcurrency import Supabase

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Kept alive for the process lifetime (see the model unload below).
    private var memoryPressureSource: DispatchSourceMemoryPressure?
    private var menuBar: MenuBarController?
    private let notificationDelegate = NotificationDelegate()

    func applicationDidFinishLaunching(_ note: Notification) {
        FileLogger.log("AppDelegate: applicationDidFinishLaunching")
        // Version, OS and hardware first thing in the log: a slow or failed
        // transcription report is unreadable without knowing which build ran
        // on what (the 2026-10-07 slow run could not even be tied to a version).
        do {
            let info = Bundle.main.infoDictionary
            let ver = info?["CFBundleShortVersionString"] as? String ?? "?"
            let build = info?["CFBundleVersion"] as? String ?? "?"
            var size = 0
            sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0)
            var chip = [CChar](repeating: 0, count: max(size, 1))
            sysctlbyname("machdep.cpu.brand_string", &chip, &size, nil, 0)
            let ram = ProcessInfo.processInfo.physicalMemory / 1_073_741_824
            let pi = ProcessInfo.processInfo
            FileLogger.log("AppDelegate: Corder \(ver) (\(build)), \(pi.operatingSystemVersionString), \(String(cString: chip)), \(ram) GB RAM, thermal \(pi.thermalState.rawValue), low power \(pi.isLowPowerModeEnabled)")
            // Did the previous run crash? Log macOS's crash report for it
            // (see CrashForensics), then arm the marker for this run.
            CrashForensics.launch(version: "\(ver) (\(build))")
            CrashForensics.installExceptionLogger()
        }
        // Single-instance guard. THIS instance is the newest (a fresh
        // launch, a Sparkle update, or a CorderRelaunch), so reap any older
        // Corder still running, otherwise two processes race the same
        // loopback port (which OAuth pins) and the per-account SQLite DB.
        Self.terminateOtherInstances()
        // One-time: force screen video OFF for the whole base (even users who
        // had it on). Runs before any capture reads `captureVideo`. Idempotent.
        AppSettings.forceVideoOffOnceIfNeeded()
        // One-time: force System notifications OFF for the whole base (default
        // flipped to opt-in in 0.15.18). Same idempotent migration shape.
        AppSettings.forceNotificationsOffOnceIfNeeded()
        AppSettings.migrateLegacyLocalVariantOnce()
        // Local only lost its Settings switch (2026-10-26): nobody stays stuck offline.
        if AppSettings.localOnly { AppSettings.setLocalOnly(false) }
        // Multi-account local layout: if there's still a legacy
        // flat `corder.db` at supportRoot AND we already know
        // which user owns this Mac (email persisted from previous
        // sign-in), migrate the legacy files into that user's
        // account folder BEFORE any GRDB connection opens. Done
        // here so AppContext.shared.repo's lazy init reads from
        // the right path on the very first access. Idempotent
        // re-runs notice the destination already has a corder.db
        // and bail out without touching anything.
        // Model storage moved from per-account to machine-wide (supportRoot/models)
        // so sign-in/sign-out never re-downloads the ~1.5 GB model. Move an
        // existing per-account model up + reclaim duplicate copies. Runs for
        // everyone (guest or signed-in), before any model load. See AppPaths.
        AppPaths.migrateModelToSharedIfNeeded()
        if let email = AppSettings.userEmail, !email.isEmpty {
            AppPaths.migrateLegacyIfNeeded(forEmail: email)
            // Drain any signed-out `_guest` recordings into this account so
            // sessions recorded before sign-in follow the user in (instead of
            // being stranded, invisible, in the guest bucket). Idempotent +
            // defensive; no-op when there's nothing to drain. Runs BEFORE the
            // account DB's shared connection opens (same as the legacy migrate).
            GuestMigration.drainIntoAccount(forEmail: email)
        }
        try? AppPaths.ensureExists()
        // Load the human-readable recording-folder name index (meetingId →
        // "<date> <title>") BEFORE anything resolves a recording path
        // (RecordingRecovery below already calls AppPaths.recordingDir). The
        // actual RENAME of not-yet-titled folders runs later, after title
        // backfill. Resolution always falls back to a real folder, so an
        // unloaded index is never fatal, this just makes already-renamed
        // folders resolvable immediately.
        AppPaths.loadDirNameIndex((try? AppContext.shared.repo.allDirNames()) ?? [:])
        // Salvage recordings interrupted by a crash BEFORE the cleanup
        // below deletes them: any with usable audio on disk are flipped
        // to 'transcribing' (and picked up by the auto-resume pass), so
        // a crash mid-meeting no longer loses the recording.
        RecordingRecovery.run(repo: AppContext.shared.repo)
        // Delete the dirs of any orphaned silent pre-rolls (app died while a
        // call was being pre-rolled, before accept/decline), then
        // resetStuckMeetings drops their rows. Pre-roll must leave nothing.
        if let prerollIds = try? AppContext.shared.repo.prerollMeetingIds() {
            for pid in prerollIds {
                try? FileManager.default.removeItem(at: AppPaths.recordingDir(for: pid))
            }
        }
        // Recover from prior crashes: drop orphan recording rows and flip
        // bare 'recording' state to failed. Transcribing rows are recovered
        // separately below, they get re-enqueued, not failed.
        try? AppContext.shared.repo.resetStuckMeetings()
        // Sweep any leftover demo rows from earlier builds that used
        // to ship a canned dashboard. Real users want an empty Library
        // on first launch, not someone else's "Daily standup" sample.
        DemoSeeder.removeAll(repo: AppContext.shared.repo)
        // Reclaim disk from dead `system_sck.wav` backups left by older builds
        // (48kHz stereo float32 SILENCE, the biggest file per BT meeting; we no
        // longer write it). One-time-per-launch, guarded to never remove a
        // meeting's only system track.
        Self.reclaimDeadSCKBackups()
        LocalWhisperTranscriber.reclaimLegacyModelIfUnused()
        // Shrink retained audio (mic/system/playback) to 16 kHz mono 16-bit PCM,
        // the format ASR + playback actually use, reclaiming the capture-time
        // 44.1/48 kHz stereo Float32 waste. Heavy (transcodes files), so it runs
        // in the BACKGROUND off the launch path; atomic + idempotent per file so
        // a concurrent open never sees a half-written file. The skip set (this
        // launch's to-be-transcribed meetings) is read from the @MainActor repo
        // HERE and handed to the detached task, which touches no actor state.
        var compactSkip = Set<String>()
        if let s = try? AppContext.shared.repo.stuckTranscribingMeetingIds() { compactSkip.formUnion(s) }
        if let f = try? AppContext.shared.repo.failedRetriableMeetingIds(maxAttempts: 3) { compactSkip.formUnion(f) }
        // The pass matches FOLDER names, and folders are "<date> <title>"
        // once renamed, so add each meeting's resolved folder name too.
        compactSkip.formUnion(compactSkip.map { AppPaths.recordingDir(for: $0).lastPathComponent })
        Task.detached(priority: .utility) { Self.compactRetainedAudio(skip: compactSkip) }
        // If a transcription was in flight when the previous process died
        // (forced quit, rebuild during dev, machine sleep), pick it up
        // again automatically. The audio files (mic.wav / system.wav) are
        // preserved through transcription, so resume is cheap. User sees
        // the spinner banner come back, not a red "failed" card.
        // Recover stuck + failed-retriable meetings SEQUENTIALLY (await each
        // before starting the next). `enqueue` runs each meeting as its own
        // concurrent Task, so firing several at launch used to run two model
        // loads at once, for a whisperLocal user with >=2 recovered rows that
        // races Core ML / Metal (the documented concurrent-GPU-load SIGABRT).
        // Recovery is rare and runs in the background, so one-at-a-time costs
        // nothing the user feels and is safe for every provider.
        Task { @MainActor in
            if let stuck = try? AppContext.shared.repo.stuckTranscribingMeetingIds() {
                for id in stuck {
                    // A transcription that took the app down with it on each
                    // of its last runs would do it again at every launch
                    // (report #76: three launches in six minutes, each one
                    // resuming the same meeting). After an unclean exit with
                    // the attempts already spent, leave it failed; Re-transcribe
                    // still works and resets the count on success.
                    let attempts = (try? AppContext.shared.repo.transcribeAttempts(meetingId: id)) ?? 0
                    if CrashForensics.previousRunEndedUncleanly, attempts >= 3 {
                        FileLogger.log("AppDelegate: not auto-resuming \(id), \(attempts) runs ended with the app closing unexpectedly")
                        TranscriptionErrors.record(meetingId: id,
                                                   message: "Corder closed unexpectedly during this transcription several times. Click Re-transcribe to try again.")
                        try? AppContext.shared.repo.setStatus(meetingId: id, status: .failed)
                        try? AppContext.shared.repo.excludeFromAutoRetry(meetingId: id)
                        continue
                    }
                    FileLogger.log("AppDelegate: auto-resuming transcription for \(id) (was stuck on prior launch)")
                    TranscriptionErrors.clear(meetingId: id)
                    await TranscriptionPipeline.shared.enqueue(meetingId: id).value
                }
            }
            // Also auto-retry meetings that hard-FAILED on a prior run, as long
            // as they're still under the retry budget (3 attempts). With the
            // per-chunk resume cache this is cheap, a transient failure
            // (network drop, killed app) recovers on its own instead of
            // leaving a red "failed" card the user must re-transcribe by hand.
            // A genuinely-broken row stops after 3 tries (no re-bill loop).
            if let retriable = try? AppContext.shared.repo.failedRetriableMeetingIds(maxAttempts: 3) {
                for id in retriable {
                    FileLogger.log("AppDelegate: auto-retrying failed transcription for \(id) (under retry budget)")
                    TranscriptionErrors.clear(meetingId: id)
                    await TranscriptionPipeline.shared.enqueue(meetingId: id).value
                }
            }
        }
        // One-time cleanup of "ghost" speakers (rows with zero segments)
        // legacy dual-track transcriptions used to insert "Speaker 1"
        // unconditionally even when the mic was silent, which skewed the
        // clarify banner's auto-default. Idempotent; safe to run on every
        // launch.
        if let purged = try? AppContext.shared.repo.purgeOrphanSpeakers(), purged > 0 {
            FileLogger.log("AppDelegate: purged \(purged) orphan speaker rows")
        }
        // Scrub Whisper hallucinations ("Субтитры сделал DimaTorzok", etc.) from
        // any pre-existing transcripts so the user sees a clean library on launch.
        TranscriptionPipeline.purgeKnownHallucinations(repo: AppContext.shared.repo)
        // Name recordings made before the auto-title feature (or whose
        // title pass failed), generates titles in the background so the
        // sidebar stops showing bare dates for old transcripts.
        TranscriptionPipeline.backfillTitles(repo: AppContext.shared.repo)
        // One-time: rename recording folders from the opaque `<id>` to the
        // browsable "<date> <title>" form for meetings that ALREADY have a
        // title. (Freshly backfilled titles above rename themselves via the
        // hook next to setTitle, so this only covers the pre-titled set.)
        RecordingDirNaming.migrateExistingFolders(repo: AppContext.shared.repo)
        // Hard-delete archived meetings older than 7 days (DB row + local
        // recording dir + Dropbox files). Runs once per launch; missing
        // a launch just means the entries linger one extra day, which is
        // fine, the cap is "≥7 days, eventually wiped".
        // The original mic.wav / system.wav are never deleted automatically
        // any more (product decision 2026-10-21): a re-transcribe from the
        // mixed playback copy separates speakers worse. When recordings pile
        // up, the Library suggests archiving old ones instead (StorageAdvice).
        //
        // Runs off the main thread, at launch and every 6 hours: the
        // menu-bar app stays up for weeks, and a launch-only pass kept
        // archived meetings well past the promised 7 days (the UI showed a
        // `purge_at` that had already passed).
        let repo = AppContext.shared.repo
        let housekeeping: @Sendable () -> Void = {
            Self.purgeExpiredArchive(repo: repo)
            MediaExporter.sweepStaleExports()
            ChunkTranscriptCache.sweepExpired()
        }
        Task.detached(priority: .utility) { housekeeping() }
        Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { _ in
            Task.detached(priority: .utility) { housekeeping() }
        }
        startServer()
        _ = RecordingController.shared    // bootstrap delegate wiring
        // Kick off WhisperKit model download in the background so the first
        // recording transcribes immediately instead of waiting on a 800 MB pull.
        TranscriptionPipeline.shared.prewarm()

        // Diagnostic telemetry is on by default, opt-out in Settings.
        // Sends daily counts without meeting content, using a pseudonymous
        // email hash or installation ID. See TelemetryService for the payload.
        TelemetryService.tickIfDue()
        Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
            Task { @MainActor in
                TelemetryService.tickIfDue()
                // Not on <=8 GB Macs: they load through the GPU, whose
                // ~50 s compile is not cached, so every reload would cost
                // the next meeting that much. There the memory-pressure
                // path below still frees it when macOS needs the RAM.
                if ProcessInfo.processInfo.physicalMemory / 1_073_741_824 > 8 {
                    LocalWhisperTranscriber.unloadIfIdle(idleSeconds: 3600, reason: "idle")
                }
            }
        }
        // Give the model's memory back the moment macOS asks for it.
        let pressure = DispatchSource.makeMemoryPressureSource(eventMask: [.warning, .critical], queue: .main)
        pressure.setEventHandler { [weak pressure] in
            // Logged so a report shows how close an 8 GB Mac came to a
            // memory kill (an abrupt exit with no crash report, see
            // CrashForensics) during a model load or an on-device decode.
            let level = pressure.map { $0.data.contains(.critical) ? "critical" : "warning" } ?? "?"
            FileLogger.log("AppDelegate: memory pressure \(level), Corder footprint \(CrashForensics.footprintMB()) MB")
            Task { @MainActor in LocalWhisperTranscriber.unloadIfIdle(idleSeconds: 120, reason: "memory pressure") }
        }
        pressure.resume()
        memoryPressureSource = pressure
        // Self-heal launch-at-login: if the user turned it on but the live
        // SMAppService registration is gone (e.g. a Sparkle update replaced the
        // bundle and dropped it), re-register so it survives updates without the
        // user having to re-toggle. No-op when off / already enabled / disabled
        // by the user in System Settings.
        AppSettings.syncLaunchAtLoginIfNeeded()
        installMainMenu()
        // Boot Sparkle's background updater. Reads SUFeedURL / SUPublicEDKey
        // from Info.plist; checks once on launch and then on Sparkle's
        // default 24h schedule. If feed/key are missing the controller
        // logs a Sparkle error and stays inert, it never crashes the app.
        _ = UpdateController.shared
        menuBar = MenuBarController { [weak self] in
            self?.openLibrary()
        }
        // Wire UserNotifications: ask once for permission, route taps via
        // the lightweight delegate that opens the Library window.
        notificationDelegate.onAction = { [weak self] action in
            switch action {
            case .openLibrary: self?.openLibrary()
            case .openURL(let url): NSWorkspace.shared.open(url)
            }
        }
        UNUserNotificationCenter.current().delegate = notificationDelegate
        NotificationsService.requestAuthorizationIfNeeded()
        NewsPoller.start()
        // Auto-stop the recording when macOS is about to sleep / switch
        // sessions, SCStream silently dies through those transitions,
        // and a quiet abort with no notification is the worst UX of all.
        SleepWatchdog.shared.start()
        // Watch reachability so the user gets a banner when the network
        // drops during a recording, and so we can auto-retry meetings that
        // failed during an offline window once connectivity is back.
        NetworkMonitor.shared.start()
        // Watch for videoconference apps + a sustained mic-busy state on
        // the system; when both are true and we haven't already offered,
        // pop the invite capsule asking whether to record.
        MeetingDetector.shared.start()

        // No global record hotkey: the shortcut feature was removed entirely.
        // Recording starts/stops from the menu-bar popover and the in-app
        // button only. (Carbon `RegisterEventHotKey` + the Settings capture
        // row are gone, there is intentionally no keyboard shortcut.)

        // Surface SOMETHING visible on launch. The "signed in?"
        // decision used to read the local `onboardingCompleted`
        // UserDefaults flag; now it asks Supabase for an active
        // session, that's the real source of truth once auth
        // moved server-side. The flag is still flipped by the
        // wizard for backward-compat with surfaces that haven't
        // been ported yet, but it's not the decision input here.
        //
        // Session restore is async (SDK reads disk + may refresh
        // the access token); we do the check inside a Task so the
        // launch path doesn't block.
        // No upfront gate. Permissions are requested ON-DEMAND when the user
        // actually records, and sign-in is OPTIONAL (the in-app SignInModal,
        // opened from Profile to Sign in). The app opens straight into the
        // Library and is fully usable signed-out with nothing granted. We
        // refresh the permission sticky-flags from the live TCC state (so the
        // record-time flow knows what to (re)request) but never open a
        // blocking wizard: the Welcome wizard was removed entirely.
        // `onboardingCompleted` is kept set true unconditionally so every
        // legacy "is the app set up?" guard (popover Start / MeetingDetector)
        // still passes.
        if AVCaptureDevice.authorizationStatus(for: .audio) != .authorized {
            AppSettings.setMicGrantedSticky(false)
        }
        if !CGPreflightScreenCaptureAccess() {
            AppSettings.setScreenGrantedSticky(false)
        }
        AppSettings.setOnboardingCompleted(true)
        LibraryWindow.shared.show(serverURL: AppContext.shared.server.baseURL)

        // Resolve any existing Supabase session in the BACKGROUND purely to
        // mirror the signed-in identity + backfill cloud meetings. Never
        // blocks the Library and never gates: signed-out is a fine state.
        Task { @MainActor in
            guard NetworkPolicy.allows(.account) else { return }
            let session: Session?
            do {
                session = try await SupabaseClientHolder.shared.auth.session
            } catch {
                // A dead refresh token (revoked elsewhere, rotated away by a
                // cloned session) is a sign-out and is announced as one; a
                // network blip keeps the cached email, role and tier exactly
                // as they were (the old code cleared admin/tier on ANY
                // failure, so a paid admin launching offline, or with a dead
                // token, looked signed in but lost admin and could not share).
                if AuthSessionLoss.isDefinitive(error) {
                    if AppSettings.userEmail != nil || SupabaseClientHolder.shared.auth.currentUser != nil {
                        AuthController.shared.sessionLost(error)
                    } else {
                        AppSettings.setIsAdmin(false)
                        AppSettings.setUserTier(.free)
                    }
                } else {
                    FileLogger.log("AppDelegate: session restore failed transiently (\(error)), keeping the cached identity, role and tier")
                }
                return
            }
            guard session != nil,
                  let user = SupabaseClientHolder.shared.auth.currentUser else {
                // Signed-out (guest): clear any stale admin/tier left over from
                // a previous signed-in session, so the profile avatar + theme
                // reflect "guest" (not the last user's role). Without this a
                // sticky is_admin=true showed the blue admin avatar to a
                // signed-out / non-admin user.
                AppSettings.setIsAdmin(false)
                AppSettings.setUserTier(.free)
                return
            }
            if let email = user.email, !email.isEmpty { AppSettings.setUserEmail(email) }
            let meta = user.userMetadata
            let name = (meta["full_name"]?.stringValue ?? meta["name"]?.stringValue) as String?
            if let name, !name.isEmpty { AppSettings.setUserName(name) }
            SupabaseTierSync.applyFromCurrentSession()
            AppSettings.setHasSignedInBefore(true)
            await SupabaseSync.flushPendingDeletions()
            Task.detached {
                await SupabaseSync.backfillIfNeeded(repo: AppContext.shared.repo)
            }
        }
    }

    /// Returning to Corder (e.g. after completing a Paddle checkout in the
    /// browser) refreshes the Supabase session so a freshly-granted
    /// `app_metadata.tier` is picked up WITHOUT a relaunch, the user gets
    /// Pro the moment they switch back to the app. Throttled inside
    /// `refreshTier`, so frequent focus toggles are cheap.
    func applicationDidBecomeActive(_ notification: Notification) {
        Task { @MainActor in await SupabaseSync.flushPendingDeletions() }
        Task { @MainActor in SupabaseTierSync.refreshTier() }
        // Renew the calendar feed if its 1h access token has gone stale.
        Task { @MainActor in await GoogleCalendar.refreshIfStale() }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        UpdateController.shared.releasePendingInstallForQuit()
        let ctx = AppContext.shared
        guard ctx.recordingState != .idle || ctx.recordingStarting else {
            FileLogger.log("AppDelegate: applicationShouldTerminate → .terminateNow")
            return .terminateNow
        }
        // Quitting mid-recording (Cmd+Q, log out, shut down, the relaunch
        // after sign-in/out) used to exit with the WAV headers unwritten,
        // the encoder buffer lost and the video trailer missing. Stop
        // through the normal path first so the files are finalised and the
        // meeting is queued for transcription (picked up on next launch).
        FileLogger.log("AppDelegate: applicationShouldTerminate while \(ctx.recordingState), finishing the capture first")
        Task { @MainActor in
            let deadline = Date().addingTimeInterval(30)
            while Date() < deadline {
                if ctx.recordingStarting {
                    try? await Task.sleep(nanoseconds: 200_000_000)
                    continue
                }
                switch ctx.recordingState {
                case .recording: await RecordingController.shared.stopRecording()
                case .preroll: await RecordingController.shared.discardPreroll()
                case .stopping: try? await Task.sleep(nanoseconds: 200_000_000)
                case .idle: break
                }
                if ctx.recordingState == .idle && !ctx.recordingStarting { break }
            }
            FileLogger.log("AppDelegate: capture finished (state \(ctx.recordingState)), terminating")
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        FileLogger.log("AppDelegate: applicationWillTerminate")
        CrashForensics.cleanQuit()
    }

    /// Builds an Edit menu so standard shortcuts (⌘C, ⌘X, ⌘V, ⌘A, ⌘Z) have
    /// real first-responder targets. Without this, an LSUIElement app with a
    /// regular window has no menu, and AppKit beeps when the user presses ⌘C
    /// because there's nowhere to dispatch the `copy:` action.
    private var menuLanguageSink: AnyCancellable?

    private func installMainMenu() {
        buildMainMenu(lang: AppContext.shared.language)
        // The menu follows the app language from Settings, not the
        // system one, so it matches the rest of the window.
        menuLanguageSink = AppContext.shared.$language
            .dropFirst()
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] lang in self?.buildMainMenu(lang: lang) }
    }

    private func buildMainMenu(lang: String) {
        func t(_ k: String) -> String { L.t(k, lang: lang) }
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        let updates = NSMenuItem(title: t("menu_check_updates"),
                                 action: #selector(UpdateController.checkForUpdates(_:)),
                                 keyEquivalent: "")
        updates.target = UpdateController.shared
        appMenu.addItem(updates)
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: t("menu_hide"),
                                   action: #selector(NSApplication.hide(_:)),
                                   keyEquivalent: "h"))
        // ⌘Q is the normal Quit shortcut. We route it through our
        // own selector instead of the stock `NSApplication.terminate`
        // so that pressing ⌘Q while the menu-bar popover is open
        // simply closes the popover (covers the "accidentally quit
        // while inviting" case). Anywhere else ⌘Q quits normally.
        let quitItem = NSMenuItem(title: t("menu_quit"),
                                  action: #selector(AppDelegate.quitOrClosePopover(_:)),
                                  keyEquivalent: "q")
        quitItem.target = self
        appMenu.addItem(quitItem)
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let fileMenuItem = NSMenuItem()
        let fileMenu = NSMenu(title: t("menu_file"))
        let closeWin = NSMenuItem(title: t("menu_close_window"),
                                  action: #selector(NSWindow.performClose(_:)),
                                  keyEquivalent: "w")
        fileMenu.addItem(closeWin)
        fileMenuItem.submenu = fileMenu
        mainMenu.addItem(fileMenuItem)

        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: t("menu_edit"))
        let undo  = NSMenuItem(title: t("menu_undo"), action: Selector(("undo:")),  keyEquivalent: "z")
        let redo  = NSMenuItem(title: t("menu_redo"), action: Selector(("redo:")), keyEquivalent: "Z")
        let cut   = NSMenuItem(title: t("menu_cut"),  action: #selector(NSText.cut(_:)),   keyEquivalent: "x")
        let copy  = NSMenuItem(title: t("menu_copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        let paste = NSMenuItem(title: t("menu_paste"),  action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        let all   = NSMenuItem(title: t("menu_select_all"), action: #selector(NSResponder.selectAll(_:)), keyEquivalent: "a")
        [undo, redo, NSMenuItem.separator(), cut, copy, paste, NSMenuItem.separator(), all].forEach { editMenu.addItem($0) }
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApp.mainMenu = mainMenu
    }

    private func startServer() {
        do {
            try AppContext.shared.server.start { httpServer, port in
                Routes.register(server: httpServer, repo: AppContext.shared.repo, port: port)
            }
            FileLogger.log("AppDelegate: server on \(AppContext.shared.server.baseURL)")
        } catch {
            FileLogger.log("AppDelegate: server failed to start: \(error)")
        }
    }

    /// ⌘Q handler. If the menu-bar popover is open, close it
    /// instead of terminating, Kostya was losing live recordings
    /// to accidental ⌘Q hits while the invite or recording-state
    /// popover was on screen. Outside of an open popover, ⌘Q
    /// behaves as the normal "Quit Corder".
    @objc func quitOrClosePopover(_ sender: Any?) {
        if let mbc = MenuBarController.shared, mbc.isPopoverShown {
            mbc.forceClosePopover()
            return
        }
        NSApp.terminate(sender)
    }

    fileprivate func openLibrary() {
        // No gate: the Library always opens (the Welcome wizard was removed;
        // permissions are requested on-demand at record time).
        LibraryWindow.shared.show(serverURL: AppContext.shared.server.baseURL)
    }

    /// Hard-delete every meeting whose `archived_at` is more than 7 days
    /// in the past. Wipes the local recording dir and best-effort kicks
    /// off Dropbox deletions for archived video/audio paths.
    nonisolated private static func purgeExpiredArchive(repo: MeetingRepository) {
        let retentionMs: Int64 = 7 * 24 * 60 * 60 * 1000
        let cutoff = Int64(Date().timeIntervalSince1970 * 1000) - retentionMs
        guard let ids = try? repo.archivedOlderThan(cutoff), !ids.isEmpty else { return }
        FileLogger.log("purgeExpiredArchive: hard-deleting \(ids.count) archived meeting(s) older than 7d")
        for id in ids {
            if let m = try? repo.meeting(id: id) {
                if let vp = m.dropboxVideoPath {
                    Task.detached { await DropboxService.shared.deleteFile(remotePath: vp) }
                }
                if let ap = m.dropboxAudioPath {
                    Task.detached { await DropboxService.shared.deleteFile(remotePath: ap) }
                }
            }
            let dir = AppPaths.recordingDir(for: id)
            try? FileManager.default.removeItem(at: dir)
            MediaExporter.removeExports(for: id)
            try? repo.deleteMeeting(id: id)
        }
    }

    /// Reap any OLDER Corder process still running (this instance is the
    /// newest). Graceful terminate first, force-kill stragglers after a
    /// beat. Prevents two processes fighting over the loopback port + DB.
    /// Delete the dead `system_sck.wav` backups left on disk by older builds.
    /// SCK is the SCStream-`.audio` far-end backup that measured all-zero
    /// silence in 100% of recordings (see AGENTS); at 48 kHz stereo float32 it
    /// was ~384 KB/s of zeros (596 MB on one real BT meeting, the single
    /// biggest file). New recordings no longer write it; this reclaims the ones
    /// already on disk. Guarded: only removes `system_sck.wav` when the primary
    /// `system.wav` (process tap) is present, so a meeting's only system track
    /// is never deleted. Best-effort, silent on any per-file failure.
    static func reclaimDeadSCKBackups() {
        let fm = FileManager.default
        // Sweep EVERY account on this Mac (accounts/<id>/recordings/<meeting>/),
        // not just the active one, a signed-in user's dead backups live under
        // their account folder, which may not be the account that's active right
        // now. `_guest` is just another entry here.
        guard let accounts = try? fm.contentsOfDirectory(
            at: AppPaths.accountsRoot, includingPropertiesForKeys: nil) else { return }
        var freedBytes: Int64 = 0
        var count = 0
        for account in accounts {
            let recordings = account.appendingPathComponent("recordings", isDirectory: true)
            guard let meetingDirs = try? fm.contentsOfDirectory(
                at: recordings, includingPropertiesForKeys: nil) else { continue }
            for dir in meetingDirs {
                let sck = dir.appendingPathComponent("system_sck.wav")
                let tap = dir.appendingPathComponent("system.wav")
                guard fm.fileExists(atPath: sck.path), fm.fileExists(atPath: tap.path) else { continue }
                let size = ((try? fm.attributesOfItem(atPath: sck.path))?[.size] as? NSNumber)?.int64Value ?? 0
                if (try? fm.removeItem(at: sck)) != nil {
                    freedBytes += size
                    count += 1
                }
            }
        }
        if count > 0 {
            FileLogger.log("reclaimDeadSCKBackups: removed \(count) dead system_sck.wav file(s), freed \(freedBytes / 1_000_000) MB")
        }
    }

    /// Background sweep: compact every meeting's retained `mic.wav` /
    /// `system.wav` / `audio.wav` to 16 kHz mono 16-bit PCM (see
    /// `AudioMixer.compactToTranscriptionFormat`). Covers ALL accounts on this
    /// Mac. SKIPS meetings that this launch will (re)transcribe, compacting a
    /// source under an active transcription read would race; those get compacted
    /// on a later launch once they're `.ready`. Every file op is atomic +
    /// best-effort, so the pass can never corrupt a recording.
    nonisolated static func compactRetainedAudio(skip: Set<String>) {
        // `skip` = the current account's meetings this launch will re-transcribe
        // (computed on the MainActor by the caller). Dormant accounts have no
        // live transcription, so everything else is safe to compact.
        let fm = FileManager.default
        guard let accounts = try? fm.contentsOfDirectory(
            at: AppPaths.accountsRoot, includingPropertiesForKeys: nil) else { return }
        var freedBytes: Int64 = 0
        var files = 0
        for account in accounts {
            let recordings = account.appendingPathComponent("recordings", isDirectory: true)
            guard let dirs = try? fm.contentsOfDirectory(
                at: recordings, includingPropertiesForKeys: nil) else { continue }
            for dir in dirs where !skip.contains(dir.lastPathComponent) {
                for name in ["mic.wav", "system.wav", "audio.wav"] {
                    let f = dir.appendingPathComponent(name)
                    let before = ((try? fm.attributesOfItem(atPath: f.path))?[.size] as? NSNumber)?.int64Value ?? 0
                    if AudioMixer.compactToTranscriptionFormat(at: f) {
                        let after = ((try? fm.attributesOfItem(atPath: f.path))?[.size] as? NSNumber)?.int64Value ?? 0
                        freedBytes += max(0, before - after)
                        files += 1
                    }
                }
            }
        }
        if files > 0 {
            FileLogger.log("compactRetainedAudio: compacted \(files) file(s), reclaimed \(freedBytes / 1_000_000) MB")
        }
    }

    static func terminateOtherInstances() {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        let me = ProcessInfo.processInfo.processIdentifier
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            .filter { $0.processIdentifier != me && !$0.isTerminated }
        guard !others.isEmpty else { return }
        for app in others {
            FileLogger.log("AppDelegate: reaping older Corder instance pid=\(app.processIdentifier)")
            app.terminate()
        }
        // Wait for them to be GONE before this instance touches the DB or
        // any recording file. A polite terminate makes a recording instance
        // finish its capture first (applicationShouldTerminate), which can
        // take seconds; force-killing it after 1 s (the old behaviour) lost
        // the end of that recording, and launch recovery then "repaired"
        // files the old process was still writing. Force only a process that
        // is still around after the grace period.
        let deadline = Date().addingTimeInterval(35)
        while Date() < deadline, others.contains(where: { !$0.isTerminated }) {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        for app in others where !app.isTerminated {
            FileLogger.log("AppDelegate: older instance pid=\(app.processIdentifier) did not quit in 35 s, forcing")
            app.forceTerminate()
        }
        let forceDeadline = Date().addingTimeInterval(3)
        while Date() < forceDeadline, others.contains(where: { !$0.isTerminated }) {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
    }

    // MARK: - Custom URL scheme (Supabase OAuth callback)

    /// `corder://auth/callback#…` lands here after Supabase finishes
    /// the Google OAuth exchange. The hash fragment carries the
    /// access + refresh tokens; Supabase's SDK parses them via
    /// `auth.session(from:)` and persists the session, after which
    /// `auth.currentUser` is non-nil and the Welcome wizard sees the
    /// signed-in state.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard url.scheme?.lowercased() == "corder" else { continue }
            // Never log the fragment/query: the OAuth callback carries the
            // access and refresh tokens there.
            FileLogger.log("AppDelegate: incoming URL \(url.scheme ?? "")://\(url.host ?? "")\(url.path)")
            Task { @MainActor in
                do {
                    try await SupabaseClientHolder.shared.auth.session(from: url)
                    FileLogger.log("AppDelegate: Supabase session established from callback URL")
                    // Notify any UI observing the sign-in state. The
                    // wizard subscribes to this notification to flip
                    // its bottom-CTA from "Continue with Google" to a
                    // finished state and to call its own onSuccess.
                    NotificationCenter.default.post(name: .corderSupabaseSignedIn, object: nil)
                } catch {
                    FileLogger.log("AppDelegate: Supabase session(from:) failed, \(error)")
                }
            }
        }
    }
}

extension Notification.Name {
    /// Fired after `SupabaseClient.auth.session(from:)` successfully
    /// consumes an OAuth callback URL and the user is signed in. The
    /// Welcome wizard listens for this to finish its sign-in step
    /// without polling `auth.currentUser`.
    static let corderSupabaseSignedIn = Notification.Name("CorderSupabaseSignedIn")
}

/// Quit + relaunch the app. Used after sign-in / sign-out so the
/// next process boots with the right per-account on-disk paths
/// (the GRDB connection in AppContext.shared.dbq is `lazy` and
/// binds to whatever `AppPaths.databaseURL` returned on first
/// access, there's no way to swap it in place without tearing
/// the SwiftUI/Swifter graph apart).
@MainActor
enum CorderRelaunch {
    static func now() {
        let path = Bundle.main.bundlePath
        // Terminate FIRST, relaunch AFTER. The old `open -n` forced a new
        // instance immediately while this one was still terminating, so two
        // Corder processes briefly raced for the same loopback port (which
        // the OAuth flow pins) and the same per-account SQLite DB. A shelled
        // `sleep 1; open` lets this process fully exit, releasing the port
        // and DB handle, before the replacement launches. No `-n`: we want
        // exactly one instance, and the old one is already on its way out.
        // Wait for THIS process to be gone, not a fixed second: a quit
        // during a recording first finishes the capture (see
        // applicationShouldTerminate), and `open` on a still-running app
        // only activates it, so the relaunch would silently not happen.
        let pid = ProcessInfo.processInfo.processIdentifier
        let p = Process()
        p.launchPath = "/bin/sh"
        p.arguments = ["-c", "i=0; while kill -0 \(pid) 2>/dev/null && [ $i -lt 300 ]; do sleep 0.2; i=$((i+1)); done; sleep 0.5; open \"\(path)\""]
        do { try p.run() }
        catch { FileLogger.log("CorderRelaunch: spawn failed, \(error)") }
        NSApp.terminate(nil)
    }
}

/// Standalone delegate so the AppDelegate can stay `@MainActor`-pure. The
/// new UserNotifications API delivers callbacks on a non-main queue;
/// hopping back via `Task { @MainActor }` lets us touch UI from here.
private final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    var onAction: (@MainActor (NotificationsService.Action) -> Void)?

    /// Always show the banner, even if Corder is in the foreground
    /// the user may be in another window watching the recording finish.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let raw = (response.notification.request.content.userInfo["action"] as? String) ?? ""
        let action = NotificationsService.Action(rawValue: raw) ?? .openLibrary
        FileLogger.log("AppDelegate: notification activated (action=\(action.rawValue))")
        Task { @MainActor [weak self] in
            self?.onAction?(action)
            completionHandler()
        }
    }
}

# Changelog

All notable changes to Corder. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Versioning: [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

This file is read by Sparkle to generate per-version release notes in
the appcast. Entries here become the "What's New" panel users see in
the in-app updater. Keep them human, terse, and oriented to user-visible
behaviour, not internal refactors.

## [Unreleased]

### Added

### Changed

### Fixed

## [0.15.145] - 2026-12-15

### Fixed

- On macOS 27, Corder could quit in the middle of an on-device transcription, most often on Macs with 8 GB of memory. A Core ML fault in macOS 27 took the app down; Corder now runs the speech model in a way that avoids it.
- A transcription that made Corder quit on several launches in a row no longer starts again on its own at every launch. It shows as failed, and Re-transcribe tries again.
- A bug report sent after an unexpected quit now also shows the error that caused it, and tells a memory shortage apart from a crash.

## [0.15.144] - 2026-12-14

### Fixed

- On-device transcription no longer sends one of the two tracks to the cloud while the model is still loading. That track waited for a cloud answer it did not need, and on the Free plan past the monthly cloud limit it hit the limit for nothing.
- If Corder quits unexpectedly, the next launch notes what macOS reported about it, so a bug report sent afterwards shows the cause.
- Two quick clicks on Send a report no longer send the same report twice.

## [0.15.143] - 2026-12-08

### Fixed

- Quit in the menu bar menu lights up under the pointer, like the buttons above it.
- The pointer turns into a hand over the buttons in the menu bar menu.

## [0.15.142] - 2026-12-08

### Fixed

- Icon animations in round buttons are no longer cut at the edge (the Archive lid lifted out of view).
- The shuffle hint on the avatar is readable in the dark theme: dark wash, white icon.

## [0.15.141] - 2026-12-07

### Fixed

- Notifications at the bottom of the window are light in the dark theme, so you can see them.

## [0.15.140] - 2026-12-07

### Changed

- Open library in the menu bar menu flips through its stack of cards on hover.
- Start recording: the red dot beats once and a soft red circle spreads across the button.

## [0.15.139] - 2026-12-07

### Fixed

- The Corder menu at the top of the screen is in English like the rest of the app. Check for Updates, Hide and Quit were in Russian for everyone.

## [0.15.138] - 2026-12-07

### Changed

- Icons in the menu bar menu move on hover too: Open library, Start recording and Stop, same as in the main window.

## [0.15.137] - 2026-12-06

### Fixed

- Updating after a few missed releases takes one update, straight to the latest. Before, Corder first installed the version it had downloaded earlier and asked to update again right after.

## [0.15.136] - 2026-12-06

### Changed

- Icons come alive when you point at them: the cross grows and settles, the tick writes itself again, the scissors snip, back slides out and returns. Each move is short and ends where it started; with Reduce Motion on, nothing moves.
- Icon buttons no longer shrink when pressed; only their background darkens.

### Added

- The profile menu has "Source code on GitHub", which opens Corder's public repository.

## [0.15.135] - 2026-12-05

### Fixed

- Imported recordings with two or more people keep each line with the right speaker. A short reply or the end of a sentence no longer lands on the person who spoke next.

## [0.15.134] - 2026-12-05

### Fixed

- The transcript scrollbar can be dragged again. Grabbing it no longer resizes the side panel instead.

## [0.15.133] - 2026-12-05

### Changed

- Cleaner transcript polish: fewer misspelled words and fewer English terms rewritten into Russian.

### Fixed

- The very first transcript on a new Mac could fail while the on-device model was still being set up. It now waits for the setup to finish.

## [0.15.132] - 2026-12-03

### Changed

- Pro: Corder now tells you when 80% of this month's cloud hours are used and when they run out, with the date they renew and an option to move to Max.

## [0.15.131] - 2026-12-03

### Fixed

- Security: other programs on your Mac can no longer use Corder's local connection to read your library, start a recording or delete files. Only the Corder window can.

## [0.15.130] - 2026-12-03

### Changed

- Pro and Max plans are back, along with the upgrade options in the app. Everything works as it did in 0.15.128.

## [0.15.128] - 2026-12-01

### Changed

- Video in shared links is about four times smaller, so it uploads and opens faster. For now it is available to a limited set of accounts.

## [0.15.127] - 2026-11-30

### Added

- Shared links now carry the screen video. The link is ready right away, the video uploads in the background and the Share window shows its progress.
- On the shared page the video plays at the top: click to play or pause, the timeline at the bottom seeks it, and the corner button opens it fullscreen. Scroll down while it plays and it follows you in a small window.

## [0.15.126] - 2026-11-05

### Fixed

- Trimming no longer deletes anything: the full recording is kept and Restore full recording brings it back.
- Pick the part to keep with two clicks on the timeline, start then end (dragging still works).

## [0.15.125] - 2026-11-05

### Fixed

- After a trim the player shows the new, shorter recording right away, with a confirmation.
- The player timeline no longer shifts under the cursor once playback passes one hour.

## [0.15.124] - 2026-11-05

### Fixed

- The window no longer freezes while a long recording is prepared for transcription.
- A transcription you cancelled is not restarted on its own at the next launch.

## [0.15.123] - 2026-11-05

### Added

- Trim a recording that has not been transcribed yet: press the scissors, drag the part to keep on the timeline, and only that part is kept and transcribed.

### Fixed

- A cancelled or failed transcription no longer sends a "Transcript ready" notification.
- The fullscreen video timeline shows before the transcript is ready.

## [0.15.122] - 2026-11-04

### Fixed

- Only the open session is highlighted in the sidebar when a new recording opens.

## [0.15.121] - 2026-11-04

### Fixed

- Sound captions like "ДИНАМИЧНАЯ МУЗЫКА" no longer appear on a quiet microphone.

## [0.15.120] - 2026-11-04

### Fixed

- A muted microphone no longer turns into stray English words like "going".
- One person's speech is no longer split between two speakers mid-sentence.

## [0.15.119] - 2026-10-29

### Fixed

- The other side of a call is no longer recorded twice when an app like Mixo replays call audio.

## [0.15.118] - 2026-10-27

### Changed

- Automatic updates are on by default, so Corder stays current without a click. If you turned them off, they stay off.

## [0.15.117] - 2026-10-26

### Changed

- The record button is back to its compact size.

## [0.15.116] - 2026-10-26

### Fixed

- Check for updates shows the result right away, without a placeholder card first.

## [0.15.115] - 2026-10-26

### Fixed

- Moving the pointer off a header button now clears its hover and tooltip.

### Changed

- The record button is the same size as the other header buttons.

## [0.15.114] - 2026-10-26

### Fixed

- Hovering a stack in the dark theme no longer shows the cards beneath it.

## [0.15.113] - 2026-10-26

### Fixed

- Stacks highlight on hover like any other recording.

## [0.15.112] - 2026-10-26

### Fixed

- Stacks are easier to see in the light theme.

## [0.15.111] - 2026-10-26

### Fixed

- The dot between length and date is white on a selected recording.

## [0.15.110] - 2026-10-26

### Changed

- Even spacing around the divider next to the avatar and between the record button and the title.

## [0.15.109] - 2026-10-26

### Changed

- An open stack keeps its card pinned while you scroll its recordings; click it to close the stack.

## [0.15.108] - 2026-10-26

### Changed

- An open stack lists its recordings like the rest of the sidebar.
- No line under stacks.

## [0.15.107] - 2026-10-26

### Changed

- Dark theme description reads Dark UI.

## [0.15.106] - 2026-10-26

### Changed

- Removed the Local only switch.

## [0.15.105] - 2026-10-26

### Changed

- Stacks look like a card with two cards behind it.
- Advanced settings open when signed out.
- AI assistants is hidden for now.

## [0.15.104] - 2026-10-26

### Changed

- Stacks open and close in place with a smooth animation.

## [0.15.103] - 2026-10-26

### Changed

- Imported recordings from the same chat are stacked into one card in the sidebar; opening it shows all their transcripts in one feed. Exact duplicate imports are shown once.

## [0.15.102] - 2026-10-26

### Changed

- The sidebar shows each recording's date next to its length.
- Offline transcription shows only a download button and hides once the model is on this Mac.
- AI assistants keeps just the Copy command button.
- Removed the Summaries and diagnostics switches from Settings.

## [0.15.101] - 2026-10-26

### Changed

- Settings descriptions rewritten in the same short style as the rest.

## [0.15.100] - 2026-10-26

### Changed

- Shorter descriptions in Settings.

## [0.15.99] - 2026-10-26

### Fixed

- Deleting a meeting now also deletes its copy in your account, even with Sync transcripts turned off. In Local only mode the deletion waits and runs when you turn Local only off.
- If news can't be loaded, Corder waits longer between retries instead of trying every 30 minutes.

## [0.15.98] - 2026-10-26

### Fixed

- The Update available button no longer wraps onto two lines next to a long meeting title. The title shortens instead.

## [0.15.97] - 2026-10-26

### Changed

- Security: Corder runs with fewer system exceptions. Two code-execution permissions it no longer needs were removed.

## [0.15.96] - 2026-10-26

### Added

- Summaries and chapters can now run on your Mac through LM Studio, Ollama or llama.cpp server. Pick Local model in Settings, Advanced. It works without an account and in the meeting's own language.
- Local only mode in Settings, Advanced: Corder stops every cloud request and only downloads the speech model and app updates.
- Settings, General: switches for syncing transcripts to your account and for automatic titles.

### Changed

- Automatic titles now send three short excerpts of the transcript instead of the whole text.
- Dropbox keys moved from a plain file to the macOS Keychain.
- Clearer wording about diagnostics: they are on by default and can be turned off in Settings.
- Corder checks for news every 6 hours instead of every 30 minutes.

### Fixed

- Security: a website open in your browser could read recordings and transcripts through Corder's local server. Corder now answers only requests addressed to itself.
- The Update available button did nothing when the update had already downloaded in the background. Now it installs right away.

## [0.15.95] - 2026-10-26

### Fixed

- With the MacBook lid closed and Bluetooth headphones on, your own voice was not recorded. Corder picked the Mac's built-in microphone, which is off while the lid is closed. Now it skips it with the lid closed, and if the microphone it picked gives only silence, it switches to your headphones within two seconds and keeps recording into the same file.

## [0.15.94] - 2026-10-21

### Fixed

- The same recording no longer comes out once with "ё" and once without it. The final text cleanup could add or drop "ё" at random; now it keeps the spelling the speech recognition chose.

## [0.15.93] - 2026-10-21

### Changed

- With Bluetooth headphones, recording now starts right away. On the Auto microphone setting Corder records with the Mac's microphone and never switches the headphones into headset mode, so they keep their full sound quality. This also holds when you put the headphones on in the middle of a recording. If you picked a microphone yourself, Corder uses it.

## [0.15.92] - 2026-10-21

### Fixed

- With Bluetooth headphones, recording could fail to start in 0.15.91 (most often during a call). The microphone choice is back to how it was in 0.15.90 while a better fix is finished.
- Starting a recording or catching a call with Bluetooth headphones no longer freezes Corder's window and menu for a few seconds.
- When an AI assistant asks Corder to transcribe a file on this Mac, the audio is never sent to the cloud, even while the on-device model is still downloading.

### Changed

- In the dark theme, a selected session that was transcribed from a file is highlighted in blue instead of green, and the dot of the selected session is white.

## [0.15.91] - 2026-10-21

### Changed

- With Bluetooth headphones, recording now starts instantly. On the Auto microphone setting Corder records with the Mac's microphone and leaves the headphones alone, so they keep their full sound quality during the recording. If you picked a microphone yourself, Corder still uses it.
- Corder no longer deletes the original audio of older recordings on its own, so any recording can be transcribed again later with full quality. When recordings start to take a lot of space, Corder offers to move sessions older than three months to the Archive instead.
- With automatic updates turned on, a downloaded update is now installed at a quiet moment (nothing recording or transcribing, and the Mac idle for a while) instead of waiting until you quit Corder.

## [0.15.90] - 2026-10-21

### Changed

- Sessions transcribed from a file, dropped on the window or handed over by an AI assistant, now have a blue dot in the list instead of a green one, so you can tell them apart from your recordings. Hover a session to see where it came from.

## [0.15.89] - 2026-10-21

### Added

- Claude (and other apps that support MCP) can now work with Corder: give it an audio or video file, such as a Telegram voice message, and Corder transcribes it on your Mac with the on-device model and saves it as a session in your library. Claude can also list, read and search your sessions. To connect, open Settings, Advanced, AI assistants, copy the command and run it once in Terminal.

## [0.15.88] - 2026-10-21

### Added

- Each meeting now shows exactly when it was recorded (weekday, date and time) next to its title, and hovering a meeting in the list shows the same.

### Changed

- Corder gives back the memory of the on-device transcription model when it has been idle for an hour, or as soon as macOS runs low on memory.
- The menu uses less energy during a recording.

### Fixed

- Switching headphones or audio devices in the middle of a recording no longer freezes Corder for a few seconds.
- Two meetings processed at the same time no longer load the speaker models twice.
- On a long meeting, the final text cleanup no longer stops halfway through.
- Starting Corder with a very large library is quicker.

## [0.15.87] - 2026-10-21

### Fixed

- Long meetings use far less memory while they are processed, so a two- or three-hour recording no longer risks Corder being closed by macOS on Macs with 8 GB.
- A meeting that failed while you were offline, or right after the Mac woke up, is now retried automatically once you are back online, instead of saying the API key is missing.
- A brief Wi-Fi drop while uploading no longer fails the transcription; Corder retries that part. Hotel and captive-portal networks are recognised as "offline" too.
- A stuck upload can no longer hold up the transcription of every other meeting.
- Scrubbing through a long recording no longer loads the whole file into memory each time, and an unplugged external disk can't crash the player.
- Pressing Install on an update you postponed during a recording works again.
- The recording pill remembers where you dragged it even after a quick stop and restart.
- Dropping a file that can't be read no longer leaves a half-converted copy behind.

## [0.15.86] - 2026-10-21

### Fixed

- Very long recordings (over about three hours) are saved in full. Recording audio now takes half the disk space, and a file can no longer become unreadable past 4 GB.
- If the other side's audio stops coming through mid-call (for example after the audio system restarts), Corder reconnects to it, keeps both sides in sync, and warns you if it can't.
- If your microphone stops delivering sound mid-recording, Corder reconnects to it on its own.
- Fixed a rare crash when switching audio devices during a recording.
- Creating a share link for a long meeting no longer freezes Corder while the audio is prepared.
- Corder stays responsive while a long recording is being processed after you stop it.

## [0.15.85] - 2026-10-21

### Changed

- Corder now uses almost no energy while its window is closed or hidden. Before, the hidden window kept checking for updates to settings several times a second for as long as the app ran.
- Call detection does less work: it only looks at the microphone when a meeting app is open, and never makes the menu or windows wait on it.
- Archived meetings are deleted after 7 days even if you never quit Corder, and old downloads are cleaned up regularly.
- The diagnostics log no longer grows without limit.

### Fixed

- A stuck network request (summary, chapters, title, cloud audio) no longer freezes the Library window; it gives up after a few minutes instead.

## [0.15.84] - 2026-10-21

### Fixed

- Quitting Corder, logging out or shutting down the Mac while recording now finishes and saves the recording first, instead of cutting it off.
- Signing in or out during a recording waits for the recording to be saved before Corder restarts.
- Opening a second copy of Corder no longer cuts off a recording that the first copy is making.
- If the disk gets nearly full during a recording, Corder warns you, and if it runs out it stops and saves the recording instead of silently recording nothing.
- If your session expires in the middle of a recording or transcription, the meeting stays complete and in the right place.
- Opening a meeting while it is still recording no longer leaves it with a cut-short playback file; playback becomes available as soon as the recording stops.
- Playing a video while it is being prepared from several places at once no longer prepares it twice.
- If Corder can't open its library (for example on a full disk), it now explains what to do instead of quitting without a word, and it never replaces your library with an empty one.
- Deleting a meeting while it is transcribing stops the transcription, and deleted meetings no longer leave downloaded copies behind.
- An interrupted download or share no longer leaves a broken copy that later downloads reuse.

## [0.15.83] - 2026-10-21

### Fixed

- A meeting that happened to be titled "Daily standup", "All hands, Q1 review" or one of a few other old sample names could disappear after a restart. Real meetings are never removed that way any more.
- A recording where Corder heard no speech is moved to Archive as before, but its audio now stays there for the full 7 days instead of being deleted right away, so you can still listen to it or transcribe it again.
- Recording no longer stops when the screen goes dark. An in-person meeting on a laptop nobody touches keeps recording, and the Mac does not doze off mid-meeting.
- If screen sharing ends while you record with video (the "Stop Sharing" button, or the screen permission changes), the video stops there but the audio keeps recording and you can stop it as usual. Before, the recording got stuck and could not be stopped.
- Old original audio tracks are only cleaned up when the playback copy is complete.
- Renaming a meeting while it records or transcribes no longer moves its folder in the middle of the work; the folder follows the new name when it is done.
- Starting a recording right when Corder noticed a call no longer fails with "Already recording".
- Fixed a rare crash with on-device transcription while the model was still being prepared for the first time.
- If your audio device changes right as a recording starts (for example Bluetooth headphones switching on), your microphone keeps recording.

## [0.15.82] - 2026-10-20

### Fixed

- Start recording no longer freezes the menu for about three seconds with Bluetooth headphones. The menu now says "Starting recording…" while the headset switches its microphone on, and a second click in that moment no longer stops the recording it just started.

## [0.15.81] - 2026-10-20

### Changed

- While a recording is processed, the card says what is happening right now: preparing audio, transcribing, checking for missed words, cleaning up the text, identifying speakers or saving the transcript, instead of "Transcribing" the whole time.

### Fixed

- The position knob on the player timeline has a white ring in the dark theme too, instead of a dark one.

## [0.15.80] - 2026-10-20

### Added

- Drop audio or video files onto the Corder window to transcribe them. Each file becomes its own session with speakers, a title and a summary, the same as a recording. Works with mp3, m4a, wav, aiff, flac and the sound of mp4 or mov files. Several files at once are transcribed one after another.

## [0.15.79] - 2026-10-09

### Changed

- Recordings with only a microphone track now show transcription progress instead of a still bar.
- The pre-roll setting explains what it keeps: a few seconds of audio from before you press Record when a call is detected, and nothing before the click when it is off.
- Error messages when a recording cannot start or be saved are now in the app language instead of Russian only.
- Diagnostics while signed out use a random per-install identifier, so guest devices are counted as devices instead of all sharing one id.

### Fixed

- Cancelling a transcription no longer writes the whole meeting row, so a title or pin changed at the same moment is kept.
- Database errors while a transcript is being replaced are logged instead of silently ignored.
- A malformed transcription endpoint fails that meeting instead of crashing the app.
- The launch cleanup of known hallucinated lines runs in the background instead of delaying the menu bar icon on large libraries.
- The log now records time spent waiting for a decode slot, the pinned language and vocabulary prompt size, thermal state and Low Power Mode, the WhisperKit version, mic write errors and a failed screen stream in the recording summary.

## [0.15.78] - 2026-10-09

### Changed

- Hovering a session in the sidebar hides the divider above it and the one below it, the same way selecting it does, so the rounded hover fill never touches a straight line.

## [0.15.77] - 2026-10-09

### Changed

- The sidebar no longer draws a divider on the selected session or directly under it, so the straight line no longer crosses the rounded highlight.

## [0.15.76] - 2026-10-09

### Changed

- The divider line above each session in the sidebar list now has square ends. It was drawn as the top border of a rounded row, so it curved down at both corners.

## [0.15.75] - 2026-10-09

### Changed

- On-device transcription now uses Whisper large-v3-turbo, the same model family as the cloud. The model that shipped as "Turbo" until now was the full large-v3 with a 32-layer decoder; the real turbo has 4. Measured on an M1 Air with a 7-minute two-track call: both tracks decoded in 30 seconds instead of 131, and the text agreed with the cloud transcript slightly better. The 1.5 GB model downloads in the background on the first launch after the update; the old 3 GB model is removed once the new one is on disk.
- On-device transcripts now get the same language guard as cloud ones: a track with a few windows misheard as English is re-transcribed in the meeting's language, and summaries and titles follow that language too.
- Speech islands on the on-device path are now joined with a short pause, as on the cloud path, so Whisper keeps sentence boundaries instead of running short replies together.

- The cloud plans card shown during on-device transcription now says cloud transcription is about twice as fast, not 5 to 10 times: with the new model that is the honest figure.

### Fixed

- Signed in but not admin, and "sign in to share" while signed in: when the account's refresh token had been revoked (a sign-out on another Mac, or two Macs sharing one migrated session), Corder kept the cached email but dropped the admin role and tier, and cloud calls went out unauthenticated. A dead token now signs the app out properly, explains why, and opens the sign-in modal; a network blip no longer touches the cached role or tier. Signing out on one Mac no longer signs out your other Macs.
- The log now records the app version, macOS version and hardware at launch, and one line per transcribed track with decoding time, decoder steps, fallbacks and detected languages, so a slow transcription can be diagnosed from a report.

## [0.15.74] - 2026-10-09

### Fixed

- The line under the active tab (Transcript, Summary, Chapters, Recording, General, Advanced) now has square ends instead of rounded ones.

### Added

- A back arrow to the left of General closes Settings with one click.

## [0.15.73] - 2026-10-06

### Changed

- The cloud plans offer on the transcribing card now appears as soon as transcription starts, not after 30 seconds.

## [0.15.72] - 2026-10-06

### Changed

- While a recording is being transcribed on your Mac, the card now offers the cloud plans: on the same Mac, cloud transcription finishes 5 to 10 times sooner, and Pro starts at $3 a month. The offer appears after 30 seconds of waiting, and the cross hides it for four hours.

## [0.15.71] - 2026-10-04

### Fixed

- On-device transcription no longer fails on slower Macs. A Mac with 8 GB of memory could spend more than 45 minutes on a long meeting, and the freeze detector took that for a hang and marked the recording as failed while it was still working. Pressing Re-transcribe then started it over from zero. Progress is now counted chunk by chunk, so a transcript that is still moving is never stopped.
- On-device transcription needs about a third less memory on 8 GB Macs, and several recordings queued at once now take turns instead of all decoding together.
- If a Mac still transcribes slower than real time, a signed-in user's recording is finished in the cloud instead of taking hours.
- The "Other side not recorded" warning no longer appears while you wait for a call to start. Before anyone has spoken there is nothing to record. The warning now shows only when audio is playing and Corder is not capturing it.
- Free accounts no longer send text cleanup requests that the server always refuses.

## [0.15.70] - 2026-09-09

### Fixed

- In-person recordings no longer come back half-translated into English. The language guard that catches Whisper mishearing a few chunks as English (and translating them instead of transcribing) only protected calls; a meeting recorded in one room on the microphone had no guard at all. The same majority-language check and forced re-pass now cover in-person recordings, and the text cleanup pass is told the detected language instead of assuming English.

## [0.15.69] - 2026-09-08

### Fixed

- Recording an in-person meeting no longer shows the false "Other side not recorded" warning. That warning is about losing the other side of a call; it now appears only when a call is actually happening (Bluetooth route or a call app using the microphone), never when you are just recording the room.

## [0.15.68] - 2026-09-08

### Fixed

- Sharing a link now works on the first try after the app has been open for a while. The sign-in token could quietly expire, the first Share attempt failed (or shared without audio), and only a retry went through. The token is refreshed before every share, cloud transcription and summary call now.

## [0.15.67] - 2026-08-31

### Fixed

- Playback no longer goes dead with Bluetooth headphones connected. The app was re-scanning audio devices on every settings poll, each scan could stall for seconds on the Bluetooth stack, and those stalls starved the player's own connection: pressing Play did nothing. Device scans are now cached off the request path, so the app stays responsive.
- A stuck audio export can no longer hang its download forever: it is cancelled after a timeout instead of holding the connection.
- Pressing Play recovers itself: if the audio fails to load on the first try, the player reloads it and starts as soon as data arrives.

### Changed

- The Copy button now shows that it worked: it flashes green with a drawn-in checkmark, alongside the usual toast. Same feedback on the Transcript, Summary and Chapters tabs.

## [0.15.66] - 2026-08-27

### Fixed

- When the primary speech service is out of capacity, the rest of the recording switches to the backup model at once. Every piece used to retry the exhausted service for 15 seconds before switching, so a long recording could sit for minutes; the service's own "try again in N seconds" is now honoured and remembered for the following pieces. Free plans are pointed to the on-device model just as quickly.
- A failed transcription now records its reason in your account, so support can see what went wrong even if you never send a report.

## [0.15.65] - 2026-08-27

### Fixed

- Summary and Chapters follow the transcript. Re-transcribing a recording used to keep the recap and chapters generated from the old transcript, so they could still describe speakers the new transcript no longer had; a changed transcript now clears both and regenerates them.
- Speaker names survive a re-transcribe. Names you gave to speakers were silently dropped when a recording was transcribed again; they are carried over whenever the run finds the same speakers.
- Chapters are sized to the meeting: about one per 5 minutes (2 to 12), instead of a chapter every couple of lines (a 38-minute call came back with 28). Long meetings are chaptered end to end; the last part of a 2-hour recording used to be left out.
- A recap cut off at the output limit is retried with a larger one, and generating the recap while the automatic one is still running no longer produces it twice.
- Recovering untranscribed passages now sends a few short uploads instead of one request per passage; the per-passage requests were tripping the speech service's rate limit and each waiting seconds to retry.

## [0.15.64] - 2026-08-26

### Fixed

- Passages the speech model silently collapsed are recovered. A decode window can come back as a few repeated tokens ("50 50", "да, да, да") standing in for 10 to 40 seconds of real talk; those stretches are now detected, transcribed again on their own, and replaced. Audio is also uploaded in 3-minute pieces so one bad window can no longer poison the minutes after it.
- Speech under cross-talk is no longer skipped. When both sides talk at once, the other person's words (and yours) used to be treated as "not yours to recover" and left out; each track is now checked for untranscribed speech on its own, since a headphone call and the far-end tap never carry the other voice. On a real 38-minute call this brought back about 100 seconds of the other side that had gone missing.

## [0.15.63] - 2026-08-26

### Fixed

- The other side of a call is no longer scrambled in time. Their lines used to be re-timed through a second speech model and interpolated between anchor words, which could show a phrase minutes away from where it was said, hand it to the wrong speaker, squeeze a whole sentence into a fraction of a second, or drop it as silence. Every line now keeps the exact moment it was spoken, using per-word timing from the transcription itself, and goes to the speaker who was talking at that moment. Short replies from the other side that used to vanish between your own lines are back where they belong.
- Phantom speakers. When the automatic speaker estimate produced an extra voice holding only a few seconds of the whole call, it appeared as a separate "Speaker N" with someone else's words. Such slivers are now folded back into the voice they came from.
- Far-end transcription quality. The other side's audio was uploaded in 66-second pieces of the raw capture format with every pause removed, which merged short replies into run-on lines and garbled the joins. It now goes up as 16 kHz mono in 6-minute pieces cut at silence, with short pauses kept between utterances, and a quiet track is levelled before transcription.
- Your own lines are no longer nudged onto a neighbouring moment. The old placement pass could move a short reply next to another line so the two read as duplicates.

## [0.15.62] - 2026-08-25

### Fixed

- Your own voice can no longer be silently dropped from a saved recording. A retained mic track is never overwritten with silence during background compaction, the audio conversion now streams reliably at any length instead of a single giant pass that could come back empty, and if a session's microphone captures nothing while the other side is recorded, you are told right away instead of finding out on playback.

## [0.15.61] - 2026-08-24

### Fixed

- Playback that stayed silent on a recording you watched finish transcribing now works. The player was holding on to an early, empty fetch and never reloaded the finished audio; it now picks up the file the moment it's ready, and a single click on Play starts it.
- Renaming a speaker is instant. The new name used to sit on the old one for a couple of seconds while it saved, which read as nothing happening; it now updates immediately and saves in the background.

## [0.15.60] - 2026-08-21

### Changed

- Backend maintenance only. Tightened the sync database's access rules
  and query performance behind the scenes. Nothing in the app itself
  changed in this build.

## [0.15.59] - 2026-08-17

### Added

- "Regenerate title" in a recording's right-click menu. Titles are
  generated once, when a recording is first transcribed, so older
  recordings keep whatever name they were given; this re-runs the
  titler on demand.

### Fixed

- Meeting titles are about the meeting, not its first ten minutes. The
  titler only ever read the opening of a transcript, so a call that
  started with small talk got named after the small talk: an hour-long
  session titled after a cake mentioned in the first minutes. It now
  reads the whole transcript (sampled evenly across it when very long)
  and is told to ignore greetings and chit-chat.

### Changed

- Summaries are back to dense bullets under every heading, instead of
  paragraphs. The prose format paraphrased away exactly what a recap is
  read for: the reference someone cited, the per-item decision, the bug
  raised once. Existing summaries in the old format offer to regenerate.
- A summary of a very long meeting now samples the whole recording rather
  than stopping partway through it.

## [0.15.58] - 2026-08-11

### Fixed

- Meeting titles drifting into English. A Russian call could come back
  titled "Interface issues and game setup" while every other recording
  was named in its own language. Titles are now generated in the
  language the recording was actually spoken in, and a title that comes
  back in the wrong writing system is regenerated before it is saved.
  Rename a recording by hand, or clear its name to have a new one
  generated.

## [0.15.57] - 2026-08-05

### Fixed

- Missing stretches of real speech in transcripts. The speech model
  occasionally skips a passage mid-recording (10+ seconds of audible
  talk coming back empty, more likely on fast or mumbled speech).
  Corder now detects stretches where your voice is clearly present but
  no text came back, and re-transcribes just those spots with a
  focused second pass. On the reported recording this restored 3
  skipped passages, about 23 seconds of speech. Re-transcribe an
  affected recording to apply.

## [0.15.56] - 2026-08-05

### Changed

- The player scrubber is now draggable: press and hold anywhere on the
  bar and slide to the exact moment, including all the way to 0:00.
  On hover the bar grows properly and shows a position knob, so
  grabbing it no longer takes pixel-level aim.

### Fixed

- Transcript chronology on quiet microphone tracks, properly this time.
  Your phrases are now verified against which channel actually carries
  the voice at that moment (your mic vs the other side), so a phrase
  can no longer appear before a question it answers or in the middle of
  the other person's monologue. On the reported recording this
  corrected 38 of 72 placements, including the very first exchange.
  Re-transcribe an affected recording to apply.

## [0.15.55] - 2026-08-05

### Fixed

- Transcript chronology on quiet microphone tracks. When your mic mostly
  listened, some of your phrases could land at the wrong point of the
  timeline and interleave incorrectly with the other speaker. Your turns
  are now anchored to the moments your mic actually picked up speech, so
  the merged transcript follows the real order of the conversation.
  Re-transcribe an affected recording to apply.

## [0.15.54] - 2026-08-04

### Fixed
- Transcription is more resilient under load: if the cloud service is briefly rate-limited, Corder now finishes the chunk through a backup path instead of failing the whole recording.

## [0.15.53] - 2026-08-04

### Fixed
- Auto-summary and auto-chapters now appear on their own once a recording finishes. They are generated a moment after the transcript is ready, and the tabs no longer stay on the empty state until you reopen the meeting.

### Added
- Automatic updates: turn it on in Settings, General and new versions install themselves the next time you quit Corder, with no pop-up to click.
- Rate Corder straight from the profile menu.

### Changed
- Settings tidy-up: tighter spacing and no divider lines.

### Removed
- The standalone bug-report button. Diagnostic logs still ship from the error prompts and the once-a-day anonymous diagnostics.

## [0.15.52] - 2026-08-04

### Added
- Automatic updates: turn it on in Settings, General and new versions install themselves the next time you quit Corder, with no pop-up to click.
- Rate Corder straight from the profile menu.

### Changed
- Settings tidy-up: tighter spacing and no divider lines.
- Important updates now install automatically.

### Removed
- The standalone bug-report button. Diagnostic logs still ship from the error prompts and the once-a-day anonymous diagnostics.

## [0.15.51] - 2026-08-03

### Added
- Automatic updates: turn it on in Settings, General and new versions install themselves the next time you quit Corder, with no pop-up to click.
- Rate Corder straight from the profile menu.

### Changed
- Settings tidy-up: tighter spacing and no divider lines.
- Important updates now install automatically.

### Removed
- The standalone bug-report button. Diagnostic logs still ship from the error prompts and the once-a-day anonymous diagnostics.

## [0.15.50] - 2026-08-03

### Added
- Pro and Max can download the on-device model in Settings, Advanced as an offline backup, so a transcript still finishes if your connection drops mid-call.

### Changed
- Reorganized Settings: General holds the everyday toggles (recording equalizer, theme, notifications, auto-transcribe, auto-summary, auto-chapters); Advanced holds capture and device settings (microphone, screen video, recordings folder, launch at login, diagnostics). Advanced is now visible without signing in.
- Paid plans no longer pre-download the on-device model in the background after you upgrade. It is opt-in now, from the Offline transcription setting.

### Fixed
- A finished cloud transcript no longer shows a stray "Preparing model" while a background model download runs.
- Dropped a "DimaTorzok" subtitle credit that could surface in a transcript over a silent stretch.

## [0.15.49] - 2026-08-03

### Added
- Pro and Max can download the on-device model in Settings, Advanced as an offline backup, so a transcript still finishes if your connection drops mid-call.

### Changed
- Paid plans no longer pre-download the on-device model in the background after you upgrade. It is opt-in now, from the new Offline transcription setting.

### Fixed
- A finished cloud transcript no longer shows a stray "Preparing model" while a background model download runs.
- Dropped a "DimaTorzok" subtitle credit that could surface in a transcript over a silent stretch.

## [0.15.48] - 2026-08-03

### Added
- Pro and Max can download the on-device model in Settings, Advanced as an offline backup, so a transcript still finishes if your connection drops mid-call.

### Changed
- Paid plans no longer pre-download the on-device model in the background after you upgrade. It is opt-in now, from the new Offline transcription setting.

### Fixed
- A finished cloud transcript no longer shows a stray "Preparing model" while a background model download runs.
- Dropped a "DimaTorzok" subtitle credit that could surface in a transcript over a silent stretch.

## [0.15.47] - 2026-08-03

### Added
- Pro and Max can download the on-device model in Settings, Advanced as an offline backup, so a transcript still finishes if your connection drops mid-call.

### Changed
- Paid plans no longer pre-download the on-device model in the background after you upgrade. It is opt-in now, from the new Offline transcription setting.

### Fixed
- A finished cloud transcript no longer shows a stray "Preparing model" while a background model download runs.
- Dropped a "DimaTorzok" subtitle credit that could surface in a transcript over a silent stretch.

## [0.15.46] - 2026-07-31

### Added
- A Manage subscription shortcut in the profile menu, opening your account on getcorder.com to manage billing, usage, and cancellation.

## [0.15.45] - 2026-07-31

### Added
- An Upgrade shortcut in the profile menu, opening the plans.

### Changed
- Signed-out guests keep two recordings before signing in.

## [0.15.44] - 2026-07-14

### Removed
- The MCP token endpoint. `/api/account/mcp-token` handed out your live Supabase
  token to any caller on the machine, and nothing in the app used it: the API
  access card was pulled from Settings long ago. It is gone, along with the
  unused frontend that called it.
- The Dashboard statistics card (Recordings / Total recorded / This week). It was
  behind a setting that defaulted to off and had no toggle anywhere in the app, so
  no one ever saw it. Removing it also drops a settings poll that ran every five
  seconds and a scan of every meeting you own.

## [0.15.43] - 2026-07-13

### Fixed
- A silent or near-silent track no longer produces a phantom speaker saying "자막:" (Korean for "subtitles"). Whisper emits bare caption words over silence, and they were slipping past the hallucination filter and showing up in transcripts as an extra participant. Segments made up of nothing but caption words are now dropped, while genuine speech that happens to contain the word is kept.

## [0.15.42] - 2026-07-12

### Fixed
- Starting a recording no longer aborts with a "couldn't start recording (-10868)" error when a Bluetooth headset's mic is in a finicky state (e.g. AirPods mid-connection or with one earbud). Corder now falls back to the built-in mic and records instead of failing outright.

## [0.15.41] - 2026-07-12

### Changed
- The floating recording equalizer no longer hard-stops at the screen edge when you drag it. It now resists with an elastic rubber-band the further you push past the edge and springs back fully into view when you let go, like macOS Picture-in-Picture.

## [0.15.40] - 2026-07-11

### Changed
- Downloaded files (audio, transcript, bundle) are now named after the meeting title, e.g. "Вакансия и процесс найма.m4a", instead of the internal recording ID. Titles with non-ASCII characters (Cyrillic and others) are preserved.

### Fixed
- The Library window could get stuck permanently blank (white) if its content failed to load at launch, e.g. when the Mac was briefly busy. Corder now retries longer, with backoff, and reloads automatically the moment you bring the window back into focus, so a one-off startup hiccup can no longer strand the window blank until a relaunch.

## [0.15.39] - 2026-07-10

### Fixed
- Calls no longer come back with half the transcript translated into English. Each track's language is detected from the speech itself and pinned for the whole call, so a quiet or Bluetooth-routed other side stays in the language it was actually spoken in instead of being silently translated.

## [0.15.38] - 2026-07-08

### Fixed
- **Critical: signing in no longer deletes the audio of recordings you made
  while signed out.** The sign-in migration moved recording folders by their old
  id-based name, so it missed the human-readable "<date> <title>" folders (added
  in 0.15.29), never moved them, and then cleared the guest bucket, deleting the
  audio. It now moves folders by their real name, re-bases the stored paths onto
  your account, and **never deletes a recording folder it did not successfully
  move**. Transcripts were unaffected; only already-lost audio can't be recovered.

## [0.15.37] - 2026-07-08

### Fixed
- Your own replies no longer go missing or land at the wrong time in the
  transcript. Corder re-derived the timing of your microphone track and could
  lay a real phrase onto a silent stretch, where an anti-bleed filter then
  deleted it. Your track now keeps the transcriber's own (reliable) timing, so
  short replies stay put and stop disappearing. Verified on a real call: a
  dropped question came back at the right spot and ~40 more of the speaker's
  turns were preserved.

## [0.15.36] - 2026-07-08

### Fixed
- "Launch at login" now survives app updates. If an update ever drops the
  macOS login-item registration, Corder re-registers it on the next launch
  instead of silently turning the setting off, you no longer have to re-toggle
  it after updating.

## [0.15.35] - 2026-07-07

### Changed
- The guest sessions-left badge stays a neutral pill even when you're down to
  your last session, it no longer turns green when running low.

## [0.15.34] - 2026-07-07

### Fixed
- Playback no longer stays stuck after you press play while a recording is still
  in progress. The player pre-loaded the audio before the mix existed (it's made
  only at stop) and got stuck in an error state; the play button now re-fetches
  the finished audio, so it plays once the recording is done.

## [0.15.33] - 2026-07-07

### Fixed
- An audio-only recording no longer lights up the macOS screen-sharing
  indicator (the "Currently Sharing / Stop Sharing" control) when your output is
  Bluetooth. Corder was starting a screen-capture stream to feed a system-audio
  backup that's been dead since 0.15.22, so it did nothing but show a scary
  "is recording my screen?" indicator and a Stop Sharing button that killed part
  of the capture without stopping the recording. Screen capture now starts only
  when you actually record video.

## [0.15.32] - 2026-07-07

### Fixed
- Recording your voice through headphones/AirPods after switching to them
  mid-call no longer plays back sped-up. 0.15.28 fixed one cause but missed the
  audio resampler, which was being finalised after the first buffer, so all the
  headphone audio after that collapsed. Verified the resampler now keeps the
  right length across the whole stream.

## [0.15.31] - 2026-07-07

### Changed
- The "Send a report" button on the red transcription-error toast is now a solid
  white button with black text (was a hard-to-read transparent white).

## [0.15.30] - 2026-07-07

### Changed
- The floating recording equalizer now stays visible the whole time you're
  recording, including while the Corder window is open, it used to hide
  itself whenever Corder was in the foreground.

## [0.15.29] - 2026-07-07

### Added
- Recording folders on disk now have readable names, `2026-07-07_10-19 Sync
  with team` instead of a random `a34e3352-…` id. Existing recordings are
  renamed automatically. Recordings without a title yet (or while signed out)
  get a date-and-time name; the title is filled in once it's generated.

### Fixed
- The transcript now collapses a short phrase Whisper sometimes repeats over
  silence ("Bye-bye. Bye-bye. Bye-bye.") down to a single instance.

## [0.15.28] - 2026-07-07

### Fixed
- Your voice no longer records sped-up/garbled when your mic switches to a
  different-rate device mid-recording (e.g. AirPods, which capture at 16 kHz,
  grabbing the mic a moment after recording started on the 44.1 kHz built-in
  mic). A 0.15.27 regression wrote the alignment padding in the new device's
  sample rate into the original file, scrambling the timeline. Padding now
  always matches the file, and a buffer that can't be resampled cleanly is
  dropped rather than written at the wrong rate.

### Changed
- Auto-title is always on now and no longer has a Settings toggle, every
  recording gets a generated title.
- The bug-report button sends immediately instead of waiting out a 10-second
  countdown.
- Sign-in copy now reads "unlocks unlimited sessions".

## [0.15.27] - 2026-07-07

### Fixed
- Your microphone now follows a mid-recording audio-device change. If you
  switched your input (for example plugged in headphones or AirPods while on a
  call), mic capture could silently die for the rest of the meeting, the
  equalizer went flat and your side recorded as silence. Corder now detects the
  switch, re-taps the new device, and keeps your voice recording without a gap.

## [0.15.26] - 2026-07-06

### Fixed
- The menu-bar icon no longer intermittently clips to "( )". The idle ring was
  an SF Symbol whose rendered size sat at the menu-bar height limit, so macOS
  clipped its top and bottom (instead of scaling) whenever it re-laid-out the
  status item, on display sleep/wake, external-monitor connect/disconnect, or
  fullscreen transitions. It's now a fixed-size ring drawn the same way as the
  recording dot (which never clipped), and the button scales any icon down
  rather than clipping it.

## [0.15.25] - 2026-07-04

### Added
- Screen video now records at a small, space-saving resolution (720p) by
  default, so recordings stay light on disk. Signed-in users get a new "Record
  in high resolution" toggle (Settings, under Screen video recording) to capture
  at the display's native resolution, up to 4K. Bitrate scales with the chosen
  size.

## [0.15.24] - 2026-07-03

### Fixed
- A failed atomic file-swap during audio compaction or the playback-format
  rewrite could delete a recording's audio instead of leaving it untouched. The
  swap now always keeps the original intact on any failure.

### Changed
- Added a database index on segments-by-speaker, speeding up speaker
  merge/reassign and the meeting-list preview on large libraries.
- Settings cancels a pending debounced save when the panel unmounts.

## [0.15.23] - 2026-07-03

### Changed
- Recordings take much less disk. Retained audio (your mic, the far end, and the
  playback mix) is now stored as 16 kHz mono 16-bit PCM, exactly what
  transcription and playback use, instead of the far larger 44.1/48 kHz stereo
  float32 the capture produced. Existing recordings are compacted in the
  background on launch. Combined with the removed silent backup track, a
  reported ~940 MB meeting drops to roughly ~110 MB with no change to transcript
  or playback quality.

## [0.15.22] - 2026-07-03

### Changed
- Recordings take far less disk. The `system_sck.wav` backup track, a second
  far-end capture that is always silent (48 kHz stereo, hundreds of MB on a
  long call), is no longer written, and any left by older builds are cleaned
  up automatically on launch.

## [0.15.21] - 2026-07-03

### Fixed
- Screen video from a recording interrupted by a crash, a forced quit, or an
  app update is no longer lost. The video is now written in a crash-safe form
  and is recovered on the next launch alongside the audio (up to the last few
  seconds before the interruption), instead of the interrupted file being
  unplayable. Only relevant when Screen video recording is enabled.

## [0.15.20] - 2026-07-03

### Fixed
- The "Capture your screen too" pitch no longer appears when Screen video
  recording is turned off. It could show for audio-only users because the panel
  assumed screen video was on until settings loaded (a stale default from when
  video used to be on by default); it now stays hidden unless screen video is
  actually enabled.

## [0.15.19] - 2026-07-03

### Fixed
- A recording interrupted by a crash, a forced quit, or an app update is no
  longer lost. Whatever was captured up to the interruption is now recovered
  and transcribed automatically on the next launch. Previously the interrupted
  file's header was never finalized, so it read as empty (zero length) and got
  discarded even though the audio was sitting on disk.

## [0.15.18] - 2026-07-03

### Added
- Settings → General has a new "Recording equalizer" switch (on by default).
  Turn it off to hide the floating equalizer pill that hovers over your screen
  while recording. Recording still starts and stops from the menu-bar icon and
  the in-app button.

### Changed
- System notifications are now off by default. Turn them back on any time in
  Settings → General for banners on recording start, transcript ready, and
  network loss.
- Settings → General is reordered: the recording equalizer and screen-video
  switches sit at the top, and the Microphone picker now sits just above the
  Recordings folder.

### Fixed
- The update and sign-in cards no longer stutter as their 3D tilt follows the
  cursor. The tilt tracks smoothly now and eases back to flat when the pointer
  leaves.

## [0.15.17] - 2026-07-03

### Fixed
- The transcript search Clear (×) button hover is now a full circle. A global
  button padding had inflated the box to a rectangle, so the hover fill looked
  like a rounded rectangle instead of a round button.

## [0.15.16] - 2026-07-02

### Fixed
- The Clear (×) button in the transcript search is now actually visible. Its
  icon was collapsing to zero width as a flex child (the button was there but
  drew nothing), so searches looked like they had a stray empty gap on the
  right. The counter stays pinned right beside it.

## [0.15.15] - 2026-07-02

### Fixed
- The transcript search match counter no longer jumps around. It's now pinned
  to the right of the field in a fixed-width, right-aligned box, so the digits
  stay put as the count changes (1/237 → 1/3 → 0/0). A Clear (×) button is back
  too, sits right beside the counter. Prev/next now happen with Enter and
  Shift+Enter (no more chevrons crowding the field).

## [0.15.14] - 2026-07-02

### Fixed
- The transcript search no longer shows a stray native "×" clear button
  colliding with the match counter (the "×41" clutter). WebKit draws its own
  clear glyph on every search field; it's now hidden so only the clean
  match-counter + prev/next controls remain.

## [0.15.13] - 2026-07-02

### Fixed
- Recordings now actually PLAY in the app. The playback file was written as a
  32-bit float WAV, which the in-app player (WKWebView) can't decode, so the
  Play button clicked but produced no sound, no duration and no timeline
  scrubbing. The mix is now written as 16-bit PCM, and any older float32 file is
  converted to 16-bit the first time you open the recording. (Audio and
  transcripts were always captured fine; this was purely a playback-format
  issue.)

## [0.15.12] - 2026-07-02

### Fixed
- The other side of a call can no longer go missing from PLAYBACK. Two cases
  are fixed: (1) if the playback mix ever failed to build at record/transcribe
  time, opening the recording now rebuilds it on demand from the mic + system
  tracks (verified end to end), instead of quietly playing your voice only;
  (2) an untranscribed recording whose far end was quiet no longer drops the
  system track from the mix, it's kept whenever it was captured. The
  transcript was always intact; this is about actually hearing the other side
  on playback.

## [0.15.11] - 2026-07-02

### Changed
- Screen video recording is now turned OFF for everyone on this update,
  including anyone who had it enabled. Video is a niche, opt-in feature, turn
  it back on any time in Settings (that's also where Corder asks for Screen
  Recording permission). Audio recording and transcription are unaffected.

## [0.15.10] - 2026-07-01

### Fixed
- Corder no longer installs an update while you're recording. Clicking Install
  mid-recording used to quit and relaunch the app, which killed the in-progress
  recording (a tester lost a meeting this way, and it looked like the app
  "glitched" mid-meeting). The update now waits: finish the recording, then
  install.
- The audio Play button no longer greys out on a finished recording. It used to
  be disabled whenever the stored duration was 0, even though the audio file
  was on disk and perfectly playable, so an in-person / phone-call capture
  looked unplayable. It now enables whenever a playable file exists, and the
  synced screen video plays again with it.

## [0.15.9] - 2026-07-01

### Changed
- Screen video recording is now OFF by default. It's a niche feature, so it's
  opt-in: turn it on in Settings, where Corder now asks for Screen Recording
  permission at that moment instead of at record time. Audio-only recordings
  never touch screen capture (less heat, no permission prompts, fewer failure
  modes).
- Secondary buttons are now backgroundless (outlined) to match the dropdowns,
  for one consistent control style across the app.
- The "Recordings folder" setting matches the Microphone block, with a
  full-width Open button.

### Fixed
- Summary and Chapters now show a clear "Sign in" prompt for signed-out users
  instead of a generic "didn't work" card, they just need a free account.
- Searching the transcript no longer shrinks the search box when the match
  counter appears.
- Clicking a session in the sidebar now closes the Settings pane.
- Signed-out users no longer generate noisy cloud-sync errors in the log.

## [0.15.8] - 2026-07-01

### Fixed
- The other side of a call is no longer lost on slower Macs. On an 8 GB
  machine the system-audio tap can take several seconds to warm up; the
  watchdog was tearing it down and rebuilding every 1.5 s, which reset that
  warm-up and then falsely warned "other side not recorded" even though the
  tap recovered on its own moments later. It now gives a slow tap time to come
  up instead of fighting it, so the first seconds of the far end survive.
- The transcription status now reads "Loading the model…" instead of
  "Optimizing for your Mac", which wrongly implied a one-time setup was running
  again every session when the model was actually already installed.

## [0.15.7] - 2026-07-01

### Changed
- The record button in the header is smaller, so it sits lighter next to the
  title instead of dominating the top bar.

### Fixed
- Corrected the screen-video card wording: your screen video appears after you
  finish recording, not live while you record.

## [0.15.6] - 2026-07-01

### Added
- Settings now has a "Recordings folder" row with an Open button that reveals
  the folder with all your recordings (audio + video) in Finder.

### Changed
- "Screen video recording" moved into General settings, right under Microphone.
- The empty Welcome screen no longer shows the header "+" button (it already has
  its own Start recording button).

### Removed
- The "Catch the start of calls" setting.

## [0.15.5] - 2026-06-30

### Fixed
- The update card no longer shimmers / ripples while it tilts under the cursor, it's pinned to its own GPU layer so the text stays crisp through the 3D tilt.

## [0.15.4] - 2026-06-30

### Changed
- Starting a recording (the header "+" or the menu bar) now jumps straight into
  that new session, so you land on the live recording instead of staying on the
  previous screen.

## [0.15.3] - 2026-06-30

### Changed
- The header record button is 1px smaller on each side, so the filled green
  circle sits level with the outlined toolbar icons next to it.

## [0.15.2] - 2026-06-30

### Fixed
- The header record button now keeps its green on hover (it was falling back to
  the neutral grey hover). Green/red hover shades now match the play button.

## [0.15.1] - 2026-06-30

### Changed
- The header record button's green now matches the audio play button exactly,
  including its hover shade.

## [0.15.0] - 2026-06-30

### Changed
- Tightened the spacing between the header record button and the title.

## [0.14.99] - 2026-06-30

### Changed
- The header record button is now a single toggle: a green "+" to start a
  recording, which turns into a red stop button while recording. Tightened its
  spacing and styling to match the other controls.

## [0.14.98] - 2026-06-30

### Changed
- Bug reports now carry a compact one-line capture diagnostic (output route,
  whether the other side's audio track came up silent, which transcription path
  ran), so a report alone is enough to pinpoint issues like a 2-person call that
  transcribed as one speaker, no back-and-forth needed.

## [0.14.97] - 2026-06-30

### Added
- A green "+" button in the header (left of the title) starts a new recording
  right from the app, no need to reach for the menu bar.

## [0.14.96] - 2026-06-29

### Fixed
- The recording HUD equalizer no longer flickers / disappears repeatedly during
  a recording. A burst of window-occlusion events (Space switches, a full-screen
  call app coming forward) was momentarily pausing the animation and freezing the
  bars; those events are now smoothed so the equalizer stays steady. This
  completes the flicker fix started in 0.14.95.

## [0.14.95] - 2026-06-29

### Fixed
- The recording HUD equalizer no longer flickers or disappears during a
  recording when the Library window's visibility changes. Rapid show/hide flaps
  are now smoothed out.
- "Other side not recorded" now warns on ANY output, not just Bluetooth. If the
  system-audio capture genuinely fails (so a 2-person call would record only
  your side), you're told mid-recording instead of being surprised by a
  one-speaker transcript.
- Cloud sync of speaker labels no longer fails on a freshly created meeting
  (a background ordering race that left speakers out of the cloud copy).

## [0.14.94] - 2026-06-29

### Fixed
- The on-device model now sets up reliably on more Macs. On 8 GB / older Apple
  Silicon the one-time "Optimizing for your Mac" step now gets the time it needs
  instead of timing out and failing your first transcript.
- If your Mac genuinely can't run the on-device model, signed-in users now fall
  back to cloud transcription automatically, so you still get a transcript
  instead of a dead end.
- You can now Cancel during the one-time model setup (it keeps finishing in the
  background, so next time it's instant).
- Clearer status while the model downloads or prepares, including when a cloud
  plan temporarily runs on the on-device model, and a connection-aware message
  (with automatic retry) if the model download drops.

## [0.14.93] - 2026-06-28

### Changed
- Sign out is now red (it's a destructive exit), while keeping the full-width
  button shape. Both Sign out and Sign in have slightly squarer corners.

## [0.14.92] - 2026-06-28

### Changed
- The Advanced settings tab is now hidden entirely while you're signed out.
  Its options (auto-title, auto-summary, auto-chapters) need an account to
  run, so a guest no longer sees toggles that can't do anything yet.
- Profile menu cleanup: the redundant Home item is gone, Sign out is now the
  bottom full-width button styled like Sign in, and the account email reads a
  touch larger.

## [0.14.91] - 2026-06-28

### Fixed
- The on-device model is no longer re-downloaded when you sign in or out. It's now
  stored once per Mac (it's a shared, public model), so switching between guest and
  your account never costs another ~1.5 GB download. Existing installs move their
  copy up automatically and reclaim any duplicate.

## [0.14.90] - 2026-06-28

### Changed
- The Welcome screen's right column now shows a proper preview panel
  (Capture-your-screen card + audio scrubber + timeline), styled to match the
  Home card, same heading and spacing, dashed ghost outline, secondary
  Enable-screen-video button. It no longer drops to the bottom of the page.
- Screen video recording is ON by default. It only actually captures video once
  you grant Screen Recording, until then recording stays audio-only with no
  prompt, and the "Capture your screen too" panel is the one-tap way to enable
  it. Turn the setting off and that panel goes away.
- The Capture-your-screen panel stays put when you open the Download chooser
  (it no longer disappears).
- On-device model: while the model finishes preparing after download (the
  one-time Neural-Engine optimization), the status now reads "Preparing model…
  / Optimizing for your Mac" instead of a stuck "Downloading model · 99%". The
  percentage was never wrong, that phase just has no download left to report.

### Fixed
- If the other side of a call can't be recorded over Bluetooth (the headset is in
  call/HFP mode, where macOS gives no capturable system audio), Corder now tells
  you a few seconds in, so you can switch your Mac's output off Bluetooth and
  re-record, instead of only finding out after you stop.
- On-device transcription no longer fails on slower Macs where the first-run
  model compile is unusually long: the compile gets much more headroom and
  rides to completion instead of timing out. (First run can still take several
  minutes; every run after is fast.)
- Recordings made while signed out now follow you into your account when you
  sign in, instead of staying hidden. Signing in merges them with whatever is
  already on your account.
- The "Enable screen video" button is disabled while a recording is in
  progress (screen access can only be granted between sessions).

## [0.14.89] - 2026-06-27

### Changed
- The updater now finishes on a SINGLE Install press: download, install, and
  relaunch happen automatically with no second click (the one-click flow added
  in 0.14.88 is active for updates from 0.14.88 onward).

## [0.14.88] - 2026-06-27

### Changed
- The in-app updater no longer needs a second Install click. Press Install once,
  the download runs, and it then installs and relaunches Corder automatically.

## [0.14.87] - 2026-06-27

### Changed
- Microphone is the first setting in General now.
- The "Never offer to record" app picker flips above the Add button when there
  isn't room below, so its search box and results are no longer cut off at the
  bottom of the settings panel.

## [0.14.86] - 2026-06-27

### Added
- The Welcome screen shows a ghost preview of the session right panel (screen
  video, audio, timeline) so you can see what a recording looks like and enable
  screen video before you start.

### Changed
- The guest recording limit counts only your ACTIVE recordings now. Archiving a
  recording frees a slot (the cap is 5 held at once, not a lifetime count).

## [0.14.85] - 2026-06-27

### Fixed
- Recorded screen video now shows in the in-app preview. The video was
  captured correctly, but it was written as a fragmented QuickTime file the
  embedded player couldn't load, so the video card was hidden and it looked
  like nothing was recorded. New recordings are written faststart so the
  preview plays.

## [0.14.84] - 2026-06-27

### Changed
- Ghost screen-video card: bigger subtitle with tighter leading, the title and
  subtitle cling together with more room before the button, and the video icon
  is a real header-style button that also requests Screen Recording.

### Fixed
- Filtered out Whisper subtitle-watermark hallucinations on near-silent audio:
  "Subtitles by the Amara.org community" (and every language variant, via the
  amaraorg fragment) plus non-speech captions like [Music], [Applause], and ♪
  no longer leak into transcripts.

## [0.14.83] - 2026-06-27

### Changed
- Smaller, tighter subtitle text in the ghost screen-video card, matching the
  profile menu subtitle.

## [0.14.82] - 2026-06-26

### Changed
- The model-compile explanation now shows when you hover the Transcribing /
  Downloading headline itself, instead of needing a separate info icon.

## [0.14.81] - 2026-06-26

### Added
- An info tooltip next to the Transcribing / Downloading headline briefly
  explains why the first run can take a while (a one-time on-device model
  compile for the Neural Engine; fast afterwards).

## [0.14.80] - 2026-06-26

### Changed
- The "Catch the start of calls" toggle in Settings is admin-only now. Regular
  users keep the default behaviour (it stays on) but no longer see the toggle.

## [0.14.79] - 2026-06-26

### Fixed
- The "Enable screen video" button in the ghost-video card is no longer
  oversized (it was stretching to fill the whole card).
- Granting Screen Recording no longer opens System Settings twice. The first
  time shows only the macOS prompt; afterwards the button goes straight to
  Settings.
- The ghost-video card now clears as soon as Screen Recording is granted and
  you return to Corder (it re-checks on window focus) instead of lingering.

### Changed
- The "Start a new recording" button has a red record dot now, matching the
  menu-bar Start button.

## [0.14.78] - 2026-06-26

### Added
- When Screen Recording is not granted, the recording panel shows a "ghost"
  screen-video card that pitches enabling screen video, with a button that
  starts the macOS Screen Recording grant (and turns the setting on). Video
  capture stays unavailable until you allow it; audio recording works without
  it.

## [0.14.77] - 2026-06-26

### Fixed
- Downloading audio (or video) no longer takes over the whole window with a
  media player you can't exit. Exports always save as a file now, instead of
  being rendered inline by the web view.

### Changed
- The "Everything as one archive" download option is hidden when there is only
  one thing to save (a zip of a single file just duplicated that option).

## [0.14.76] - 2026-06-26

### Fixed
- Recording on Bluetooth no longer pops the macOS Screen Recording prompt. The
  default audio-only recording needs only Microphone; the (silent) Bluetooth
  screen-capture backup is skipped unless Screen Recording is already granted,
  so a fresh user is not pushed into a permission that requires a restart.
- On-device transcription no longer fails with a timeout during the first model
  compile on a slow Mac. It now waits for the background compile to finish and
  caches it (later transcripts load fast) instead of giving up and marking the
  meeting failed.

### Added
- A "Start a new recording" button appears while the model is downloading, so
  you can keep recording without waiting for it to finish.

### Changed
- Profile menu: the green Sign in button moved to the bottom, below a separator
  under Get help and Check for updates, and its corners are squarer.
- The Download button is disabled when there is nothing to export (a failed or
  empty meeting), instead of showing a live green button.

## [0.14.75] - 2026-06-26

### Removed
- The "Allow Corder access" permission wizard is gone. A fresh install now
  opens straight into the Library and is fully usable with nothing granted;
  Microphone and Screen Recording are requested on demand, at the moment you
  record (and Screen Recording only when video capture is on). Previously a
  nothing-granted Mac was blocked behind the wizard on launch.

## [0.14.74] - 2026-06-26

### Fixed
- The transcribing timer no longer shows a wildly inflated elapsed time (for
  example 84:15 on a 23-second clip) after an app update or a retry. It now
  counts from the current transcription attempt, not the first-ever one, so a
  re-queued or model-re-downloading meeting starts the timer at 00:00.

## [0.14.73] - 2026-06-26

### Removed
- The global record shortcut is gone entirely. Recording starts and stops
  from the menu-bar popover and the in-app button only; there is no keyboard
  shortcut anymore and the Shortcut row in Settings was removed.

### Added
- The Library window now has a minimum size (920 x 600) so it can no longer be
  resized small enough for the sidebar, transcript, and right panel to overlap
  into an unusable layout.

### Fixed
- The sign-in card no longer clips on a short window; if it's taller than the
  window it scrolls instead of cutting off the bottom.

## [0.14.72] - 2026-06-26

### Fixed
- On-device transcription now self-heals when the local model is incomplete.
  A corrupt or partially-downloaded model (an unreadable weights file) used to
  fail the whole recording; now the app detects it, re-downloads the model
  clean, and transcribes, instead of landing the meeting in "failed".

### Changed
- Profile menu polish: the green Sign in button has slightly rounder corners,
  and the Get help / Check for updates group gets a little more breathing room
  above and below.

## [0.14.71] - 2026-06-26

### Fixed
- The menu-bar popover no longer shows a "Cannot record yet" gate when you
  are signed out. You can record straight away, with no sign-in required (the
  only limit without an account is 5 recordings held at once).

## [0.14.70] - 2026-06-26

### Changed
- The Sign in entry in the profile menu is now a green button, like Start
  recording, sized to fit the dropdown.

## [0.14.69] - 2026-06-26

### Fixed
- The Home item in the profile menu now reads "Welcome", matching the home
  screen title.
- Tightened the line spacing of the signed-out profile menu subtitle so the
  wrapped text reads as a snug two lines instead of a loose third line.

## [0.14.68] - 2026-06-26

### Changed
- On-device transcription uses a single model now, Whisper Turbo. The model
  chooser is gone from the home screen, which simply shows Start recording.
- The home screen is titled "Welcome".

### Removed
- The "Delete account" action was removed from Settings.

### Fixed
- Trimmed the dead empty space below the last card in Settings (both the
  General and Advanced tabs).

## [0.14.67] - 2026-06-26

### Changed
- In the sign-in card, the link that switches between Sign in and Sign up
  now sits below the buttons instead of in the header, for a cleaner top.

## [0.14.66] - 2026-06-25

### Added
- A "N left" counter in the header for signed-out users. Without an account
  you can keep up to 5 recordings at once; the counter shows how many slots
  remain. Press Start at the limit and Corder invites you to sign in, which
  removes the limit. Deleting a recording frees a slot. Click the counter to
  sign in any time.

### Changed
- The global record shortcut is now unassigned by default, so a fresh install
  has no hotkey to trigger by accident or clash with another app. Set your own
  in Settings, and a Clear button removes it whenever you want.

## [0.14.65] - 2026-06-25

### Changed
- Corder now opens straight to your library. There is no upfront wall of
  permission requests and no forced sign-in. You can browse, play back, and
  use the app fully while signed out, with nothing granted yet.
- Permissions are asked only when you actually start a recording, and only
  the ones that recording needs. Audio recordings need no Screen Recording
  permission at all, so you can hit Start and capture audio the moment you
  open Corder.
- If you turn on screen video, Corder asks for Screen Recording with a clear
  prompt that opens the right Settings pane and reminds you to reopen Corder
  so the change takes effect. You can also choose "Record audio only" to
  start right away without it.
- Sign in now lives in a card inside the Corder window (the same look as the
  update card) instead of a separate window. Signing in stays optional, and
  you can switch between Sign in and Sign up with one tap.

### Fixed
- The sign-in window no longer appears stretched, and the profile avatar
  reflects your status (it stays neutral while you are signed out).

## [0.14.64] - 2026-06-25

### Fixed
- Long recordings no longer make the whole Mac lag or run hot. The disk
  writes that happen during capture were moved off the main thread, and a
  redundant system-audio tap is now dropped when you are not on Bluetooth,
  so the machine stays responsive through a long session.
- The floating recording equalizer animates smoothly and fills up
  properly now, even from a quiet microphone.
- Transcripts no longer invent a line attributed to you over a stretch
  where your microphone was actually silent.

## [0.14.63] - 2026-06-25

### Fixed
- Far-end (other speaker) audio could appear shifted earlier in a
  recording and overlap your own voice. It happened when the system-audio
  tap started late, for example while a Bluetooth route was switching, so
  the two tracks no longer lined up. Audio tracks are now time-aligned at
  capture, which fixes both playback and the transcript timing.
- The recording equalizer in the floating pill animates smoothly now
  instead of filling in tiny steps.

## [0.14.62] - 2026-06-25

### Fixed
- Installer layout: the app icon, arrow and "Drag to install" caption are
  now centred in the window. On macOS 26 the Finder window keeps a toolbar
  that shrinks the visible area, which had pushed the content low; the
  layout now accounts for it.
- Update notes: the in-app updater shows the "What's New" text again.
  Release notes are generated straight from this changelog for every build,
  so an update is never published with an empty notes panel.

## [0.14.61] - 2026-06-25

### Changed
- Settings cleanup: the dark-mode row is now just "Dark theme"; the
  "Always offer to record" app list was removed (only "Never offer to
  record" remains); and the transcription-language picker is gone, since
  transcription is always Auto-detect.
- Crisper installer: the "Drag to install" caption is now sharp on Retina
  and the icons + arrow are centred in the window.

### Fixed
- The update pill reliably opens the update window now. An update found
  while the Library was closed is re-surfaced when you open the Library or
  click the pill, so the click is never a no-op.

## [0.14.60] - 2026-06-25

### Fixed
- Transcripts no longer show phantom sign-offs like "Спасибо за внимание"
  or "Have a great day" that the speech model invents over silent
  stretches when nobody said them (0.14.58 had briefly let them through).
  A real sentence that genuinely contains one is still kept.

## [0.14.59] - 2026-06-25

### Fixed
- If Corder or your Mac crashes or loses power mid-recording, the saved
  video is now playable up to the last few seconds instead of ending up
  as an unopenable file.
- Hardened the built-in local server so it can't be tricked into reading
  files outside the app.
- Connecting Google Calendar is now safe even when Google sign-in takes a
  long time: a slow consent flow can no longer attach a different account.

## [0.14.58] - 2026-06-25

### Fixed
- The floating recording pill no longer slowly leaks memory and power
  when you move between Spaces or apps during a long recording.
- A genuine meeting sign-off ("Спасибо за внимание", "Have a great day")
  is no longer mistaken for a subtitle artefact and dropped from the
  transcript.
- Pinning or renaming a meeting while it is still transcribing no longer
  gets undone when transcription finishes.
- Fixed a rare crash when several interrupted recordings resume at once
  after a restart (on-device transcription).
- Hardened the built-in local server against cross-site requests.

## [0.14.57] - 2026-06-25

### Changed
- Corder is now English-only. The interface-language switcher has been
  removed. Transcription still understands every language and stays in
  the original; only the app's own UI is fixed to English.
- New "Drag to install" installer window, with the soft Corder blobs.
- The floating recording pill runs at a lower frame rate, so it costs
  less while you record and while it sits idle.

### Fixed
- Calls with three or more people no longer collapse everyone but you
  into a single "other" voice. Corder now estimates the real number of
  speakers instead of assuming one.
- The "Transcription error. Send a report." notice stays put until you
  send the report or close it, instead of vanishing on a timer.

## [0.14.56] - 2026-06-25

### Changed
- Recording without screen video now uses much less power. The app was capturing the whole screen even when video was off (just to throw the frames away), which was the real reason recording heated the Mac, far more than the video encoder. Audio-only recording now skips that entirely on most setups.

### Fixed
- Unplugging or switching headphones right as a recording starts no longer fails the recording with a coreaudio error, it now retries and recovers.

## [0.14.55] - 2026-06-25

### Changed
- Screen recording now puts far less load on your Mac. The heat came from the screen compositor doing a color conversion on every captured frame, not from the encoder, recording now captures in the display's native format and encodes with H.264, cutting the recording-time compositor load by roughly two thirds (on par with other recorders). Screen video is also capped at 1080p so a 4K/5K display doesn't blow up the frame size.

## [0.14.54] - 2026-06-24

### Fixed
- Chapters no longer show a duplicate first entry at 0:00 with the same title.
- Chinese and Japanese meeting titles are no longer dropped (the auto-title now accepts space-less scripts).
- Connecting Google Calendar can no longer change which account you're signed in to, if the browser lands on a different account, the original sign-in is restored.
- Hardened a few internal edges (segment edits are meeting-scoped, a token endpoint can't hang a worker, no duplicate sign-in taps).

## [0.14.53] - 2026-06-24

### Fixed
- Re-generating a transcript from cache no longer counts toward your monthly usage or moves an older meeting into the current month.
- On Intel Macs, hitting the monthly cloud limit now shows an upgrade message instead of quietly continuing.
- The update dialog's buttons are now translated.

## [0.14.52] - 2026-06-24

### Changed
- Switching between the Turbo and Small on-device models now always re-transcribes with the model you picked (it could previously reuse the other model's result).
- On long meetings the app stays responsive while a transcript is being prepared (heavy audio analysis moved off the UI thread).
- On Macs with 8 GB of memory the on-device model now loads straight on the GPU path, avoiding a memory spike.

### Fixed
- The Library window now recovers on its own if its web view crashes, instead of going blank until restart.
- Transcripts are less likely to drop a real sentence that happens to contain a common closing phrase.

## [0.14.51] - 2026-06-24

### Fixed
- Fixed a crash that could take down the app while transcribing very short recordings (an echo-suppression edge case on the default two-track path).
- The Upgrade prompt for Summary and Chapters now actually appears for plans that don't include them, instead of a generic "didn't work" error.
- On-device transcription on a slower Mac no longer hangs while the model is still being prepared in the background; it falls back to the fast path and recovers automatically.
- "Catch the start of calls" no longer leaves audio capture running across sleep or fast user-switching (no more stuck microphone indicator).
- A meeting that keeps failing to transcribe no longer retries forever.

## [0.14.50] - 2026-06-23

### Changed
- On-device transcription is fast again. The model now runs on the Neural Engine (about 2× faster decode, and once it's prepared it loads in ~2.5s instead of ~50s). The one-time model preparation happens up-front when you download the model; on machines where it would take too long, transcription quietly falls back to the GPU path so it never hangs or waits.
- On-device model picker is now just Whisper Turbo and Whisper Small. The smaller Base/Tiny models were dropped, they aren't accurate enough on real, noisy, multi-speaker meetings, and Small covers the lightweight case.

## [0.14.49] - 2026-06-23

### Fixed
- On-device (free) transcription no longer hangs while loading the model. The audio model was being compiled for the Neural Engine, whose first-time compile of the large model is pathologically slow on Apple Silicon (minutes, sometimes an outright hang). It now compiles on the GPU instead, which is fast and reliable for an identical transcript. The model-loading step also shows progress now instead of a frozen button.

## [0.14.48] - 2026-06-23

### Fixed
- On-device (free) transcription could get stuck on "transcribing" forever. The model's tokenizer is hosted separately from the model files and was being fetched at load time with no timeout, a stalled fetch wedged the whole load (the model was already on disk, so no progress showed). The tokenizer is now staged up-front under the "Downloading model" progress with a hard timeout, so the load can no longer hang on the network.
- The "Downloading model" button no longer cancels the download when clicked, it stays inert while the model fetches and only re-arms as "Stop" once transcription actually starts.

## [0.14.47] - 2026-06-23

### Changed
- Timeline percentages are now honest: each speaker's share is measured against the whole session, so silent stretches show as the missing remainder and the speakers no longer add up to a forced 100%.

### Fixed
- The "Update available" pill always opens the update dialog when clicked. It could previously do nothing (silent no-op) if an update had already been checked.
- A transcription can no longer get stuck forever. A wedged transcription (for example a stalled on-device model download) now fails after a watchdog timeout instead of showing "transcribing" indefinitely, and the wait for an in-progress model download is bounded.

## [0.14.46] - 2026-06-23

### Changed
- While the on-device model is downloading on first run, the Stop button is now temporarily replaced (same size) by a "Downloading model · X%" progress button, then reverts to "Stop transcription" once the model is ready. This makes the wait clear for everyone, including normal users who have no model picker.

### Removed
- The cloud upsell card under the transcription banner is hidden for now (paid plans are not offered yet).

## [0.14.45] - 2026-06-23

### Added
- On a fresh install the first transcription shows a clear "Downloading model" state with progress while the on-device model fetches (~1.5 GB), then switches to the normal transcription progress. Previously this looked like a frozen spinner for minutes.

### Fixed
- Meetings failed to sync to the cloud while in the silent pre-roll state (a database constraint rejected the row); the pre-roll status now syncs correctly.

## [0.14.44] - 2026-06-23

### Changed
- Internal cleanup and stability. No user-facing changes since 0.14.43 (removed the old recording-blob code now that the spectrum equalizer has replaced it).

## [0.14.43] - 2026-06-23

### Changed
- The floating recording indicator is now a real-time frequency-spectrum equalizer (FFT of the live audio, per-band auto-levelling) instead of the blob. Each bar is a genuine frequency band, so it reacts to your actual voice. The indicator lives only in the floating pill (when Corder is minimised); there is no recording blob inside the window anymore.
- Dark mode is now a simple on/off switch ("Enable dark theme") instead of a Light/Dark picker.
- "Catch the start of calls" is on by default (the pre-roll buffer is silent and discarded if you decline), and its description is a single line.

### Removed
- The Statistics settings block.
- The transcription-model picker is hidden for non-admins (everyone transcribes through Groq cloud or the on-device model; there is nothing to choose).

## [0.14.42] - 2026-06-23

### Added
- Speaker-bleed echo suppression. When you record on speakers (no headphones), the other person's voice used to leak into your mic and get transcribed as if you said it, sometimes even translated into your language. Corder now subtracts the far-end from your mic track before transcription, so each speaker stays on their own side. Validated on a real recording: the far end no longer contaminates your turns.
- Download now offers "Video + audio" (one file with sound) and a compact "Audio" (AAC .m4a), the old silent video-only download is gone. Audio downloads are ~10× smaller.

### Changed
- The Stop-transcription progress bar now shows REAL progress for cloud (Groq) transcription, advancing as each chunk finishes (it already did for the on-device model).
- Recording blob: a clean centred size-pulse that kicks to the beat of incoming sound.
- Screen video recording is lighter, half resolution and 10 fps (down from full-res/15 fps), cutting CPU and file size with no real quality loss for a meeting.
- Cloud transcription is locked to Groq Whisper for everyone (cheapest at equal quality); other cloud models are no longer used.
- Chapters now have dividers between them.

### Fixed
- Bug reports now capture the full transcription/capture log across recent sessions (not just the last few startup lines), and the report button is always available, so transcript issues can actually be diagnosed.

## [0.14.41] - 2026-06-23

### Changed
- The Stop-transcription progress bar is now an honest "working" animation instead of a fake percentage. It no longer animates backwards when a re-transcribe starts, and no longer pretends to be half-done when the work is actually finished. (There is no true per-chunk progress signal from the transcriber, so showing a real percentage would be misleading.)

## [0.14.40] - 2026-06-22

### Fixed
- Timeline is accurate now. When the two audio tracks bleed into each other, each speaker was placed across almost the whole recording (one solid bar, overlapping ~50% of the time). Each speaker is now kept only where their own track is the louder one, so the bars show real segments with gaps and the talk split is honest. Measured on a real call: overlap dropped from 50% to 10%.

## [0.14.39] - 2026-06-22

### Fixed
- Timeline speaker percentages now show share of talking (they sum to 100%) instead of share of the whole recording, which could read past 100% on calls where both tracks overlap.

## [0.14.38] - 2026-06-22

### Changed
- Anonymous reliability diagnostics are now on by default (still opt-out in Settings). They measure how often the other side is lost on Bluetooth, so it can be fixed. Never include recordings, transcripts, or audio. Privacy copy updated to match.

## [0.14.37] - 2026-06-22

### Fixed
- The other person is captured more reliably on Bluetooth. Diagnosed from logs: the system-audio tap sometimes started but delivered zero audio when Bluetooth was switching modes at that instant. It now detects "no audio after start" and rebuilds itself automatically (up to a few attempts), which recovers the far end in that case.

## [0.14.36] - 2026-06-22

### Fixed
- Reverted a change that made the other person MORE likely to be missed on Bluetooth. The system-audio tap (which does capture the far end when it can) now always runs. On a Bluetooth headset call macOS may still route the audio where it can't be captured, for a guaranteed full transcript, use built-in speakers or wired output. When the far end is missed on Bluetooth you now get a clear in-app notice.

## [0.14.35] - 2026-06-22

### Fixed
- Sign-in window no longer flies off-screen when you move the cursor over a field. The window is now a fixed size.

## [0.14.34] - 2026-06-22

### Fixed
- No more Dashboard flash on launch, the app goes straight to your latest recording. The start screen only shows when the library is empty.

## [0.14.33] - 2026-06-20

### Fixed
- The other person is now captured on Bluetooth output. The system-audio backup was recording silence whenever a recording used Bluetooth (AirPods etc.); now the far end is saved so it transcribes.

### Changed
- Recording blob tentacles are calmer: fewer, longer, and they grow out smoothly instead of popping.

## [0.14.32] - 2026-06-20

### Changed
- Recording blob reworked again: the body stays perfectly still and no longer spins. Sound makes thin tentacles lunge out at fixed spots (sharp out, slow back), like a symbiote, exactly in time with your voice.
- Removed "API access" from Settings.

### Fixed
- Removed the "Dashboard" breadcrumb that could still navigate back to the now-hidden start screen.

## [0.14.31] - 2026-06-20

### Fixed
- Removed the "Dashboard" breadcrumb that could still navigate back to the now-hidden start screen.

## [0.14.30] - 2026-06-20

### Changed
- The recording blob now clearly shows it's capturing your voice: it stays completely still in silence, pulses with each sound, and its edges stretch out sharply then ease back. No more constant spinning and morphing.

## [0.14.29] - 2026-06-20

### Changed
- The Dashboard is no longer shown once you have recordings, the app opens your most recent session instead. The start screen only appears on a brand-new, empty library.
- Settings panel is now the same width on every screen, and dragging its edge resizes it everywhere.
- The transcription model picker moved into Settings → Advanced (top).
- Settings → General: Language is now at the top; the theme row reads "Change theme".

## [0.14.28] - 2026-06-19

### Changed
- Transcript search now works like Find (cmd+F): it scrolls to each match with prev/next arrows and a match count, instead of hiding everything else.
- Screen video recording is now OFF by default (it could make the machine lag). Turning it on shows a quick "may affect performance" note.

### Fixed
- Speaker timeline no longer shows one speaker at ~100%: every speaker's turns are now duration-capped to their text, so the bars reflect who actually spoke (re-transcribe an old meeting to refresh it).

## [0.14.27] - 2026-06-19

### Fixed
- Dashboard: no empty right column or divider anymore, and opening Settings slides its panel in without shifting the content. The Settings panel width is still resizable.

## [0.14.26] - 2026-06-19

### Changed
- Reverted the hover-only scrollbars (they flickered) back to always visible, and restored resizing the Settings panel width.

## [0.14.25] - 2026-06-19

### Fixed
- The Dashboard no longer shows an empty right column or a stray divider. Opening Settings now slides its panel in without shifting the content.
- Scrollbars stay hidden until you hover the panel (or scroll), instead of a permanent heavy bar.

## [0.14.24] - 2026-06-19

### Changed
- Theme is now just Light or Dark (the "Follow system" option was removed). New installs default to Light.

## [0.14.23] - 2026-06-19

### Changed
- Faster, lighter cloud transcription on Pro and Max (same accuracy).

### Fixed
- The Dashboard no longer jumps its layout and divider when you open Settings.
- A few more silence hallucinations ("до скорых встреч", "продолжение в следующем видео") are filtered out of transcripts.

## [0.14.22] - 2026-06-18

### Fixed
- The "Update available" pill now shows on every screen at once, not just the Dashboard.

## [0.14.21] - 2026-06-18

### Changed
- Dashboard is cleaner: the session ranking panel was removed. Your recordings live in the sidebar.

## [0.14.20] - 2026-06-18

### Added
- Search in the Archive, with the same header as your recordings list.

### Changed
- Upgrade prompts now open the pricing page on the website.
- The calendar connection is hidden for now while it's being polished.

### Fixed
- Your avatar now stays the same on every screen.
- Clicking the empty space in the header no longer jumps to a random recording.
- Free accounts transcribe reliably again.
- Faster transcript highlighting during playback and a quicker recordings list.

## [0.14.18] - 2026-06-15

### Added
- "Catch the start of calls" (Settings → Advanced, off by default): when a
  call is detected, Corder can quietly buffer it from the start so
  accepting the record offer keeps the beginning. Declining discards it.

### Fixed
- The menu-bar popover now reliably closes when you click outside it.

## [0.14.17] - 2026-06-15

### Fixed
- The "Update available" button now shows immediately on every screen
  once an update is found, instead of disappearing and reappearing after
  a delay when you switch pages.

## [0.14.16] - 2026-06-15

### Changed
- Summary and Chapters now work on the free plan.
- The "Send a report" link in an AI error card now confirms with a toast
  the moment you click it.

## [0.14.15] - 2026-06-15

### Fixed
- A re-transcribe that is interrupted, cancelled, or fails no longer
  wipes your existing transcript. The meeting still shows as failed, but
  the previous result stays readable instead of going blank.
- Removed the green glow ring that pulsed after clicking the update pill.

## [0.14.14] - 2026-06-15

### Added
- An in-app upgrade screen with the Pro and Max plans, opened from the
  Upgrade prompt.

### Changed
- Statistics is now an optional setting and the dashboard stays cleaner
  by default.
- Summary and Chapters show an upgrade option instead of an error when
  they are not on your plan.

### Fixed
- Cleaned up stray characters in transcripts and tidied a few labels.

## [0.14.12] - 2026-06-14

### Changed
- Update dialog: the Install button stays still until you click it, then
  shows a centered loader (and a real download bar only when there is
  something to download), then relaunches.

## [0.14.11] - 2026-06-14

### Changed
- The update dialog no longer animates a progress bar before you click.
  At rest it just shows "Install"; clicking it shows a centered loader,
  plus a real download progress bar only when an actual download is
  needed, then installs and relaunches.

## [0.14.10] - 2026-06-14

### Fixed
- The in-app updater installs and relaunches on its own, with a progress
  fill inside the Install button and no more getting stuck on "Installing…".

## [0.14.9] - 2026-06-14

### Fixed
- The in-app updater installs and relaunches on its own without ever
  getting stuck on "Installing…".

## [0.14.8] - 2026-06-14

### Fixed
- The in-app updater no longer hangs on "Installing…". A second, racing
  termination was wedging Sparkle's install/relaunch handshake; the app
  now hands the install to Sparkle and relaunches on its own.

### Changed
- The update button shows progress inside the button (a left-anchored
  fill, like Stop transcription) and keeps the label "Install" instead
  of swapping to "Installing…". Release notes render as clean plain text.

## [0.14.7] - 2026-06-14

### Changed
- Update dialog polish: the install button keeps a readable label and
  shows progress inside the button instead of freezing on "Installing…",
  and the release notes render as clean plain text.

## [0.14.6] - 2026-06-14

### Changed
- The update button no longer swaps to a frozen "Installing…" label. It
  keeps its action text and grows a progress fill inside the button,
  matching the rest of the app.
- Release notes in the updater render as plain text, dropping the
  duplicated version heading and the stray gap above the notes.

## [0.14.5] - 2026-06-14

### Fixed
- In-app updates now install and relaunch on their own, no more getting
  stuck on "Installing...".

## [0.14.4] - 2026-06-14

### Fixed
- In-app updates now install and relaunch on their own. The updater could
  hang on "Installing..." because the app never quit for Sparkle's
  installer; it now quits so the swap and relaunch complete.

## [0.14.3] - 2026-06-14

### Fixed
- More invented filler lines (English and Ukrainian YouTube-style
  sign-offs like "thanks for watching" or "дякую за перегляд") are
  filtered out of transcripts.

## [0.14.2] - 2026-06-13

### Fixed
- In-app updates now finish on their own. The updater used to get stuck
  on "Installing..." waiting for the app to quit; it now closes and
  relaunches into the new version automatically.
- Update prompts show their release notes again.

## [0.14.1] - 2026-06-13

### Fixed
- Transcripts no longer pick up stray English lines like "Thank you for
  watching" or "I hope you enjoy this video" that the recogniser invented
  over silent stretches. Existing recordings are cleaned up on launch.

## [0.14.0] - 2026-06-10

### Added
- New Upcoming tab on the Dashboard: your calendar meetings, listed
  chronologically with the meeting service logo. Connect your Google
  Calendar to fill it (opt-in, separate from sign-in).
- Edit a transcript line: right-click it and fix the text inline.
- A Terms and Privacy agreement on the sign-in screen.

### Changed
- Your speaking time is attributed far more accurately. When you record
  without headphones, the app no longer counts the room's audio as you
  talking, so your share of the transcript reflects what you actually said.
- Paid upgrades now apply on their own. After you subscribe, Corder
  picks it up within seconds when you return to the app, no restart.

### Fixed
- The video preview is now a consistent fixed size across every
  recording, with no stray width or height jumps.
- The player position resets when you switch between recordings instead
  of carrying over a stale time.
- Searching the transcript no longer errors on punctuation.
- Setting the number of speakers is saved without touching anything else
  on the recording.

## [0.13.37] - 2026-06-08

### Fixed
- A damaged library database now recovers safely on launch in more cases,
  and a schema issue no longer wipes your data or piles up backup files.
- A failed transcription no longer retries forever in the background.
- If your microphone is busy (another app holds it) when a recording
  starts, Corder now stops cleanly instead of leaving the recording
  indicator stuck on.
- Your interface language really persists now for every language.
- The Chapters highlight no longer lights up multiple rows.
- Dismissing an upsell while transcribing no longer reverts a setting you
  just changed.

### Changed
- Only one copy of Corder runs at a time, a relaunch or update reaps the
  old one (no two copies fighting over the same data).

## [0.13.36] - 2026-06-08

### Fixed
- Closed a recording-start race that could leak a capture or, after a
  sleep mid-start, leave the privacy indicator stuck on.
- Transcriptions no longer fail on a transient server blip (cloud
  cold-start), they retry automatically.
- A relaunch (after sign-in / account change) no longer briefly runs two
  copies racing for the same port and database.
- Your interface language now persists across restarts for every
  language, not just English and Russian.

### Changed
- Internal hardening from a full security + correctness audit (provider
  rate-limiter, server-side endpoint allowlisting, safer URL handling).

## [0.13.35] - 2026-06-08

### Fixed
- A rare launch failure where a damaged library database could stop the
  app from opening, Corder now recovers and starts instead of crashing.
- Closed a local-network exposure: the app's internal server now listens
  on localhost only, never the LAN.
- Prevented a cache mix-up that could, in rare cases, show one meeting's
  transcript on another.
- Stopped a retry loop that could re-run a failed transcription
  repeatedly when the connection flapped.
- After a mid-recording network drop, a chunk finished on-device no longer
  sticks, the cloud re-does it once you're back online.

### Changed
- The offline transcription fallback now uses a lighter model so it won't
  bog down lower-RAM Macs.

## [0.13.34] - 2026-06-08

### Changed
- Failed transcriptions now retry automatically on the next launch
  (bounded to 3 attempts), a network blip or an interrupted run
  recovers on its own, no manual Re-transcribe.
- Recordings now always stay on your Mac: the legacy Dropbox cloud
  backup is off (it was failing on full accounts); local copies are
  never deleted.

## [0.13.33] - 2026-06-07

### Added
- **Transcription language** setting, pin the spoken language so Whisper
  no longer mis-detects Russian as Ukrainian. Auto-detect stays default.
- **Launch at login**, open Corder automatically when your Mac starts.
- **Chapters** progress: the active chapter's timecode fills as it plays,
  with a green active highlight, and the whole row is clickable.
- Transcript progress bar on the **Stop** button so a long transcribe
  reads as moving, not frozen.
- **Resilient transcription**: if the connection drops mid-run, each
  chunk finishes on the on-device model and returns to the cloud when
  it's back; an interrupted run resumes from the chunks it already did.

### Changed
- **Download** is its own tab, opening it hides the video + timeline.
- Recording video previews now fill the frame uniformly (no random sizes).
- Softer recording-blob pulse that reacts to every sound.

### Fixed
- On-device Whisper failing to start with a missing `tokenizer.json`.
- Chapter timestamps all showing 0:00.
- Video kept playing after leaving fullscreen, now pauses.

## [0.13.31] - 2026-06-01

### Changed
- **Sparkle update modal moved into WebView.** SwiftUI overlays through child NSWindows fought macOS Sequoia for the full-viewport coverage we wanted, re-implemented as a React component (`UpdateModal`) inside the Library. `position: fixed; inset: 0` guarantees it covers the whole window, inherits theme automatically, and the 3D cursor-tilt + radial sheen feel like the marketing-site hero cards. Click outside the card = Later.
- **Bug-report button is event-gated.** `SubmitLogsButton` polls `/api/has-bug-events` (filters log lines by error/fail/crash/HTTP-4xx-5xx regex); button stays hidden until something actually breaks. Submitted logs now ship only the matching lines + 2 lines of context, no more 95 %-noise emails.

## [0.13.30] - 2026-06-01

### Changed
- **News item supports a secondary action.** New `cta_action` /
  `secondary_label` / `secondary_action` fields on `NewsItem`, values
  `open_url` / `open_settings` / `dismiss`. The first live use is the
  telemetry consent prompt: primary `Got it` → dismiss, secondary
  `Settings` → opens Settings → General where the toggle can be
  flipped off.
- **`docs/SECURITY.md` rewritten** for the post-0.13.29 architecture.
  Threat model now reflects the Worker-only secret model: no provider
  keys on user disk, OpenAI / Gemini live exclusively as Cloudflare
  Worker secrets.

## [0.13.29] - 2026-06-01

### Added
- **News marquee** in the Stats column, full-width edge-to-edge running bar with shimmer. Tap anywhere on the bar to expand into the full news card; × on the right edge dismisses the item forever (until a new id ships from the Worker `/news` feed).
- **macOS push-notification on new news**, `NewsPoller` (Swift) polls `/news` every 30 min, posts a `UNUserNotificationCenter` banner the first time it sees an unseen id; tapping the banner opens the item's CTA in the browser. First-launch seeds the set so retroactive announcements don't spam.
- **Notifications card in the Welcome wizard**, third tile next to Microphone + Screen Recording, marked `Optional` (Continue is not gated on it). Opens the System Settings → Notifications pane when previously denied.
- **Download is now inline** on the Recording panel, clicking the Download icon on the audio scrubber slides a Download block in between the player and the Timeline (no more full-tab swap). The icon turns into a filled active-state chip while the block is open.

### Changed
- **Local provider keys removed from disk.** `~/.config/corder/openai_key` and `gemini_key` are no longer read. All cloud transcription / titles / summaries / chapters go through the Cloudflare Worker (`corder-api.empqwork.workers.dev`) with the user's Supabase JWT; the Worker holds the only OpenAI / Gemini secrets. No more API-secret on user disk, no more "Corder shipped requests with the wrong account" surprises.
- **Notification action** now carries an optional URL payload so a tapped banner can open a CTA link via `NSWorkspace.shared.open` (used by the news poller).

### Fixed
- **× in the news bar permanently dismisses** the item (event-bubble guard via `pointerdown` + preventDefault). **×** in the expanded news card now just **collapses** back to the bar, only the **Skip** button kills the item for good.
- **Check for Updates** with no update available now surfaces a confirmation modal instead of silently ack'ing, the menu item no longer looks broken on the latest build.

## [0.13.28] - 2026-05-31

### Changed
- **News banner now collapses into a glossy green "New" pill** by default. Tap to expand into the full card (title + body + CTA). Expanded card carries a Skip button alongside the ×, both permanently dismiss the news item.
- **Tester survey page redesigned** to match the OAuth callback look, `#161616` dot-grid, SF / Inter sans-serif, accent-green check. The Worker `/news` feed now points at the GH-Pages mirror (`halinskiy.github.io/3mpq-studio/#/corder-survey`).

## [0.13.27] - 2026-05-31

### Added
- **News banner on the Dashboard**, outline card pinned above "Ready when you are." that surfaces in-app announcements (survey invites, release call-outs) without a new build. Dismissible × kills it forever in localStorage. First item ships with the tester survey.
- **Custom Sparkle update window**, replaces Sparkle's default sheet with a Corder-branded modal (3D spring entrance, animated star backdrop streaming toward centre, single big "Update" CTA → "Downloading…" → "Install and relaunch"). Release notes collapsed by default, expand via "Show details".
- **Theme picker in General Settings**, same `.hk-block` shell as Microphone, three-option dropdown (Follow system / Light / Dark). The view-transition radial wipe still fires; origin is the trigger pill's centre. "Follow system" auto-switches when macOS appearance changes.
- **Tier-switch dropdown** in the test Upgrade block, pick Pro or Max, the Upgrade button uses your selection. Downgrade has only one destination so the dropdown hides on paid tiers.
- **Profile-name inline rename**, click your name in the popover header to edit it. Persists via `/api/settings` (`user_name`) and is auto-substituted wherever a transcript / Timeline used to read "you" or "I".

### Changed
- **Upgrade block copy** simplified: "Upgrade" / "Downgrade" headlines, "Pro Features" / "Max Features" / "Free Features" sublines.
- **Tab-strip back-chips removed**, General / Advanced no longer carry a `<` glyph; the chip is the click target.
- **Tier flip spinner** holds for at least 2.5 s so the avatar / picker have time to repaint before the loading state disappears.
- **Rating-prompt threshold** lowered to 1 ready transcript (was 3) so feedback prompts show up sooner.
- **Gemini Flash removed from the model picker.** Whisper Cloud is the single cloud option, gated on Pro/Max. Free sees only local models.
- **Provider override clears on EVERY Free ↔ Paid transition** (not just on upgrade) so a downgraded user doesn't stay pinned to Whisper Cloud the Worker will 403.

### Fixed
- **White-screen on Library load** caused by Rules-of-Hooks violation in SpeakerTimeline (`useState` after early return). Hooks now run before any conditional return.
- **WhisperPrefetchPill crash** when `cloudChoices` was empty for Free, `cloudChoices[0]!.value` blew up. Falls back to the first local variant.
- **OAuth callback port rotation**, `LocalServer` now persists the last successful port and tries to re-bind it on launch so Google's redirect doesn't end up on a dead port.
- **Menu-bar popover used to show the signed-in surface for a signed-out user**, `locked` now also checks `currentUser != nil` from Supabase.
- **`SupabaseTierSync`** treats absent `app_metadata.tier` as Free (instead of "keep local") so server-side downgrades reflect immediately.
- **Settings persist across Dashboard ↔ Meeting flips**, opening Settings on Dashboard and clicking a session no longer closes it.

## [0.13.26] - 2026-05-31

### Added
- **Chapters tab** now renders 1:1 with Summary, h3-sized timestamp pill at the top of each chapter (hover only on the pill, click jumps to that moment), body title below as a paragraph, hairline divider between chapters. On-demand "Generate chapters" / "Regenerate" buttons hit a new `POST /api/meetings/:id/chapters` endpoint that runs `GeminiChapters` and caches the result.
- **Theme toggle moved into General Settings** as a real switch row (label + desc + switch, same shell as System notifications). The Moon icon in the header is gone, clicking the switch keeps the view-transition wipe whose origin is your click.
- **Profile-popover inline rename**, click the name in the popover head, edit, Enter to save. Persisted via `/api/settings` (`user_name`). Future transcribes write your real name into the user-speaker row, and existing transcripts/Timeline auto-substitute it wherever `custom_name` was "you" / "I".
- **Test-mode Upgrade / Downgrade block** at the bottom of General Settings, flips `app_metadata.tier=max ↔ free` via a Worker endpoint that calls Supabase admin. Refreshes the local session so the tier shows up immediately. Interim while billing isn't wired.
- **Download page redesign**, single bordered card matching the Timeline-card geometry (margin/border/radius), label + desc on top, format dropdown, accent Download CTA. The tab strip shows `← Download` as a back-chip (same family as `← General Settings`).

### Changed
- **Gemini Flash removed from the transcription-model picker.** Whisper Cloud is the single cloud option (Pro/Max default); Free defaults to local Whisper. A legacy `gemini` override in UserDefaults is coerced back to the tier default.
- **Sessions on dark theme**, text inside the active session in the sidebar now renders white on the accent-green fill (was muted grey on green, unreadable).
- **Breadcrumb in the header updates instantly** on session switch. Previously the old meeting's title lingered for the few hundred ms it took to fetch the new detail; now the cached sidebar title fills in immediately.
- **Active-state outline** on Settings / Archive header buttons is now a translucent 2-px accent ring around the filled green tile, plus filled-glyph swaps (Heroicons Solid) instead of stroked outlines.
- **Toast Undo dismisses the toast immediately.** Previously the countdown kept ticking after the user clicked Undo.
- **Submit-a-bug-report icon disappears the instant you click it**, through the 10-sec undo window AND the full 60-min cooldown after a send.

### Fixed
- **Welcome wizard re-opens** on launch when mic OR screen-recording permission has been revoked (or `tccutil reset`'d). Sticky permission flags clear so the wizard re-shows the permission step instead of jumping past it to sign-in.
- **Library no longer pops over the Welcome wizard** during the session-restore Task, `LibraryWindow.show` now runs the same live TCC check and hands off to Welcome if permissions are missing.
- **Whisper Cloud 403 (tier required)** correctly identified as a Free-tier user; flip tier via the new Upgrade block (or upstream billing) to gain access.

## [0.13.25] - 2026-05-31

### Fixed
- **App icon depth**, the squircle plate had no outer margin, so on dark Dock backgrounds it read as a flat sticker without shadow. Rebuilt the iconset against the Apple Icon Template (824 px squircle on a 1024 canvas, 100 px outer margin) and baked a soft drop-shadow into the alpha. Looks like a real macOS app on every theme now.

## [0.13.24] - 2026-05-31

### Fixed
- **App icon** had a transparent background, so on macOS < 26 the Dock / Finder / DMG installer rendered only the two black capsule glyphs without the white squircle plate. Regenerated the iconset from the canonical brand SVG (white 22.4 %-rx squircle + black capsules), looks identical on every macOS now.
- **Installer DMG is now signed + notarized + stapled** as a container, not just the `.app` inside it. The 0.13.23 DMG itself was unsigned, so Gatekeeper blocked it with "Move to Trash" on a fresh download. Updates via Sparkle were unaffected.

### Changed
- **Body text colour** nudged from `#0E0E0D` to `#212121` for a softer, less surgical black against white panels.
- **Profile avatar outline** is now a circle stroke drawn on top of the glyph, so the half-moon cut-out and diagonal bar variants no longer break the ring.

## [0.13.23] - 2026-05-31

### Changed
- **Help-improve-Corder telemetry** is now **ON by default during the test period** so we get real-world signal on transcription failures we can't reproduce locally. Toggle still in Settings, flip it off and nothing leaves your Mac. Will revert to default-off before paid plans ship.

## [0.13.22] - 2026-05-31

### Added
- **Help-improve-Corder telemetry** (opt-in, off by default). New toggle in Settings; when on, the app ships a small diagnostic envelope once per 24h with version, macOS version, Mac model, RAM, tier, and aggregate counts (meetings transcribed, ready vs failed, cloud vs local). Email is SHA-256-hashed into an anonymous id before it leaves the Mac; no transcript text, no audio, no raw email. Lands in a Cloudflare D1 database (`corder-telemetry`) the maintainer can query with `wrangler d1 execute`.

## [0.13.21] - 2026-05-31

### Changed
- **Theme switch tooltip** now reads the action ("Dark theme" in light mode, "Light theme" in dark mode), not the abstract "Toggle light/dark theme".

### Fixed
- **Bug-report rate limit**: the Bug icon now refuses to fire more than once per hour. A spammed click surfaces "You can send a new report in ~X min." instead of mailing the maintainer 50 copies of the same log.

## [0.13.20] - 2026-05-31

### Fixed
- **Free avatar background**: the toolbar and popover-header avatars hard-coded a CSS `background: var(--accent)`, which won against the tier-aware SVG fill, so a Free user still saw a green chip with a black glyph instead of the intended transparent + outline treatment. Background removed; the SVG paints its own (accent for Pro/Max, transparent for Free).

## [0.13.19] - 2026-05-31

### Added
- **Failed-transcription toast** in the Library window. When the pipeline can't finish (model load failed, OOM, MIL network read error, etc.), an in-app toast surfaces *why* and what to do, picking a lighter Whisper variant when the cause is the on-device model not fitting. Other failures get the generic "tap Re-transcribe; send a bug report if it persists" hint.

## [0.13.18] - 2026-05-31

### Added
- **Send-a-bug-report with Undo.** Click the Bug icon → toast at the bottom counts down 10 s with an Undo button (same UX as Archive). The log is only sent when the countdown elapses, so an accidental click never leaves the Mac.
- **Auto-RAM-aware default Whisper variant.** Fresh installs on Macs with ≤ 8 GB RAM default to `Base` (~150 MB, ~500 MB RAM at inference) instead of `Turbo` (1.5 GB on disk, ~3 GB RAM → swap-thrashes 8 GB M1s). Picker still lets the user upgrade.
- **Sign-in CTA in the profile popover** when the account is signed out. Previously the popover read as a "logged in" surface even on a fresh install, Sign out was visible, Sign in wasn't.
- **Tier-aware avatar.** Pro / Max gets the canonical accent-green chip with a white glyph; Free gets a transparent surface with a dark glyph and a hairline outline (mirrors the secondary-button treatment).

### Changed
- **Update pill** label is now just "Update available", no version number (the version still shows inside the Sparkle dialog when you click).
- **Update pill detection is more eager.** The `/api/update-status` poll now nudges Sparkle to do a silent background appcast check whenever the React UI hasn't seen a verdict yet, the pill no longer waits up to a day for Sparkle's scheduled check.

## [0.13.17] - 2026-05-31

### Added
- **Chapters tab** (Loom-style) next to Transcript and Summary in every meeting view. Gemini Flash Lite splits the transcript into 3–8 topical chapters with `[mm:ss]` timestamps; clicking a row seeks the audio scrubber. Generated server-side after each successful transcribe when **Auto-chapters** is on (new toggle in Settings, on by default). Routes through the same Worker proxy as transcribe / title / summary so Pro / Max users don't need a local Google API key.

## [0.13.16] - 2026-05-31

### Fixed
- **Whisper Cloud polish (`gpt-4o-mini`) now works for Pro / Max** without a local OpenAI key. `WhisperCleanup` was silently returning unchanged turns whenever the local key file was absent, it now routes through the same Worker proxy (`/transcribe/whisper-cleanup`) with JWT auth and the server-side OpenAI key.

### Changed
- **Cloud audio backup temporarily disabled.** Supabase Storage Free plan rejects single-shot uploads over 50 MB, so every recording's `system.wav` (~80 MB on a 7-min call) was failing 413 each cycle. Recordings stay local-only; the transcript still syncs to Supabase. Will flip back on the moment we migrate to Cloudflare R2 (no per-file cap, ∞ egress, free 10 GB).

## [0.13.15] - 2026-05-31

### Fixed
- **Auto-title and auto-summary now work for Pro / Max** without a local Google API key. Both helpers were checking `GeminiTranscriber.apiKey` and silently returning nil when the file wasn't on disk, they now route through the same Worker proxy as the transcribe path (server-side Google key, JWT auth).

## [0.13.14] - 2026-05-31

### Fixed
- **SupabaseSync `segments_speaker_id_fkey` (Postgres 23503)**, actually fixed this time. The 0.13.8 fix bundled speakers + segments into one ordered task but still resolved speaker UUIDs twice (once for the speakers insert, once for the segments map) via `UUID(uuidString: s.id) ?? UUID()`, which yields a fresh random UUID every call when `s.id` isn't a valid UUID string ("user-1", "other-1" etc.). Speakers landed with random A, segments pointed at random B, FK barfed. Now the speaker insert reads the SAME pre-resolved UUID the segments map uses, so the two sides always agree.

## [0.13.13] - 2026-05-31

### Added
- **Gemini cloud transcription now also works without a local API key.** A second catch-all proxy in the Worker (`/transcribe/gemini-proxy/*`) forwards the full Files-API upload chain + `generateContent` to Google with our server key, gated by `app_metadata.tier`. Pro / Max users can now pick either Whisper Cloud or Gemini Flash and have it just work, no local key files in `~/.config/corder/`.

## [0.13.12] - 2026-05-31

### Added
- **Cloud Whisper now works out of the box for Pro / Max**, Corder no longer ships its own API keys, and Pro / Max users no longer need to drop an OpenAI key into `~/.config/corder/`. The audio goes through `corder-api.empqwork.workers.dev/transcribe/whisper`, the Cloudflare Worker holds the OpenAI key server-side, and `app_metadata.tier` is the gate. Free-tier users transparently fall back to on-device Whisper as before.

## [0.13.11] - 2026-05-31

### Fixed
- **`noKey` failed transcription** when a cloud provider was picked but its API key wasn't on disk. The pipeline now checks for the key file BEFORE the call and silently falls back to on-device Whisper for the run instead of failing the meeting (same code path as the monthly-cap fallback).
- **Rating prompt no longer pesters.** Shows at most ONCE per user, pinned to the first meeting it appeared on, closing the X or sending feedback dismisses it for good. Revisiting that meeting later or opening any other meeting never re-surfaces it. Threshold also bumped back from 1 to 3 ready transcripts so the prompt doesn't appear on a test recording.

## [0.13.10] - 2026-05-31

### Fixed
- App icon stays canonical white on macOS Tahoe (26+) in **dark mode**. Tahoe auto-tints legacy `.icns` icons to near-black on dark backgrounds, we now ship an Asset Catalog with explicit dark + light variants pointing at the same canonical white squircle, so the system uses our copy instead of the auto-tinted one.

## [0.13.9] - 2026-05-31

### Changed
- Monthly usage card hidden for now, re-enabled when paid plans go live and per-tier caps mean something again. The Bug-icon button still ships logs to the maintainer, the model picker still ships under Start; only the usage rollup is gone from the Dashboard for the moment.

### Fixed
- Submit-logs reports now also land as a GitHub Issue in a private maintainer inbox (next to the existing Resend email), so triage isn't bottlenecked on inbox scrolling and long logs aren't lost mid-quote.

## [0.13.8] - 2026-05-31

### Added
- **Send a bug report** button (Bug icon) in the toolbar, left of the theme toggle. One click posts the tail of `/tmp/corder.log` to the maintainer with your email + Corder version + macOS version attached, no Terminal commands required.
- **Remote subscription tier**: at sign-in, Corder reads `app_metadata.tier` from your Supabase user and applies it locally. Pro / Max can now be granted server-side without `defaults write`.
- **Model picker always visible** under the Start button, listing every cloud provider (Gemini Flash / Whisper Cloud) AND every local Whisper size in one chevron pill. Switch with one click; if the local variant isn't on disk yet, the picker flips to a download progress bar.

### Changed
- **Dashboard cold start**: a brand-new install shows only "Ready when you are." + Start + the model picker. Stats and Monthly usage cards reveal themselves after 10 minutes of use, on first relaunch, or when you have at least one recording, and stay revealed forever.
- **Avatar**: one click on the avatar in the profile popover now rolls a fresh random glyph (with a Shuffle hover overlay), instead of opening a 9-cell picker grid.
- Per-tier monthly caps restored, Free 1h / Pro 25h / Max unlimited (the 0.13.6 hard 60-min cap was a test stub).

### Fixed
- **Hard crash on first launch for off-dev testers** ("could not load resource bundle: from /Applications/Corder.app/Corder_Corder.bundle"). SwiftPM's auto-generated `Bundle.module` accessor lives at the .app root, not in `Contents/Resources/`. Routed through our own `Bundle.corderResources` resolver that checks the realistic paths and returns nil instead of fatal-erroring.
- **SupabaseSync `segments_speaker_id_fkey` (Postgres 23503)** on every transcribe. Speakers and segments now upsert in a single ordered task so segments can never land before their referenced speakers.

## [0.13.7] - 2026-05-30

### Changed
- Monthly usage card simplified: drop the progress pills, render `Advanced transcription · 59 min left` and `Local Models · unlimited` as plain `dash-stat-row` lines so the card reads as a continuation of Recordings / Total recorded / This week above.

### Fixed
- Dashboard left column was clipping at the wrong height; OverlayScrollbar thumb could extend up to the window header. Column now pins to `height: 100%` so the thumb tracks the actual visible viewport.
- Stats and Longest columns now share the same 20 px inner padding (Longest was 22 px before).

## [0.13.6] - 2026-05-30

### Added
- **Monthly usage card** on the Dashboard: two progress bars, Advanced transcription (cloud, capped per plan) and Local Models (always unlimited). Bars start full and drain as you consume minutes; the right-hand value shows "X left" or "unlimited".
- **Advanced cap with auto-fallback to on-device Whisper.** When the monthly cloud quota is exhausted, the next recording silently transcribes through the local model, no error, no manual switch. For this release the cap is a flat **60 min for every tier** so the fallback path is testable; tier-specific caps come back with paid plans.
- **Transcribing timer** now reflects backend start time (when the pipeline first flipped to `.transcribing`), not when you opened the meeting view, no more "00:00" every time you switch to a session.

### Changed
- Selecting a meeting then returning to the Dashboard clears the sidebar's highlight (was sticking on the last opened row).
- Rating prompt: email field removed (we use your signed-in email automatically), Skip button removed (close via the X), Send is the single primary CTA, same outlined-card style as every other banner.

### Fixed
- Dashboard left column was clipping the new Usage card off the bottom of the window with no way to scroll. Native scrollbar restored.

## [0.13.5] - 2026-05-30

### Added
- Sign-in step now detects whether the email belongs to an existing account before you submit and swaps the title between **Sign In** and **Sign Up** with a soft squeeze animation. New accounts get a "Confirm password" field that slides in beneath Password, no more silent account creation.
- The Google sign-in success page (the browser tab that says "You're signed in") now has the dot-grid background from 3mpq.studio and both logos are clickable: 3mpq → studio, Corder → getcorder.com.

### Changed
- Welcome-window title for the sign-in step is no longer "Almost there", it reflects the action you're about to take (Sign In or Sign Up).

## [0.13.4] - 2026-05-29

### Added
- "Check for updates" row in the profile menu.
- Whisper model picker on the Dashboard, revealed once you press Start (from any source).

### Changed
- Single source of truth for the transcription model is the Dashboard; the picker is removed from Settings.
- Tighter copy in Settings (API access, Delete account) and the Dashboard subtitle.
- Recordings show a neutral hollow status dot while transcribing instead of a pulsing gold one.

### Fixed
- On-device Whisper now finds its tokenizer correctly on first run (no more "Tokenizer configuration is missing").
- `isModelDownloaded` no longer reports ready while the model is still streaming bytes.

## [0.13.3] - 2026-05-28

### Added
- On-device Whisper model auto-prefetch on first launch, Free-tier default. No more 3-5 min cold-start wait on the first recording.
- Transcription-model picker pinned under the Dashboard "Ready when you are" Start button. The first time the user presses Start it reveals itself and stays revealed forever. Mode 1: progress pill while the model is downloading; mode 2: chevron picker (Turbo / Small / Base / Tiny) once it's on disk. Picking a different size kicks off its download.
- Google sign-in landing page: the Welcome wizard's Google OAuth now redirects to a styled in-app `/auth/callback` route (3mpq + Corder marks, green check, "You're signed in", ⌘W hint) instead of leaving the browser hanging on Google's account chooser. (Supabase Dashboard → Redirect URLs needs `http://127.0.0.1:*` for the loopback to pass the allowlist.)
- `PopoverShell`, single source of truth for menu-bar popover geometry (width, padding, outer / section spacing). PopoverContentView, InviteOfferView, LoadingStateView all read from it so a tweak lands on every surface at once.

### Changed
- Welcome wizard's "Sign in with email" button is always brand-green active. Bad input lights up per-field inline errors (red border + red caption under the offending capsule) instead of greying out the CTA.
- Settings → Transcription model card removed. The picker now lives only under the Dashboard primary button, single source of truth, no risk of the two surfaces drifting.
- Settings → Auto-transcribe / Auto-title / Auto-summary moved above Microphone.
- API access description trimmed to "Use this token to connect Corder to MCP clients".
- Delete account description trimmed to "Permanently removes your account. This cannot be undone."
- Dashboard idle subtitle shortened to "Start a recording in the background."
- Recording subtitle shortened to "Corder keeps recording in the background."
- Menu-bar popover layout tightened, 8 pt closer to the divider on both sides so it reads as a single grouped card.
- Settings toolbar gear is a toggle: a second tap returns to Recent/Recording (same affordance as the Archive button).
- Demo seed rows removed from first launch, new installs land on a clean, empty Library instead of canned "Daily standup" samples.

### Fixed
- WhisperKit model-folder path was off by one segment; `isModelDownloaded` reported "ready" the instant WhisperKit created placeholder packages, before the bytes finished streaming. Now it checks the in-flight progress flag, looks for `.incomplete` markers, and requires all `.mlmodelc` packages to be non-empty.
- `corder-mcp` published to npm. Install: `npx -y corder-mcp` (setup configs in the README).

## [0.13.2] - 2026-05-28

### Added
- Tooltips rolled out to more surfaces: transcript-toolbar Clarify (Users), Archive sidebar Restore, video fullscreen Close, and the Update pill, same 350 ms delay + design-system chip as the header toolbar.

### Fixed
- Tooltips no longer linger after click: clicking a tooltipped trigger hides the chip instantly and suppresses re-show until the cursor leaves and returns. (Was already partially fixed in 0.13.1; now applied across every Tooltip-wrapped surface.)

## [0.13.1] - 2026-05-28

### Fixed
- Header drag is finally rock-solid. Replaced the old hybrid (28 pt native strip + async JS-bridge for the rest) with a single full-coverage native overlay. The page reports the exact bounding rect of every interactive toolbar button via a `headerHits` bridge, and the overlay's hit-test passes events through only over those rects, drag works in every other pixel (between buttons, over breadcrumb text, all the way down to the bottom border) while hover and click on the real buttons remain native.
- Tooltips no longer linger over the button you just clicked. Click on the trigger hides the chip immediately and suppresses re-show until the cursor leaves and re-enters.

## [0.13.0] - 2026-05-28

### Added
- API access card in Settings: reveal your personal MCP token, copy it, open the API docs. Lets you plug Corder into any MCP-aware client.
- `@corder/mcp` MCP server (Node, npm), exposes `list_meetings`, `get_meeting`, `search_transcripts`, `get_summary`, `list_speakers` tools to any MCP client. Reads scoped to the signed-in user via Supabase row-level security.
- Tooltips on toolbar buttons (Settings, Archive, Theme, Copy, Refresh, Fullscreen), fast 350 ms delay, design-system styling.
- Archive button in the toolbar is now disabled when there's nothing archived, with a "Archive is empty" tooltip.

### Changed
- Welcome wizard email/password path now uses Supabase Auth (sign-in falls back to sign-up on first attempt) so the cloud account is real from the very first session.

### Fixed
- Profile menu no longer carries a duplicate Settings row, the toolbar gear is the only canonical entry.

## [0.12.0] - 2026-05-28

### Added
- Cloud sync via Supabase: meetings, speakers, segments, summaries and audio files mirror automatically. Sign in on a second Mac and your library shows up.
- Account-scoped on-disk layout: every signed-in Google account has its own per-account folder, so multiple Google accounts on one Mac can't see each other's recordings.
- Welcome wizard now signs in through Supabase (Google OAuth + email/password), with a real session restore on launch.
- Delete account row in Settings (red CTA, confirmation prompt). Cascades through every meeting, speaker, segment, summary and Storage object owned by the user.
- Get help row in the profile popover opens https://getcorder.com/contact/ in the system browser.
- MainHeader's Settings toolbar button now lights up `.active` while the Settings pane is open, matching the Archive toggle.

### Changed
- Notifications: every banner Corder posts now replaces the previous one in Notification Center instead of stacking up.
- Welcome email fires only on first sign-in, not on every Google login. Branded Corder logo replaces the legacy avatar.
- Profile popover refactored: Dashboard + Get help on top, Sign out on the bottom with a divider; Settings moved out (toolbar gear is the canonical entry).

### Fixed
- Profile popover header reads the signed-in email / display name from Supabase instead of the hard-coded placeholder.
- Header drag no longer swallows clicks on breadcrumb / toolbar buttons. The Native title-bar strip is back to 28 pt.
- Rating banner buttons aligned to the design system; chevron stays visible on hover in custom dropdowns.
- DMG installer background re-rendered with the same Tahoe-style glass icon the Dock shows.

## [0.11.0] - 2026-05-27

### Added
- Pick a Whisper Local model size in Settings: Turbo (1.5 GB), Small (480 MB), Base (150 MB) or Tiny (75 MB). Per-variant download tracking.
- Inline "Download model" button under the Transcription model picker, primary green CTA that flips into an outlined progress bar with live percent as WhisperKit fetches the bytes.
- Language picker moved into Settings as a third dropdown alongside Microphone and Transcription model.
- Get help link in the profile menu (opens a mailto handoff to support).
- Rating banner under finished transcripts (1–5 stars, optional comment when rating ≤ 4, optional email).

### Changed
- Microphone and Transcription model dropdowns use the in-app popover style instead of the native macOS select (matches the language picker and the rest of the UI).
- Dropdowns auto-flip upward when there isn't room below the trigger.
- Profile menu spacing reworked: 8 px breathing room around each separator, Get help sits in the same group as Sign out.

### Fixed
- Download button text now stays readable across the full progress bar (no more pink-on-green from the previous blend-mode attempt).

## [0.10.0] - 2026-05-27

### Added
- Local Whisper via WhisperKit (large-v3-turbo, Core ML) as a third ASR provider, Apple Silicon only, $0/час after the one-time ~1.5 GB multilingual model download into `~/Library/Application Support/Corder/models/`. Falls back to Gemini transparently on Intel.
- OpenAI gpt-4o-mini-transcribe as optional ASR provider (default remains Gemini).
- LLM polish step (gpt-4o-mini) for Whisper transcripts, punctuation + typo cleanup, ~$0.005/час additional cost. Toggle in `AppSettings.transcriptCleanup`.
- **Welcome-wizard на первом запуске**: двухшаговый онбординг, карточки Microphone + Screen Recording (с deep-link в System
  Settings и passive-preflight, без рекурсивных промптов) → шаг
  Sign in (email + password ИЛИ Continue with Google). Окно
  пинит фиксированный размер 380×516, без мерцания при смене
  шага.
- **Google OAuth через loopback**: системный браузер открывает
  Google consent screen, `GoogleOAuth.signIn()` поднимает локальный
  loopback-listener, обменивает code → token → userinfo, имя и
  email кладутся в `AppSettings`.
- **DemoSeeder**: при первом запуске в БД заливаются демонстрационные
  встречи, чтобы Library не была пустой. Версия seed-rows трекается
  и старые seeds подметаются при апдейте.
- **Email backend на Cloudflare Worker** (`corder-api.empqwork.workers.dev`):
  wizard fire-and-forget POST'ит provider/email/name на `/signup`,
  Worker триггерит приветственное письмо через Resend.
- **Header drag через JS bridge**: WKWebView перестаёт глотать
  mousedown на пустых местах шапки, JS постит `drag` событие в
  нативный handler, который вызывает `window.performDrag(with:)`.
  Окно тянется за любую пустую часть header'а.
- **Brand-mark squircle icon**: канонический иконконтент, белый
  squircle с двумя чёрными вертикальными капсулами; регенерируется
  из `~/corder-brand/` (исходники + скрипты).
- **20 языков интерфейса** через `LangPicker`: globe-кнопка в шапке
  открывает попап с поиском и SVG-флагами (npm `flag-icons`).
  Полные переводы: en, uk, ru, de, fr, es, pt, it, pl, cs, tr, nl,
  sv, id, vi, ja, ko, zh, hi, ar. Языки без полного словаря
  фолбэкаются на English через `pickStrings(lang)`. Порядок в
  пикере: en → uk → ru → по глобальной популярности.
- **Дашборд** как landing-страница (`activeId === null`): Stats
  левее, сортируемый Recent правее, ResizeHandle общий с
  MeetingView. Селектор сортировки Recent (Самые длительные /
  Недавние / Больше спикеров) сохраняется в localStorage.
- **Auto-summary** (опционально, в Настройках): сразу после
  транскрибации пайплайн вызывает Gemini и кладёт структурированное
  Granola-style саммари в БД. Тогл, `Setting > Auto-summary`.
- **Summary tab** с Granola-style structured-markdown рендерером
  (`### разделы`, вложенные буллеты, **жирные** числа/решения) и
  тулбаром Copy / Refresh / Search, пиксельно совпадает с
  Transcript-тулбаром.
- **Меню профиля**: 9 SVG-вариантов аватара в 3×3 пикере
  (точка, два круга, полумесяц, ромб, скруглённый квадрат,
  треугольник, плюс, кольцо+точка, четырёхлистник), имя
  «Kostiantyn Halynskyi», id #012103, пункты Home → Dashboard,
  Settings (кросс-сурфэйс), Sign out (красная). Аватар-вариант
  сохраняется в localStorage.
- **Mark-as-viewed**: непросмотренные записи в сайдбаре и Recent
  отрисованы золотистым заголовком (миграция БД v16, колонка
  `viewed_at`). Снимается автоматически при первом открытии
  сессии в статусе `.ready`.
- **Auto-archive коротких безмолвных записей**: если запись была
  короче 60 секунд и не уловлено ни одного звука выше речевого
  пола, Corder сразу переносит её в Архив (7-дневное удержание),
  показывает in-window тост через WKWebView-bridge
  (`corder-toast` CustomEvent) и системное уведомление.
- **Popover silence warning**: если во время записи никто не
  говорил > 10 минут, в meнюбар-попапе над кнопкой Stop появляется
  янтарная карточка «Всё ещё идёт запись / Никто не говорил
  10 минут».
- Настройки реально работают: тумблеры (уведомления, видео экрана,
  авто-транскрипт, авто-название) сохраняются и читаются на бэкенде.
- Глобальный шорткат записи (по умолчанию ⌘⇧F). Carbon
  `RegisterEventHotKey`, без Accessibility. Внутри настроек, «нажмите комбинацию», лейбл и предупреждение о конфликте.
- Белый / чёрный списки приложений для авто-предложения записи, Corder перестаёт спрашивать про микро в Telegram / Discord /
  что угодно, что ты добавил в blacklist; whitelist наоборот
  заставляет предложить.
- Пикер приложений вместо ручного ввода bundle id: список
  установленных приложений с настоящими иконками,
  поиск, недавние «owners of mic».
- Категория «Интеграции» в попапе профиля (Google, Apple,
  Telegram, Slack, Calendar) с реальными лого, вынесено из
  «coming soon» в Настройках.
- Новый дизайн-шелл `.modal-pop` для попапов: контурная карточка
  в стиле inline-баннеров (`This recording isn't transcribed yet`)
  вместо тяжёлой «стоковой» модалки. Применён к Archive и
  Download chooser.
- Кнопка `Transcribe` в баннере пустого / упавшего транскрипта, можно транскрибировать вручную при выключенном авто-транскрипте.
- Стоп-микс: при выключенном авто-транскрипте `audio.wav`
  (микс мик + дальняя сторона) собирается прямо на остановке,
  чтобы запись сразу проигрывалась с собеседником без
  ручного транскрипта.

### Changed
- Кнопка Archive в шапке транскрипта, только иконка
  (консистентно с соседними toolbar-кнопками).
- `.clarify-btn` стал inline-flex с gap, иконки внутри
  кнопок Restore / Delete в Archive стоят ровно рядом
  с текстом, без поломки text-only вызовов.
- Per-process детектор микрофона: предложение записи
  теперь триггерится конкретным приложением (Discord / Zoom /
  Meet), а не любым включением микро.
- Дубль-инстанс Corder убивается при запуске, было два процесса.
- Schema v15: `output_bluetooth_at_start` на meeting row.

### Fixed
- Полная потеря системного звука после стопа: поздний буфер
  тапа после `CaptureEngine.stop()` пересоздавал и обнулял
  уже записанный `system.wav` (логи говорили
  «473088 frames captured», а файл 0 байт). Добавлен флаг
  `tearingDown`, поздние буферы дропаются, а не truncate'ят
  файл.
- Эхо в dual-track транскрипте: одинаковые реплики
  «своими словами» приписывались собеседнику. Добавлен
  `echoFiltered` поверх мика.
- BT-аудио собеседника: выбор дорожки (Core-Audio tap vs
  SCStream backup) теперь по голосовой энергии
  (`VoiceActivityDetector.voicedEnergy`), а не по факту
  Bluetooth-роута. Cache key bumped to `dual:v10:` /
  `inperson:v10:`. (Сам SCStream-бэкап сейчас пишет тишину
  в 100% записей, расследуется отдельно; компаратор корректно
  его игнорирует, тап продолжает работать.)
- Стоп-микс на BT: больше не выбирается заведомо тихий
  `system_sck.wav`, источник системы для микса тоже выбирается
  по голосовой энергии.
- Мерцание интерфейса при смене темы в WKWebView (scrollbar,
  Timeline, видео): нейтрализованы layer-promoting CSS свойства
  в `html.theme-anim *`, отдельный named-group для видео,
  задержка перерисовки 200 мс.
- FLIP-анимация видео при сворачивании из fullscreen была
  кривой: скрабер сидел в потоке и сбивал raster, переведён
  в `position: absolute`.
- Красный блоб в окне библиотеки больше не дёргается при
  переходе recording → idle: добавлена relax-огибающая на
  часах TimelineView (0.5 с easeOut), 30 Гц держится до конца
  оседания, чтобы переход 30 → 20 Гц не икнул.
- Ховер у toggle-блоков в Настройках (типа Screen video
  recording) светлее, было слишком тёмно.

## [0.9.0] - 2026-05-17

### Added
- Переименование сессии: ПКМ по сессии → «Переименовать», либо клик
  по заголовку в хлебных крошках. Пустое имя возвращает авто/дату.
- Скачивание: видео, аудио, транскрипт (TXT / Markdown / JSON) и
  ZIP-бандл, через системный диалог сохранения.
- Закрепление сессий (ПКМ → «Закрепить»): отдельная группа сверху,
  пометка золотым кружком.

### Fixed
- Запись: убрано ложное уведомление «No audio captured». Срабатывало
  на нормальных записях, сделанных при открытом окне библиотеки, проверка тишины читала метр уже после его сброса. Звук всё это
  время писался корректно.
- Скачивание реально работает: в WKWebView `<a download>` молча
  ничего не сохранял (Markdown и остальное), добавлен нативный
  download-обработчик.
- Краш при двойном клике по шапке окна.
- Скелетон загрузки виден сразу при открытии библиотеки.
- Сайдбар: убран лишний зазор у скроллбара, один чёткий
  разделитель; видимая точка между длительностью и временем; мета
  больше не переносится на две строки.
- Окно тянется за любую пустую часть шапки, а не только сверху.

### Changed
- Тема по умолчанию, светлая, язык, английский.
- Кнопки языка/темы в шапке унифицированы с кнопками транскрипта
  (одинаковый размер и стиль).
- Настройки: убран ввод Gemini-ключа (подписочная модель), добавлены
  словарь распознавания и блок приватности; интеграции помечены
  «Скоро».

### Removed
- Boost (полировка через Gemini 2.5 Pro) и панель приглашения, не вошли в релизную модель продукта.

## [0.8.8] - 2026-05-14

### Fixed
- `video.mov` больше не стирается локально после загрузки в Dropbox.
  Из-за этого свежие записи показывали пустой плеер: видео в облаке
  есть, но первый play требовал hydrate-round-trip который часто падал
  на 404. Теперь файл лежит рядом с `audio.wav` и играется мгновенно.
- Окончательный фикс мерцающего курсора на блобе: NSTrackingArea
  переведён на `.cursorUpdate`-only, без `mouseEnteredAndExited`.
  Курсор форсится через override `cursorUpdate(with:)`, hover-scale
  по-прежнему живёт в SwiftUI `.onContinuousHover`.

## [0.8.7] - 2026-05-13

### Fixed
- Курсор на плавающем блобе перестал моргать между pointing-hand и
  стрелкой. NSTrackingArea теперь создаётся один раз, а не на каждом
  layout-цикле, раньше пересоздание синтезировало mouseExited при
  каждом тике TimelineView, попирая push'нутый курсор обратно к
  системной стрелке.
- Видео-превью в Library теперь со скруглёнными углами (`border-radius:
  8px`), совпадает по форме с карточкой Timeline ниже.

## [0.8.6] - 2026-05-13

### Fixed
- Если видео для встречи недоступно (файл удалён, нет в Dropbox или
  просто старая запись без видео), плеер больше не показывает чёрный
  прямоугольник, карточка скрывается полностью, аудио-контролы
  занимают её место сверху.

## [0.8.5] - 2026-05-13

### Performance
- В idle (приложение запущено, никто не пишет, курсор не над блобом)
  TimelineView блоба теперь полностью на паузе. Раньше даже на 6 Hz
  каждый тик прогонял полный SwiftUI ViewGraph + NSHostingView layout
  pass, что давало ~10 % фонового CPU. Стало 0 %. Анимация включается
  обратно при ховере (20 Hz) или старте записи (30 Hz).

## [0.8.4] - 2026-05-13

### Changed
- Update-pill после клика показывает короткий "busy" pulse (зелёный
  тень-импульс) пока Sparkle открывает свой диалог установки. Раньше
  было непонятно зарегистрировался ли клик.

## [0.8.3] - 2026-05-13

### Fixed
- Sparkle теперь делает silent background-check через 2 секунды после
  старта (по дефолту откладывал первую проверку на 24 ч). Без этого
  pill «Доступен апдейт» не загорался у свежеустановленных копий пока
  не пройдут сутки.
- Курсор плавающего блоба наконец стабильно превращается в pointing
  hand: NSTrackingArea с mouseEntered/Exited делает push/pop, плюс
  убран конфликтующий `NSCursor.set()` из SwiftUI onContinuousHover.

## [0.8.2] - 2026-05-13

### Changed
- Update-pill теперь показывает целевую версию ("Доступен апдейт 0.8.2"),
  плюс перепроверяет статус при возврате окна в фокус, не нужно ждать
  следующего 60-секундного тика чтобы pill появился сразу после релиза.

## [0.8.1] - 2026-05-13

### Added
- Зелёный pill «Доступен апдейт» слева от языкового переключателя в
  тулбаре. Появляется когда Sparkle подтянул из appcast более свежую
  версию. Клик запускает стандартную панель обновления Sparkle.
  Дизайн, sparkle-эффект и периодический shine, повторяющий
  pricing-CTA из corder-landing.

### Fixed
- Архив выглядел неровно: разная высота строк, мелкие шрифты, метка
  «in 7 days» плавала между строкой заголовка и meta. Сетка строки
  переразложена, выравнивание справа, по первой строке заголовка,
  единый размер шрифта для duration / purge-метки.

## [0.8.0] - 2026-05-13

### Added
- **Auto-detect видео-звонков**, когда запускается знакомое meeting-
  приложение (Zoom, Teams, Meet, Slack, браузеры с веб-звонками) и
  системный микрофон занят ≥3 с, всплывает blurred-капсула с
  предложением начать запись. Тап, морф в плавающий блоб.
- **Блоб в Library**, кнопка в правом нижнем углу окна теперь тот же
  морфящийся блоб (а не Buy Me a Coffee). Клик переключает запись.
  Плавающий блоб уходит, пока Library в фокусе.
- **Видео-запись экрана**, `video.mov` теперь действительно пишется
  (HEVC, 15 fps, ~1.5 Mbps). В UI отображается немое превью над
  плеером; аудио ведёт таймлайн.
- **Skeleton UI**, список встреч и панель деталей рендерят
  плейсхолдеры на первой загрузке вместо пустоты.
- **VAD pre-pass**, RMS-gating длинных тишин перед загрузкой в
  Gemini (см. полный список в diff'е).

### Changed
- **Плейбек содержит обоих собеседников**, `audio.wav` (полный
  mic+system mix) больше не удаляется после Dropbox-загрузки, и
  audio-роут предпочитает его mic.wav-only.
- **Авто-детект ставит ожидаемых спикеров = 2**, Gemini-диаризация
  больше не разваливает одного собеседника на 5 «Speaker N» на длинном
  звонке. Группа всегда правится в clarify-баннере.
- **Блоб упирается в края экрана**, нельзя утащить за visible-frame.

### Performance
- **TimelineView блоба**, 60 Hz → state-driven 6–30 Hz, плюс пауза
  пока host-окно скрыто/occluded. Главный источник фоновой нагрузки.
- **React polling**, `getRecordingState` 1 с → 5 с в idle (1 с во
  время записи), `listMeetings` 5 с → 15 с в idle (5 с в записи).
- **MeetingDetector**, тик 2 с → 4 с; CoreAudio-запрос пропускается
  если ни одного meeting-приложения не запущено.
- **`/api/meetings`**, N+1 (по segments+speakers на каждую встречу)
  свернут в один SQL запрос с correlated subselects.

### Removed
- Buy Me a Coffee FAB и связанная обвязка.
- Мёртвый `DropboxService.getTemporaryLink()`, неиспользуемые i18n
  ключи, лишний CSS (`.video-card`, `.video-fallback`).
- Старые `.js` файлы в `Web/src/` (tsc теперь с `noEmit`).

## [0.7.0] - 2026-05-09

### Added
- **Dual-track transcription**, `mic.wav` and `system.wav` are sent to
  Gemini as **two parallel File API calls** (`async let micPart` /
  `async let sysPart`). The mic call uses a single-speaker prompt
  ("Speaker 1 always = you"); the system call uses a diarise prompt
  ("identify each remote participant"). Results are merged by start-ms.
  Eliminates the "your words got attributed to your friend during a
  silent gap" class of bug that single-stream-with-channel-gate has, Granola/Grain-grade quality on a local pipeline.
- **Anti-hallucination prompt directive**, Gemini was filling silent
  stretches with poetry / weather / song lyrics. The transcribe prompt
  now has an explicit "if a stretch contains no clearly intelligible
  speech, output NO segment" clause.
- **Auto-split fallback for truncated chunks**, long meetings (>9 min)
  are sliced into chunks before upload; if Gemini truncates the JSON
  response (the 65 k token cap on chunk N), the pipeline halves that
  chunk and retries, recursively up to depth 3 (~70 s minimum slice).
  No more "no segments in JSON" red toasts on hour-long meetings.
- **Raw-turn cache, keyed by audio MD5** (migration v7). After the
  first successful transcription we persist the raw Gemini turns +
  the audio hash on the meeting row. Re-mapping speakers (clarify
  banner, expected-speakers change) and re-transcribing after a
  Dropbox archive both reuse the cache, zero extra File API calls.
  Cache key is `dual:{micMD5}:{sysMD5}` for dual-track and
  `mix:{audioMD5}` for the legacy mix path.
- **Floating recording HUD pill**, Granola-style. NSPanel,
  `.canJoinAllSpaces`, persists across Space switches, draggable,
  `.nonactivatingPanel` so clicking it doesn't steal focus. Shows a
  pulsing red dot, a 7-bar EQ-style waveform driven by mic + system
  RMS (sqrt-scaled so quiet speech reads as ~50 % bar height), an
  elapsed-time counter, and a one-click Stop button.
  - `RecordingLevelMeter` singleton fed from CaptureEngine taps,
    publishes at 30 Hz with a fast-attack / slow-release envelope and
    pushes a rolling 7-slot history at 12 Hz.
- **Archive bin (migration v8, `archived_at`)**, right-click
  → Archive moves a session out of the main list into a 7-day bin.
  Toolbar Archive button opens the archive panel. Restore or
  delete-forever per row (with `confirm()` guard) or in bulk via
  per-row checkboxes + master checkbox. `purgeExpiredArchive()` runs
  on launch and hard-deletes anything older than 7 days. Replaces the
  old hard-Delete from the row context menu and the `EmptyDeleteBanner`
  primary action.
- **`POST /api/meetings/:id/archive` + `/restore`** routes; legacy
  `DELETE /api/meetings/:id` retained for the delete-forever path.
- **`GET /api/archive`** returns archived rows with `archived_at` +
  `purge_at` (= archived_at + 7 d) for the new ArchiveView.
- **Soft-archive toast with Undo**, same pattern as the old soft-
  delete: deleting from the row context menu shows a toast with a
  5 s countdown and an `Undo` button; only after the timer expires
  does the row actually move to the bin.
- **Per-meeting clarify-banner state in localStorage**, `open` /
  `closed` is remembered so the user's choice survives a reload, but
  the auto-open heuristic (`detected ≥ 2 && expected == null`) still
  applies on first sight.
- **New app icon**, two glossy 3D pause bars on a warm-white radial
  ground. Replaces the previous green-on-white logo. Resolves the icon
  cache invalidation by bumping `CFBundleVersion` (1 → 2). The portfolio
  variant for 3mpq.studio matches.

### Changed
- **`mic.wav` / `system.wav` are kept on disk after Dropbox upload.**
  Previously we deleted both as soon as the mix was archived; the
  dual-track re-transcribe path now needs the originals. Added a small
  amount of disk pressure but the cache hit means we rarely re-upload.
- **Audio capture cleanup**, removed the unused `.microphone` SCStream
  output handler (we use AVAudioEngine on the input device for mic);
  added a `systemFramesWritten` counter + first-buffer log so future
  "no system audio captured" diagnostics are immediate.
- **MeetingRepository.setRawTurnsCache(meetingId:geminiRawTurns:audioHash:)**
 , targeted UPDATE that touches only those two columns. Replaces the
  earlier "load row → mutate → save row" pattern that re-wrote
  `status` with a stale value and tripped `resetStuckMeetings()` on
  next launch.
- **Toast Action button styling per variant**, `.toast-success
  .toast-action` is now dark-on-light, `.toast-error .toast-action`
  white-on-translucent. The Archive button on the success toast was
  invisible against the white pill.
- **Archive view spacing reuses `.donate-card` tokens**, same 4 px /
  20 px rhythm between title and body as the BMC popup.

### Removed
- **WhisperKit + FluidAudio dependencies fully retired** (already
  removed earlier in this cycle but leaving the entry here for
  archaeology). Local Whisper large-v3 transcription was producing
  meaningfully worse results than Gemini 2.5 Flash on Russian / English
  mixed audio, and the ~1.5 GB CoreML model bloat was disproportionate
  to the value. The app binary shrank from ~19 MB to ~7 MB; build time
  fell from ~25 s to ~8 s. The channel-gate
  (`Diarizer.userMicDominance`) is preserved, still used by the
  legacy single-stream Gemini path when only the mix is available
  (post-archive without cached raw turns).
- `TranscriptionProvider` toggle / setting / DTO field. Cloud is now
  the only path; if Gemini is unreachable the transcription fails with
  a network toast instead of falling back to a slow local model the
  user has been waiting for already.

### Changed
- **Boost runs on Gemini 2.5 Pro**, not Flash. ~3-4× the cost per
  minute, but materially better at preserving register and fixing
  recognition errors in mixed-language transcripts. Transcription
  itself stays on Flash.

### Added
- **Cloud transcription via Gemini 2.5 Flash**, now the default
  provider. Audio uploaded to the Google File API, transcribed with
  built-in speaker labels, deleted after the call. Existing local
  Whisper path stays available as a fallback (`defaults write
  com.3mpq.Corder Corder.transcriptionProvider whisper`).
- **Speakers clarification banner**, when the diarizer over-counts,
  the user sees a "How many people were on the call?" card with
  `Just me / 2 / 3 / 4+` pills. Clicking re-runs diarisation with that
  count pinned. Dismissible per-meeting via X (persists in localStorage).
- **Toolbar Users-icon button**, circular pill in the transcript
  toolbar; toggles the clarify banner with a soft expand/collapse animation.
- **Transcribing state UI**, recording-card-style banner with a green
  spinner, live timer, and Stop transcription button that actually
  cancels the in-flight pipeline.
- **Soft delete with Undo**, deleting any session shows a red toast
  with a 5-second countdown and an `Undo` button. The actual REST
  delete only fires after the timer expires.
- **Empty / failed-transcript banner**, replaces the "Empty transcript"
  text with a card. Failed variant offers Re-transcribe + Delete; ready
  empty offers just Delete.
- **Recording placeholder**, race-window between Stop and the pipeline
  flipping `status` to `transcribing` no longer flashes plain text;
  the rec-card visual stays put.
- **`expected_other_speakers` migration (v5)**, pinned cluster count
  per meeting, surfaced through the clarify banner.
- **Audio mix peak normalisation**, replaces the unconditional `/N`
  divisor with a peak-targeted gain so quiet recordings stay loud.
- **Section dividers in the sidebar**, hairline + breathing room
  between TODAY / YESTERDAY / N DAYS AGO buckets.
- Per-session `Cancel transcription` HTTP endpoint, `Last error` HTTP
  endpoint, surfaced in the UI as a red toast on Gemini quota /
  billing failures.
- Repository-level `docs/`: `ARCHITECTURE.md`, `SECURITY.md`,
  `DESIGN.md`, `API.md`, `DEVELOPMENT.md`, `RELEASE.md`.
- **XCTest suite** (23 tests). Covers `RangeRequest.parse`,
  `TranscriptFormatter.clipboardText`, `AudioMixer.mix`,
  `Diarizer.userMicDominance`, plus the migrations + repository.
  Caught and fixed a `customName == "you"` corner case in the
  formatter on first run.
- **Streaming Dropbox upload** (`URLSession.upload(for:fromFile:)`)
  and **streaming download** (`URLSession.download(for:)`), both
  paths now stay in constant memory regardless of file size, so
  multi-hour recordings won't OOM.

### Changed
- **Default transcription provider is now Gemini Flash**, not local
  Whisper. The repo's "local-first" framing has been softened
  accordingly, users opt out of cloud, not into it. See `SECURITY.md`
  for the privacy implications.
- **AVAssetWriter machinery removed** from `CaptureEngine`. The writer
  was already dormant (`-16122` failures across every config we
  tried), but the orphaned ~80 lines around it are now gone.
- **Right-panel timeline bar height** is now 20 px (was 10), the per-
  speaker activity reads more clearly.
- **Toast styling**, success / info toasts are now white with a
  hairline border (matched to the EN / Copy / Delete header pills).
  Error toasts stay red. All toasts slide in/out from the bottom on
  a 280 ms cubic-bezier easing.
- **Brand accent confirmed as green** (`#1f7a4f`), every selected /
  toggle-on / CTA fill in the app uses the accent token now. Black
  is reserved for text and icons.
- **Re-transcribe flips status synchronously** before enqueuing the
  pipeline so the UI never flashes "Empty transcript" between the
  click and the next poll.

### Fixed
- 14 stale `.js` build artefacts under `Web/src/` were left behind by
  earlier `tsc --watch` runs. Cleaned up, the source tree is `.tsx`
  only now.
- `Meeting`, `Speaker`, `Segment` structs now default optional fields
  to `nil`. Adding a new optional column no longer breaks every
  call site.
- 16 unused i18n keys removed (`bucket_today / yesterday / week_ago /
  …`, `date_today_at / yesterday_at`, `transcript_empty_ready`,
  provider toggle copy, etc.). Plus `formatTimestamp` utility and
  the `.tl-play` CSS class, also unreferenced.
- `boost_text` / `boosted_at` no longer appear in the wire DTO; the
  SQL columns persist on disk for compatibility but aren't read or
  written.

### Removed
- `/api/meetings/:id/boost` endpoint, superseded by the auto-boost
  inside the transcription pipeline (`BoostMode.isEnabled`).
- `videoSrc()` and `boostMeeting()` exports from the frontend API
  layer, neither was called.
- Legacy meeting-level `boosted_text` / `boosted_at` columns dropped
  in migration `v6_drop_legacy_boost_columns`. Per-segment `text_boost`
  (v3) is the only path now.
- `NSUserNotification` API, replaced by `UserNotifications.framework`
  via the new `NotificationsService` helper. Banners now ask for
  permission on first launch and route taps back through a
  `UNUserNotificationCenterDelegate`.
- `Routes.proxyDropboxFile` per-request proxy, replaced by a
  one-time `hydrateDropboxFile` cache restore. After the cold
  fetch, scrubbing reads straight from local disk and never blocks
  another Swifter worker.

## [0.5.0] - 2026-05-03

Snapshot of the state at the moment the repo was made public.

### Added
- Speaker diarization rebuilt around the **two-source** trick: mic vs
  system RMS gate decides "user", FluidAudio (CoreML pyannote 3.1 +
  WeSpeaker) clusters only the system-audio side. Replaces the previous
  pitch-based k-means that misassigned the user 80% of the time.
- ScreenCaptureKit **microphone capture** (macOS 15+ shared mic tap),
  replacing AVAudioEngine, the latter silently lost samples whenever
  Telegram or Zoom held an exclusive mic claim.
- Microphone TCC permission flow with explicit `AVCaptureDevice.requestAccess`
  and a temporary `setActivationPolicy(.regular)` so the prompt actually
  appears for an LSUIElement app.
- Dropbox archival: `audio.wav` uploads after each transcription, local
  files are deleted, playback streams via signed temporary links proxied
  through the local server with the correct `Content-Type`.
- "Усилить" toggle (per-user persisted setting). When on, every new
  transcript is auto-polished segment-by-segment via Gemini 2.5 Flash.
- Hallucination filter for Whisper YouTube-subtitle artefacts ("Субтитры
  сделал DimaTorzok", "Спасибо за просмотр", "Продолжение следует…").
- Audio player with green progress, hover-time tooltip, ±click scrub.
- Adaptive timeline cursor, switches to white when contrast against the
  underlying speaker tick is below WCAG 2.5.

### Changed
- Whisper model: `medium` → `large-v3` with VAD chunking. Long recordings
  (1h+) now finish; Russian quality went up substantially.
- Library window UI: right panel moved from "video card + timeline" to
  "audio card + timeline".
- Sidebar list: hover/active styling, hairline divider draws below the
  scrollbar via background gradient (no more z-index gymnastics).

### Fixed
- Whisper detected Russian as English when `detectLanguage: true`, pinned to `language: "ru"`.
- Cmd+C on transcript text inside WKWebView would beep, added a real
  Edit menu in `AppDelegate.installMainMenu` and `e.preventDefault()`
  on the JS keydown bridge.
- Stop button visibility in dark mode (used `windowBackgroundColor`
  for the glyph foreground).
- Right-click context menu on sidebar items closing the moment it
  opened (window-level `contextmenu` listener was racing the React
  state).

### Removed
- AVAssetWriter video output (the writer flips to `.failed` with
  `-16122` on every config tested on this macOS build).
- Pitch-based k-means clustering + per-meeting "boost prose" view.

## [0.1.0], 2026-04-XX

Initial walking skeleton: ScreenCaptureKit recording, Whisper-CPP via
WhisperKit, SQLite via GRDB, Vite/React Library window served by Swifter.
Single-speaker, English-only, no diarization.

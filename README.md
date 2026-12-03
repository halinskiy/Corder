# Corder

**Corder is a free, open source meeting recorder for macOS.** It records both system audio and your microphone on a Mac, as two separate tracks, so no bot joins your Zoom, Google Meet, Microsoft Teams, FaceTime, Discord or Slack call. Transcription runs locally on your Mac, and the recordings stay on your laptop.

- **Open source:** GPL-3.0, native Swift. Read the capture code in `Sources/Corder/Capture/` and the transcription code in `Sources/Corder/Transcription/`.
- **Local transcription:** Whisper large-v3-turbo through WhisperKit, unlimited on the free plan (free account, 1.5 GB model download once). 40+ languages, detected automatically.
- **Speaker labels without uploading audio to the cloud:** your mic track is you, and the system track is split into speakers on your Mac.
- **Also on the free plan:** summaries, chapters, search, screen video alongside the audio, and meeting detection.
- **Your files:** audio and transcripts stay on the Mac until you delete them. With an account, the transcript text also syncs to it. Export Markdown or JSON, plus the audio and video.
- **When audio leaves the Mac:** paid plans transcribe in the cloud. A signed in free account uses the cloud (up to 2 hours a month) only when the Mac cannot run the model. Titles, summaries and chapters are written by a cloud model (Google Gemini) from the transcript text.
- **Plans:** Pro $3/month or $29/year (25 hours of cloud transcription a month), Max $7/month or $69/year (250 hours). Launch prices.
- **Requirements:** macOS 14.2 or later, Apple Silicon (M1 and newer). No Windows, no phone app, no live captions, no team workspace.
- **Looking for something like Granola, but free and open source?** See how Corder compares at [getcorder.com/compare](https://getcorder.com/compare/). Download at [getcorder.com](https://getcorder.com).

## What it does

- **Records**, single click in the menu bar or the in-app Start
  button inside the Library window. Captures system
  audio (Core Audio process tap) and your
  microphone (via AVAudioEngine) onto **separate** `.wav` tracks. The
  HUD pill floats over every Space while you're recording, with a live
  waveform meter so you can tell capture is actually working.
- **Transcribes, dual-track**, `mic.wav` and `system.wav` are
  transcribed as **two separate jobs**, the mic forced to a single
  speaker ("you") and the system diarised for everyone on the remote
  side, then merged by start-time. This is the fix for the "it merged
  my words with the other person's during silence" class of bugs that
  you get when you mix both streams and ask one model to guess. The
  transcriber is on-device WhisperKit (Apple Silicon, $0) or Groq's
  hosted Whisper-large-v3-turbo; the cloud audio is processed and not
  retained for training.
- **Caches the raw transcript** by audio MD5, so re-mapping speakers
  (e.g. after the clarify banner pins a count) and re-transcribes
  after a Dropbox archive don't re-bill the cloud transcription.
- **Rename & pin**, right-click a session to rename or pin it (pinned
  sessions float to a group at the top, marked with a gold dot); the
  header title is click-to-edit too.
- **Exports**, download any recording as video, audio, transcript
  (TXT / Markdown / JSON) or a single ZIP bundle.
- **Archives (optional)**, if you fill in `~/.config/corder/dropbox.json`,
  each recording's `mix.wav` (plus its mic + system tracks) is uploaded
  after transcription and the local copies are deleted. Playback streams
  via signed Dropbox links.
- **Archive bin**, sessions you don't want to see go to a 7-day bin
  before being purged. Restore or delete-forever from the toolbar.
- **Lives in a Library window**, sidebar of meetings, transcript with
  speakers, audio scrubber, per-speaker timeline, full-text search.

## Why

Grain, Otter and Fireflies transcribe in the cloud, and Fireflies
sends its notetaker bot into the call by default. Corder runs on
your machine, never joins anything, and can transcribe entirely
on-device (Apple Silicon Whisper) so no audio ever leaves your Mac.
When a transcript runs in the cloud instead (paid tiers, or the free
tier's fallback when the Mac cannot run the model), only the audio for
that one call is sent through our relay to a Whisper provider (Groq,
then Cloudflare Workers AI, then OpenAI Whisper) for that one job.
Summaries, titles and chapters use Google Gemini on the transcript text.

## Install

The signed, notarized build is at [getcorder.com](https://getcorder.com). To
build from source:

```bash
git clone https://github.com/halinskiy/Corder.git
cd Corder

# One-time setup: drop config templates into ~/.config/corder/
scripts/bootstrap.sh

# Build everything (web bundle + Swift binary + .app shell + sign):
Scripts/build-app.sh

# Move into Applications (optional, keeps TCC permissions stable):
ditto Corder.app /Applications/Corder.app
xattr -dr com.apple.quarantine /Applications/Corder.app
open /Applications/Corder.app
```

First launch:

1. The app opens straight to the Library, fully usable signed-out with
   nothing granted. There is no upfront permission or sign-in wall.
2. Hit Start (menu-bar icon or the in-app Start button in the Library).
   Permissions are requested **on demand**: an audio-only recording asks
   only for **Microphone**; **Screen Recording** is requested only when
   you turn on screen video (and, because macOS grants it on the next
   launch, that prompt offers to quit-and-relaunch or record audio only).
3. Transcription runs on-device on Apple Silicon at no cost. Signed
   out, the app keeps up to 2 recordings at a time; a free account
   (profile menu) removes that cap. The cloud transcriber also needs
   you to be signed in. The app no longer reads any API key from disk.

## Configuration

All secrets live outside the repo, under `~/.config/corder/`. Templates
are copied by `scripts/bootstrap.sh`; fill them in by hand.

```
~/.config/corder/
├── dropbox.json     # { app_key, app_secret, refresh_token, remote_root }
└── gemini_key       # one-line API key (dev/admin only; see below)
```

Neither file is required for normal use. On-device transcription needs
nothing, and the cloud transcriber authenticates through a hosted
proxy with your account session (no provider key on disk). `dropbox.json`
is only for optional archival, it silently skips when absent. `gemini_key`
is a legacy dev/admin escape hatch for the admin-only Gemini path, not
the default route. Read [`docs/SECURITY.md`](docs/SECURITY.md) for how
to obtain the keys safely.

## Documentation

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), modules, data
  lifecycle, SQLite schema, dual-track transcription model.
- [`docs/SECURITY.md`](docs/SECURITY.md), threat model, secret
  hygiene, runtime privacy by provider.
- [`docs/API.md`](docs/API.md), every endpoint of the local HTTP
  server.
- [`docs/DESIGN.md`](docs/DESIGN.md), colour, type, components, motion.
- [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md), first-time setup,
  build loop, common tasks, code style.
- [`docs/RELEASE.md`](docs/RELEASE.md), Sparkle update workflow.

## License

Corder is free software, licensed under the **GNU General Public License
v3.0**. See [LICENSE](LICENSE) for the full text.

Copyright (C) 2026 Kostiantyn Halynskyi.

In short: you are free to read, run, modify and redistribute this code. If
you distribute a modified version, or a product built on it, you have to
release your source under the GPL as well.

The source is public on purpose. Corder claims that your recordings and
their transcription stay on your Mac; the point of publishing the capture
engine and the on-device transcription pipeline is that you do not have to
take that on trust. Read `Sources/Corder/Capture/` and
`Sources/Corder/Transcription/` and check.

The hosted backend (the Cloudflare Worker that proxies cloud transcription
and meters usage) is a separate, closed component and is not part of this
repository.

Issues and pull requests are welcome.

<p align="center">
  <img src="docs/images/icon.png" width="112" height="112" alt="Corder app icon">
</p>

<h1 align="center">Corder</h1>

<p align="center">
  Meeting recorder for Mac.<br>
  Your mic and the call on two tracks, transcribed on your Mac, and no bot in the meeting.
</p>

<p align="center">
  <a href="https://getcorder.com"><b>Download</b></a>
  &nbsp;·&nbsp;
  <a href="https://getcorder.com">Website</a>
  &nbsp;·&nbsp;
  <a href="https://getcorder.com/compare/">Compare</a>
  &nbsp;·&nbsp;
  <a href="CHANGELOG.md">Changelog</a>
  &nbsp;·&nbsp;
  <a href="docs/ARCHITECTURE.md">Architecture</a>
</p>

<p align="center">
  <img alt="macOS 14.2+" src="https://img.shields.io/badge/macOS-14.2%2B-111111?style=flat-square&logo=apple&logoColor=white">
  <img alt="Apple Silicon" src="https://img.shields.io/badge/Apple%20Silicon-M1%20and%20newer-111111?style=flat-square">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-native-F05138?style=flat-square&logo=swift&logoColor=white">
  <a href="LICENSE"><img alt="License: GPL-3.0" src="https://img.shields.io/badge/license-GPL--3.0-2E7D4F?style=flat-square"></a>
</p>

<p align="center">
  <img src="docs/images/summary.webp" width="860" alt="Corder library window with a meeting summary, the recording player and a per speaker timeline">
</p>

https://github.com/user-attachments/assets/08e88458-fdb3-44c3-8baf-397bfdd85556

## Why Corder

Most meeting tools either send a bot into your call or upload the audio to transcribe it. Corder does neither by default. It sits in the menu bar, records what your Mac hears and what you say, and turns it into a transcript on your own machine with Whisper. Nobody in the call sees a new participant, and the recording stays a pair of files on your disk.

The app is open source under GPL-3.0, so the privacy claims can be checked rather than trusted: the capture code is in [`Sources/Corder/Capture`](Sources/Corder/Capture) and the on-device transcription in [`Sources/Corder/Transcription`](Sources/Corder/Transcription).

## Features

**Recording**

- One click in the menu bar, or Start in the library window.
- Your microphone and the system audio are saved as two separate tracks, so your words never get mixed up with the other side.
- Works with anything your Mac can play: Zoom, Google Meet, Microsoft Teams, FaceTime, Slack, Discord, a browser tab, a webinar.
- Optional screen video next to the audio.
- A small floating pill with a live level meter shows the recording is actually running.
- Notices when a meeting starts and offers to record it.

**Transcription**

- Whisper large-v3-turbo through WhisperKit, running on the Apple Silicon GPU and Neural Engine. Unlimited and free, works offline.
- More than 40 languages, detected automatically.
- Speaker labels without uploading audio: the mic track is you, the system track is split into speakers on your Mac.
- Import an audio or video file, such as a voice message or a phone recording, and it is transcribed the same way.

**After the call**

- Summary with decisions and action items, chapters, and a title written for you. They come from a cloud model by default, or from your own local model through Ollama or LM Studio.
- Full text search across every meeting.
- Click any line to hear it in the original recording.
- A per speaker timeline shows who talked when and for how long.
- Rename, pin and archive meetings. Archived meetings stay in a bin for 7 days.

**Sharing and other apps**

- Share a meeting as a link. The page shows the summary, the transcript and an audio player, opens in any browser without installing anything, and expires after 30 days.
- Connect Claude or any other MCP client: it can list, read and search your meetings and transcribe a file into your library (Settings, Advanced, AI assistants).

<p align="center">
  <img src="docs/images/transcribing.webp" width="860" alt="A recording that has just stopped, with on-device transcription in progress">
</p>

## How it works

```mermaid
flowchart LR
    mic["Microphone<br/>AVAudioEngine"] --> m["mic.wav"]
    sys["System audio<br/>Core Audio process tap"] --> s["system.wav"]
    m --> w1["Whisper on device<br/>one speaker: you"]
    s --> w2["Whisper on device<br/>+ speaker diarization"]
    w1 --> merge["Merged by time"]
    w2 --> merge
    merge --> lib["Library<br/>SQLite + files on your Mac"]
```

Each track is transcribed as its own job and the results are merged by start time. Transcribing one mixed track and asking a model to guess who spoke is what usually glues your sentence onto the other person's. Keeping the tracks apart removes that whole class of mistakes. Raw transcripts are cached by the audio hash, so changing the speaker count or re-transcribing does not redo work that is already done.

The details, including the database schema and the local HTTP API the interface talks to, are in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) and [`docs/API.md`](docs/API.md).

## What leaves your Mac

| | Stays on your Mac | Goes to the cloud |
| --- | --- | --- |
| Audio and video | Always, until you delete it | Only for cloud transcription: on Pro and Max, or on a free account when the Mac cannot run the model. Sent for that one job and not kept |
| Transcript | Always | Synced to your account if you sign in (can be turned off). Titles, summaries and chapters are written by Google Gemini from the transcript text, unless you use a local model |
| A shared meeting | The original, as before | The summary, transcript and audio of that one meeting, until the link expires after 30 days |

Turn on **Local only** in Settings, Advanced and nothing leaves the Mac at all: transcription stays on device, summaries use your local model, and the only connections left are the speech model download and app updates.

Signed out, Corder works fully on the Mac and keeps up to 2 recordings at a time. A free account removes that limit. The full threat model is in [`docs/SECURITY.md`](docs/SECURITY.md).

## Plans

| | Free | Pro | Max |
| --- | --- | --- | --- |
| On-device transcription | Unlimited | Unlimited | Unlimited |
| Summaries, chapters, search, share links | Yes | Yes | Yes |
| Cloud transcription | Up to 2 hours a month, only when the Mac cannot run the model | 25 hours a month | 250 hours a month |
| Price | $0 | $3 a month or $29 a year | $7 a month or $69 a year |

Paid prices are launch prices. Details at [getcorder.com](https://getcorder.com/#pricing).

## Install

Download the signed and notarized app from **[getcorder.com](https://getcorder.com)** and move it to Applications. Updates arrive inside the app.

Requirements: macOS 14.2 or later on an Apple Silicon Mac (M1 and newer). The speech model, about 1.5 GB, downloads once on first use.

On first launch the library opens straight away, with no sign-in or permission wall. Permissions are asked for when they are needed: the microphone when you start recording, and Screen Recording only if you turn on screen video.

<details>
<summary><b>Build from source</b></summary>

<br>

```bash
git clone https://github.com/halinskiy/Corder.git
cd Corder

# One-time setup: copies config templates into ~/.config/corder/
Scripts/bootstrap.sh

# Web bundle, Swift binary, .app shell and signing
Scripts/build-app.sh

# Optional: run it from Applications so macOS keeps the permissions
ditto Corder.app /Applications/Corder.app
xattr -dr com.apple.quarantine /Applications/Corder.app
open /Applications/Corder.app
```

No API keys are needed for normal use: on-device transcription needs nothing, and the cloud transcriber authenticates with your account session. The optional files in `~/.config/corder/` are described in [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md) and [`docs/SECURITY.md`](docs/SECURITY.md).

</details>

## FAQ

<details>
<summary><b>Will people in the call know I am recording?</b></summary>
<br>
Corder does not join the call and does not appear in the participant list. Whether you need to tell people is up to you and the law where you and they are. In many places you must ask for consent, so please do.
</details>

<details>
<summary><b>Does it work offline?</b></summary>
<br>
Yes. Recording and on-device transcription work without a connection. Summaries, chapters and titles use a cloud model by default; point them at a local model (Ollama or LM Studio) and they work offline too.
</details>

<details>
<summary><b>Which call apps does it support?</b></summary>
<br>
All of them. Corder records the system audio of the Mac, not a specific app, so anything you can hear is captured: Zoom, Meet, Teams, FaceTime, Slack, Discord, WhatsApp, a YouTube video or a webinar in a browser.
</details>

<details>
<summary><b>Why no Intel Macs or Windows?</b></summary>
<br>
On-device Whisper at this quality needs the Apple Silicon Neural Engine and GPU, and system audio capture relies on Core Audio process taps from macOS 14.2. There is no Windows or phone version.
</details>

<details>
<summary><b>How is it different from Granola, Otter or MacWhisper?</b></summary>
<br>
Granola and Otter transcribe in the cloud. MacWhisper transcribes files on your Mac but is not built around meetings. Corder records the meeting, transcribes it on the Mac and keeps a searchable library of every call. A longer comparison is at <a href="https://getcorder.com/compare/">getcorder.com/compare</a>.
</details>

## Documentation

- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md): modules, data lifecycle, SQLite schema, the two track transcription model.
- [`docs/SECURITY.md`](docs/SECURITY.md): threat model, secrets, what each provider receives.
- [`docs/API.md`](docs/API.md): every endpoint of the local HTTP server.
- [`docs/DESIGN.md`](docs/DESIGN.md): colour, type, components, motion.
- [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md): first setup, build loop, common tasks, code style.
- [`docs/RELEASE.md`](docs/RELEASE.md): signing, notarization and Sparkle updates.

## Contributing

Bug reports, ideas and pull requests are welcome. Please open an [issue](https://github.com/halinskiy/Corder/issues) first for anything larger than a small fix, so we can agree on the approach before you spend time on it. [`docs/DEVELOPMENT.md`](docs/DEVELOPMENT.md) explains how to build and run the app locally.

## License

Corder is free software under the [GNU General Public License v3.0](LICENSE). You can read, run, change and share the code. If you distribute a modified version or a product built on it, you have to publish its source under the GPL too.

The hosted backend, the Cloudflare Worker that relays cloud transcription and meters usage, is a separate closed component and is not part of this repository.

Copyright (C) 2026 Kostiantyn Halynskyi.

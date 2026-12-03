# Local HTTP API

The Swift backend runs a Swifter HTTP server on `127.0.0.1:<random-port>`
that serves the React frontend bundle and a JSON API, reachable only from
localhost.

> **Session cookie (since 0.15.131).** Every path except the static bundle
> (`/`, `/index.html`, `/assets/<file>`, `/avatar.jpg`, `/icon.svg`,
> `/favicon.ico`), the OAuth callback `/auth/callback` and `/mcp` answers
> `401` unless the request carries `Cookie: corder_session=<token>`. The
> token is random per launch and lives only in memory; the app puts it into
> the Library web view's cookie store natively (HttpOnly, SameSite=Strict)
> before the first load and never serves it over HTTP. Any local process can
> reach the port, so without it any of them could start a recording with
> Corder's permissions or read the library. Integrations use `/mcp` with
> the bearer token from `mcp.json`. See `Sources/Corder/Server/LocalSession.swift`.

> **CSRF Origin guard.** A `server.middleware` rejects any
> state-changing request (POST / PUT / PATCH / DELETE) whose `Origin`
> header is present AND is not Corder's own origin, with a `403 Forbidden`.
> Own origin means exactly `http://127.0.0.1:<port>`, `http://localhost:<port>`
> or `http://[::1]:<port>` with the server's current port (since 0.15.131;
> before, any localhost port passed). GET / HEAD, requests with no `Origin` (native
> clients), and loopback-Origin requests (the WKWebView app's own
> traffic) all pass. This closes cross-site POSTs from a browser tab to
> `start` / `stop` / `archive` / etc. while the local port is up.

> All bodies are JSON unless otherwise noted. Field names are
> `snake_case` on the wire. DTO definitions live in
> `Sources/Corder/Server/DTOs.swift`; matching TS interfaces in
> `Web/src/api.ts`.

## Static

| Method | Path                | Notes                                       |
| ------ | ------------------- | ------------------------------------------- |
| GET    | `/`                 | Serves `index.html` from the bundled web.   |
| GET    | `/index.html`       | Same.                                       |
| GET    | `/assets/:path`     | Bundled web assets (JS / CSS).              |
| GET    | `/avatar.jpg` · `/icon.svg` · `/favicon.ico` | Bundled web-root files. |

`serveAsset` and `serveRoot` are path-traversal-safe: the resolved
target URL is `standardizedFileURL`'d and must stay contained under the
assets / web root (`target.path.hasPrefix(base.path + "/")`), else
`404`. Before this guard, a `:path` segment like
`..%2f..%2fetc%2fpasswd` (Swifter splits then percent-decodes) could
read any user-readable file, including `~/.config/corder/dropbox.json`
with the Dropbox `app_secret` + refresh token.

## Meetings

| Method | Path                                    | Returns / Body                     |
| ------ | --------------------------------------- | ---------------------------------- |
| GET    | `/api/meetings`                         | `MeetingSummary[]`                 |
| GET    | `/api/meetings/:id`                     | `MeetingDetail`                    |
| DELETE | `/api/meetings/:id`                     | `200 OK`. Hard delete + Dropbox cleanup. |
| GET    | `/api/meetings/:id/transcript.txt`      | Plain text transcript.             |
| GET    | `/api/meetings/:id/transcript.md`       | Markdown transcript (title + speaker-grouped). |
| GET    | `/api/meetings/:id/transcript.json`     | JSON transcript (segments + speakers). |
| GET    | `/api/meetings/:id/audio`               | `audio.wav` (Range supported).     |
| GET    | `/api/meetings/:id/audio.m4a`           | Audio mix as compressed AAC `.m4a` (~10× smaller than the raw 32-bit `audio.wav`). Built on demand by `MediaExporter`, cached. |
| GET    | `/api/meetings/:id/video`               | `video.mov` when present (Range supported). Silent screen video; used by the in-app preview player, not offered as a standalone download. |
| GET    | `/api/meetings/:id/video-audio.mp4`     | The silent `video.mov` muxed WITH the mixed audio into one `.mp4`. Video is passthrough (no re-encode); only the audio is AAC-encoded. Built on demand by `MediaExporter`, cached. |
| GET    | `/api/meetings/:id/bundle.zip`          | ZIP of audio + video + transcript.* |
| POST   | `/api/meetings/:id/rename`              | Body `{title: string|null}`. Empty/`null` clears to the auto/date label. Also renames the on-disk recording folder to `<date> <title>` (0.15.29). |
| POST   | `/api/meetings/:id/retitle`             | Re-runs the auto-titler on an already-titled meeting and renames its folder. Returns `{title}` or `{title: "", error}` (`no transcript` / `sign_in_required` / `generation failed`). The automatic pass only titles UNTITLED meetings, so this is how an old recording picks up a titler change. |
| POST   | `/api/meetings/:id/retranscribe`        | Optimistically flips status to `transcribing`, clears segments, enqueues pipeline. |
| POST   | `/api/meetings/:id/cancel-transcription`| Cancels in-flight pipeline task; flips status to `failed`. |
| POST   | `/api/meetings/:id/summarize`           | Returns `{summary}` (cached or generated on demand). |
| POST   | `/api/meetings/:id/expected-speakers`   | Body `{count: int|null}`. `null` = auto, `0` = "just me", positive = pin. |
| POST   | `/api/meetings/:id/segments/:segid/text`    | Body `{text}`. Right-click edit of one transcript line. |
| POST   | `/api/meetings/:id/segments/:segid/speaker` | Body `{speaker_id}`. Reassign a line; target speaker must belong to the meeting. |
| POST   | `/api/meetings/:id/speakers/:sid/merge`     | Body `{into}`. Fold a speaker's lines into another, drop the source. |
| GET    | `/api/calendar/upcoming`                    | `{connected, events: UpcomingEvent[]}`. Served from the opt-in Google Calendar cache. |
| POST   | `/api/calendar/connect`                     | Opens the incremental Google Calendar OAuth (separate from sign-in). |
| POST   | `/api/meetings/:id/pin` · `/unpin`      | Pin/unpin; pinned sort to a top group. |
| POST   | `/api/meetings/:id/archive` · `/restore`| Soft-archive / un-archive (7-day bin). |
| GET    | `/api/archive`                          | `{items: ArchivedMeeting[]}` with `purge_at`. |
| GET    | `/api/meetings/:id/last-error`          | `{error: string|null}`, last quota / billing / parse error. |
| POST   | `/api/meetings/:id/speakers/:sid/rename`| Body `{name: string|null}`.        |

`POST /api/meetings/:id/summarize` accepts an optional `?force=1`
query parameter that bypasses the on-disk cache and re-asks Gemini
for a fresh Granola-style structured-markdown summary. Without
`force=1`, an existing summary is returned as-is (and the prompt
isn't even loaded). The `auto_summary` setting in `/api/settings`
controls whether the transcription pipeline runs `summarize`
automatically as soon as the transcript is ready.

### `MeetingSummary`

```ts
{
  id: string;                  // uuid
  started_at: number;          // ms epoch
  ended_at?: number;
  duration_ms?: number;
  status: "recording" | "transcribing" | "ready" | "failed";
  title?: string | null;       // auto-generated headline
  preview?: string;            // first segment text (sidebar preview)
  speaker_count: number;       // unique speakers across segments
  speaker_names?: string;      // " · " join of names of who spoke
  pinned?: boolean;
  // False = user hasn't opened this meeting in `.ready` state yet.
  // Drives the gold "unseen" title in the sidebar and the Welcome
  // (home) Recent list. Stamped to true the first time the user
  // fetches the detail endpoint on a ready row.
  viewed?: boolean;
}
```

### `MeetingDetail`

```ts
{
  id: string;
  started_at: number;
  duration_ms?: number;
  status: MeetingStatus;
  title?: string | null;
  summary?: string | null;       // structured markdown (or legacy prose)
  speakers: SpeakerDTO[];
  segments: SegmentDTO[];
  expected_other_speakers?: number | null;
  has_video?: boolean;
  // 0…1 real per-chunk transcription progress while status ===
  // "transcribing"; null otherwise. Drives the Stop-transcription
  // progress fill. Now reported for BOTH the on-device model and cloud
  // (Groq / whisper) transcription: WhisperTranscriber reports progress
  // as each chunk finishes, fed through TranscriptionProgressStore.
  transcribe_progress?: number | null;
}

SpeakerDTO  { id, label, custom_name, color_hex }
SegmentDTO  { id, speaker_id, start_ms, end_ms, text, text_boost }
```

## Recording state

| Method | Path                       | Body                                  |
| ------ | -------------------------- | ------------------------------------- |
| GET    | `/api/recording/state`     | `{active: bool, meeting_id?, started_at_ms?, stopping?}` |
| POST   | `/api/recording/start`     | Triggers `RecordingController.startRecording(source: .fullDisplay)`. Used by the menu-bar popover and the in-app button. A signed-out user at the 5-session cap (`guestAtSessionCap()`) gets the in-app sign-in modal instead of a recording. |
| POST   | `/api/recording/stop`      | Triggers `RecordingController.stopRecording()`. |

The frontend polls `/api/recording/state` once per second to drive the
live RecordingBanner card. The state is read through the lock-protected
`RecordingStateSnapshot` mirror, Swifter handlers don't need to hop
to `MainActor`.

## Account / auth

| Method | Path                     | Returns / Body                       |
| ------ | ------------------------ | ------------------------------------ |
| POST   | `/api/open-welcome`      | Opens the in-app sign-in MODAL via `AuthController.shared.present()` (SignInModal in the Library WebView). Sign-in is optional; the old native WelcomeWindow was deleted in 0.14.75 (the Library always opens, permissions are on-demand at record time). |
| GET    | `/api/account/usage`     | Guest session quota for the header "N left" counter (see below). |
| POST   | `/api/account/signout`   | Invalidates the Supabase session + clears the local token, then relaunches. |
| POST   | `/api/account/delete`    | Wipes cloud + local account state and relaunches. NOTE: the "Delete account" UI block was removed from Settings, so this route is no longer reachable from the app UI. |

`GET /api/account/usage` returns the guest 5-session cap state:

```ts
AccountUsage {
  is_guest: boolean;       // true only for a signed-out user (the cap's only audience)
  sessions_used: number;   // held meetings (library + archive, minus preroll)
  sessions_left: number;   // max(0, limit - used)
  limit: number;           // RecordingController.guestSessionLimit (5)
}
```

`GuestSessionCounter` (in `MainHeader`) polls this and renders the
"N left" badge only while `is_guest`. Signed-in users short-circuit
to `sessions_used = 0` with no DB query. At the cap, every Start path
(menu bar, in-app) offers sign-in instead of recording.

## Settings

| Method | Path                | Body                                            |
| ------ | ------------------- | ----------------------------------------------- |
| GET    | `/api/settings`     | `Settings`                                      |
| POST   | `/api/settings`     | `Settings`, partial updates accepted; returns the merged result. |

```ts
Settings {
  // ISO 639-1 code. The backend stores any string and still accepts
  // one, but as of 0.14.57 the INTERFACE is English-only: the UI
  // LangPicker was removed and i18n ships `en` only, so this field is
  // effectively dormant on the client (native `AppLanguage` defaults to
  // `en`). NOTE: this is the interface language, NOT transcription;
  // spoken-audio language stays fully multilingual via the separate
  // TRANSCRIPTION_LANGS picker in Settings (Auto-detect default).
  language?: string;
  vocabulary?: string;       // domain terms fed into the transcription prompt
  gemini_key?: string;       // write-only: POST to set; never echoed back by GET
  gemini_key_set?: boolean;  // read-only: whether a key is on disk
  // Functional toggles. Absent on POST ⇒ unchanged. Most default true; see the
  // opt-in list below for the default-OFF ones.
  notifications?: boolean;   // default OFF since 0.15.18 (+ one-time forced-off migration)
  hud_enabled?: boolean;     // "Recording equalizer" floating pill; default ON (0.15.18)
  capture_video?: boolean;   // screen video.mov (mic+system audio is always on); default OFF
  capture_video_hires?: boolean; // native-res (up to 4K) video; default OFF, sign-in-gated (0.15.25)
  capture_audio?: boolean;   // server-side master; not surfaced as a UI toggle
  auto_transcribe?: boolean; // off ⇒ recording kept .ready, transcribe on demand
  auto_title?: boolean;
  // When true (default), after auto-transcribe completes the pipeline
  // also asks the selected notes backend for a structured-markdown summary and persists it
  // on the meeting row. Frontend Summary tab then renders cached.
  auto_summary?: boolean;
  auto_chapters?: boolean;
  // telemetry is ON by default (absent ≡ on) and opt-out; launch_at_login
  // and stats_enabled are opt-in, default OFF (absent ≡ off).
  // stats_enabled shows the Welcome (home) statistics card.
  // (The Statistics settings block was removed from the Settings UI.)
  telemetry?: boolean;
  launch_at_login?: boolean;
  stats_enabled?: boolean;
  // Silent pre-roll: start capturing the instant a call is detected so
  // accepting the record offer keeps audio/video from the very start.
  // Default ON; the buffer is silent and discarded the moment the user
  // declines the offer.
  preroll?: boolean;
  meeting_whitelist?: string[]; // bundle ids: always offer to record
  meeting_blacklist?: string[]; // bundle ids: never offer
  detected_mic_apps?: string[]; // read-only: recent mic owners (UI picker)
}

`GET /api/installed-apps` → `[{ bundle, name, recent }]` (apps for the
auto-detect picker; `recent` = seen on the mic lately).
`GET /api/app-icon/:bundle` → 64 px PNG icon for that bundle.
```

Non-admin users have no ASR provider picker: they transcribe through
Groq Whisper (cloud) or the on-device WhisperKit model only. A
`transcription_provider` of `gemini` or `whisper` (OpenAI whisper-1) is
ADMIN-ONLY; a non-admin POST that pins one is coerced back to the
tier-driven default (Groq for paid, on-device for free). The model
picker is hidden for non-admins in the Settings UI. Transcription keys
are not read from disk and never echoed; every cloud call goes through
the Cloudflare Worker with the user's Supabase JWT.

### Cloudflare Worker (`corder-api`) hardening

The proxied cloud endpoints live in the Worker, not this server, but the
client depends on their contract:

- **`gemini-proxy` (`generateContent`).** A non-text part
  (`inline_data` / `inlineData` audio, or `fileData` / `fileUri`) now
  counts as admin-only transcription (`generateContentNeedsPaid`),
  closing an `inlineData` bypass where a non-admin could inline base64
  audio for free unmetered Gemini transcription. The model is pinned to
  the Flash models the app uses (`gemini-2.5-flash` +
  `gemini-2.5-flash-lite`); a free user can no longer request
  `gemini-2.5-pro`. Plus a 2 MB body cap. (Summary / Chapters stay FREE
  for all tiers by product decision; the text-only paywall is
  intentionally NOT enforced.)
- **`whisper-cleanup` (gpt-4o-mini punctuation polish).** Now pins
  `model=gpt-4o-mini`, caps `max_tokens` (16384), and strips `tools`; it
  was an unmetered, un-admin-gated passthrough to OpenAI
  chat/completions with a client-controlled model/body.
- **`/submit-logs` (unauthenticated).** Per-IP rate limit (8/hour, via
  the usage D1 table with a synthetic key), field-length caps, and
  GitHub-label sanitization on the client-controlled `app_version`.

## Sparkle / Updater

| Method | Path                  | Returns / Body                      |
| ------ | --------------------- | ----------------------------------- |
| GET    | `/api/update-status`  | `{state: "idle"|"checking"|"available"|"downloading"|"ready"|"error", target_version?, error?}` |
| POST   | `/api/update-check`   | Forces an immediate Sparkle feed check; updates `update-status`. |

The update pill in the title bar polls `/api/update-status`; clicking
it calls `/api/update-check`. The feed URL itself lives in
`Info.plist → SUFeedURL`.

## Search

| Method | Path                   | Returns                         |
| ------ | ---------------------- | ------------------------------- |
| GET    | `/api/search?q=:term`  | `SearchHit[]`                   |

```ts
SearchHit { meeting_id, segment_id, start_ms, text }
```

Powered by SQLite FTS5 (`segments_fts` virtual table). Triggers in
the v1 migration keep it in sync with `segments`.

## Notes for backend hackers

- Swifter handlers run on a Swifter-managed background pool. Anything
  that touches `MainActor` state (RecordingController, CaptureEngine,
  TranscriptionPipeline) has to hop via `Task { @MainActor in ... }`.
- The `audio` endpoint supports HTTP Range. When the local file has
  been Dropbox-archived and is gone, the handler proxies bytes from a
  Dropbox `temporary_link` with the correct `Content-Type`. **This
  blocks a Swifter worker thread** for the duration of the proxy via
  `DispatchSemaphore.wait()`, known limitation, see ARCHITECTURE.md.
- `retranscribe` flips the status row synchronously before enqueuing
  the actual pipeline so the UI sees `transcribing` on the very next
  GET.
- `cancel-transcription` calls `Task.cancel()` and writes `failed` to
  the DB synchronously; the in-flight pipeline can still run for a
  few seconds but won't write more rows because the next
  `try Task.checkCancellation()` will throw.
- Errors that surface to the user (Gemini quota, billing, parse
  failures) are stored in the lock-protected `TranscriptionErrors`
  map and read via `/api/meetings/:id/last-error`. The frontend polls
  this when a meeting goes to `failed`.

## What's deliberately not in the API

- No auth, ever, see Security model.
- No batch endpoints (`POST /api/meetings/batch-delete`), the UI
  doesn't need them and they invite footguns.
- No WebSocket / SSE, polling at 1 Hz is enough for the cardinality
  of a personal recorder. If we ever add live partial transcripts
  during recording, that's the moment to revisit.
- No GraphQL. Three endpoints would be GraphQL by accident, the rest
  REST by accident.

### Cloud privacy settings

`GET /api/settings` returns `sync_transcripts` (default true), `auto_title`
(default true) and `local_only` (default false). `POST /api/settings` accepts
optional booleans for each; omitted fields stay unchanged. Local only overrides
cloud feature settings without changing their stored values. Share requires sync.

`GET /api/news` serves the shared six-hour news cache through NetworkPolicy.
`POST /api/feedback` forwards the existing feedback JSON only when networking is
allowed. Both return no cloud data or send no request in Local only.

## Local meeting notes

`POST /api/settings` accepts optional `summary_provider` (`cloud` or `local`),
`local_llm_endpoint` (default `http://127.0.0.1:1234/v1`), `local_llm_model`
(empty selects the first loaded text model), and `local_llm_context_tokens`
(default 16384, range 4096 to 262144). Missing fields remain unchanged.
Endpoints must be loopback HTTP(S) URLs without credentials, query or fragment.
Set the context size in the app and model server to the same value.

`POST /api/settings/local-llm/test` accepts those local settings as an unsaved
probe and returns `{model}` or `{error: "local_llm_..."}`. It only lists models,
never loads one or sends a transcript. OpenAI-compatible discovery uses
`GET /v1/models`; LM Studio's optional `/api/v1/models` inventory excludes
unloaded JIT entries. Native Ollama discovery uses `GET /api/ps`.
An explicitly configured model is sent directly during generation.

Summary and chapters routes retain their existing response formats and cache.
Local generation requires no account or paid tier. Local only forces the local
backend even when the stored provider is cloud. Local failures use HTTP 200
with a `local_llm_...` error code, including an upstream local HTTP 403; they
must render the error card, never sign-in or Upgrade. Input saturation raises
`local_llm_context_truncated` rather than saving potentially incomplete notes.
No local failure retries through the cloud. Prompts name the ASR meeting
language directly, using the persisted `detected_meeting_lang` for manual jobs.

The transport follows the [Ollama chat API](https://docs.ollama.com/api/chat)
and [LM Studio model API](https://lmstudio.ai/docs/developer/rest/list).

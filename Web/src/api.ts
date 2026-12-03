export type MeetingStatus = "recording" | "transcribing" | "ready" | "failed";

export interface MeetingSummary {
  id: string;
  started_at: number;
  ended_at?: number;
  duration_ms?: number;
  status: MeetingStatus;
  /** Auto-generated headline (transcript language). Falls back to the
   *  date label in the UI when absent. */
  title?: string | null;
  preview?: string;
  speaker_count: number;
  /** "Speaker 2 · Влад" etc., joined names of who actually spoke. */
  speaker_names?: string;
  /** null = recorded in Corder; "import" = dropped file; "mcp" = a file an
   *  AI assistant handed over. Drives the blue ready dot in the sidebar. */
  source?: "import" | "mcp" | null;
  /** Pinned sessions sort to a group at the very top with a gold title. */
  pinned?: boolean;
  /** False = the user hasn't opened this meeting yet; drives the
   *  "unseen" gold title styling in the sidebar + Recent. */
  viewed?: boolean;
}

export interface SpeakerDTO {
  id: string;
  label: string;
  custom_name?: string | null;
  color_hex?: string | null;
}

export interface SegmentDTO {
  id: number;
  speaker_id: string;
  start_ms: number;
  end_ms: number;
  text: string;
  text_boost?: string | null;
}

export interface MeetingDetail {
  id: string;
  started_at: number;
  duration_ms?: number;
  status: MeetingStatus;
  title?: string | null;
  summary?: string | null;
  speakers: SpeakerDTO[];
  segments: SegmentDTO[];
  expected_other_speakers?: number | null;
  /// Set by the backend when video.mov is on disk locally or
  /// archived to Dropbox. The RightPanel uses it to decide
  /// whether to render the screen-capture preview above the audio.
  has_video?: boolean;
  /// True when a playable audio file exists on disk (mix, mic, or archived).
  /// The player's Play button gates on this, not on duration_ms.
  has_audio?: boolean;
  /// A trim kept the original recording; it can be restored.
  trimmed?: boolean;
  /// JSON-encoded `[{start_ms, title}]`, Chapters tab. May be
  /// absent on rows that haven't been auto-chaptered yet.
  chapters?: string | null;
  /// Unix-ms timestamp the backend pipeline first moved the meeting
  /// into `transcribing`. The Transcribing banner uses it for the
  /// inline elapsed counter so it reflects real backend work, not
  /// the moment the user opened MeetingView.
  transcribing_started_at?: number | null;
  /// Real transcription progress 0…1 while transcribing; null otherwise.
  transcribe_progress?: number | null;
  /// Pipeline step while transcribing: audio | transcribing | checking | polishing | speakers | saving.
  transcribe_stage?: string | null;
  model_download_progress?: number | null;
  /// True during the silent post-download "preparing" phase (tokenizer
  /// staging + one-time ANE compile). Progress is pinned at 0.99 then, so
  /// the banner shows "Preparing model…" instead of a stuck "· 99%".
  model_preparing?: boolean | null;
}

export interface UsageBucket {
  used_seconds: number;
  /// `null` = unlimited (no cap drawn; bar renders a shimmer).
  limit_seconds: number | null;
}

export interface Usage {
  plan: "free" | "pro" | "max";
  advanced: UsageBucket;
  local: UsageBucket;
  resets_at_ms: number;
}

export async function getUsage(): Promise<Usage> {
  const r = await fetch("/api/usage");
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return r.json();
}

/// Send the tail of /tmp/corder.log (last ~2000 lines) to the
/// maintainer through the Cloudflare Worker → Resend pipeline.
/// Backend attaches the signed-in user's email + Corder version
/// + macOS version; the user doesn't have to type anything.
export async function hasBugEvents(): Promise<boolean> {
  try {
    const r = await fetch("/api/has-bug-events", { cache: "no-store" });
    if (!r.ok) return false;
    const j = await r.json();
    return !!j.has;
  } catch { return false; }
}

export interface AccountUsage {
  /// True for a signed-out user, the only one the session cap applies to.
  is_guest: boolean;
  /// Sessions the guest currently holds (library + archive).
  sessions_used: number;
  /// Remaining slots before Start switches to "sign in".
  sessions_left: number;
  /// The cap (5 today).
  limit: number;
}

/// Guest session quota for the header "N left" counter. Returns null on any
/// failure so the counter simply doesn't render (never blocks the header).
export async function getAccountUsage(): Promise<AccountUsage | null> {
  try {
    const r = await fetch("/api/account/usage", { cache: "no-store" });
    if (!r.ok) return null;
    return (await r.json()) as AccountUsage;
  } catch { return null; }
}

export async function submitLogs(): Promise<void> {
  const r = await fetch("/api/submit-logs", { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

/// Opens the native Welcome wizard at the sign-in step. The
/// frontend has no auth surface of its own, the wizard owns it.
export async function openWelcome(): Promise<void> {
  await fetch("/api/open-welcome", { method: "POST" });
}

/// Reveal the recordings folder (all meetings' audio + video) in Finder.
export async function openRecordingsFolder(): Promise<void> {
  await fetch("/api/open-recordings-folder", { method: "POST" });
}

export async function listMeetings(): Promise<MeetingSummary[]> {
  const r = await fetch("/api/meetings");
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return r.json();
}

export async function getMeeting(id: string): Promise<MeetingDetail> {
  const r = await fetch(`/api/meetings/${id}`);
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return r.json();
}

export async function getTranscriptText(id: string): Promise<string> {
  const r = await fetch(`/api/meetings/${id}/transcript.txt`);
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return r.text();
}

export async function renameSpeaker(meetingId: string, speakerId: string, name: string | null): Promise<void> {
  const r = await fetch(`/api/meetings/${meetingId}/speakers/${speakerId}/rename`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ name }),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export async function editSegmentText(meetingId: string, segmentId: number, text: string): Promise<void> {
  const r = await fetch(`/api/meetings/${meetingId}/segments/${segmentId}/text`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ text }),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export async function reassignSegment(meetingId: string, segmentId: number, speakerId: string): Promise<void> {
  const r = await fetch(`/api/meetings/${meetingId}/segments/${segmentId}/speaker`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ speaker_id: speakerId }),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export async function mergeSpeaker(meetingId: string, fromSpeakerId: string, intoSpeakerId: string): Promise<void> {
  const r = await fetch(`/api/meetings/${meetingId}/speakers/${fromSpeakerId}/merge`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ into: intoSpeakerId }),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export async function deleteMeeting(id: string): Promise<void> {
  const r = await fetch(`/api/meetings/${id}`, { method: "DELETE" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

// ── Upcoming meetings (calendar) ──────────────────────────────────
// The forward-looking mirror of the Recent list: events pulled from
// the user's connected calendar. `connected` is false until the user
// grants calendar access, which drives the "Connect calendar" empty
// state vs the "no meetings in the next 30 days" one.
export interface UpcomingEvent {
  id: string;
  title: string;
  start_ms: number;
  end_ms?: number | null;
  attendees?: number | null;
  /** Meeting platform slug if detectable from the event link: "zoom" | "meet" | "teams". */
  platform?: string | null;
  /** Conferencing join URL, when the event carries one. */
  join_url?: string | null;
}
export interface UpcomingResponse {
  connected: boolean;
  events: UpcomingEvent[];
}
export async function getUpcoming(): Promise<UpcomingResponse> {
  const r = await fetch(`/api/calendar/upcoming`);
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return r.json();
}
/// Opt-in: opens the incremental Google Calendar OAuth in the browser.
/// Returns immediately; the caller polls `getUpcoming` until `connected`.
export async function connectCalendar(): Promise<void> {
  const r = await fetch(`/api/calendar/connect`, { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export async function archiveMeeting(id: string): Promise<void> {
  const r = await fetch(`/api/meetings/${id}/archive`, { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export async function restoreMeeting(id: string): Promise<void> {
  const r = await fetch(`/api/meetings/${id}/restore`, { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export async function pinMeeting(id: string, pinned: boolean): Promise<void> {
  const r = await fetch(`/api/meetings/${id}/${pinned ? "pin" : "unpin"}`, { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

/** Set a custom title. Empty string clears it back to the auto/date label. */
export async function renameMeeting(id: string, title: string): Promise<void> {
  const r = await fetch(`/api/meetings/${id}/rename`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ title }),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export interface ArchivedMeeting {
  id: string;
  started_at: number;
  duration_ms?: number;
  archived_at: number;
  /** When the row will be hard-deleted (ms epoch). archived_at + 7 days. */
  purge_at: number;
}

export async function listArchive(): Promise<ArchivedMeeting[]> {
  const r = await fetch("/api/archive");
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  const j = await r.json();
  return (j.items ?? []) as ArchivedMeeting[];
}

/// Cuts an un-transcribed session down to one range (deletes the rest on
/// disk), then transcribes it.
export async function trimRecording(id: string, startMs: number, endMs: number): Promise<void> {
  const r = await fetch(`/api/meetings/${id}/trim`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ start_ms: Math.round(startMs), end_ms: Math.round(endMs) }),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

/// Undo a trim: the original recording comes back, the trimmed transcript goes.
export async function untrimRecording(id: string): Promise<void> {
  const r = await fetch(`/api/meetings/${id}/untrim`, { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export async function retranscribe(id: string): Promise<void> {
  const r = await fetch(`/api/meetings/${id}/retranscribe`, { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

/// Re-run the auto-titler on an already-titled meeting. The automatic pass
/// skips a meeting that has a name, so this is the only way to pick up a
/// titler improvement on old recordings.
export async function retitle(id: string): Promise<string> {
  const r = await fetch(`/api/meetings/${id}/retitle`, { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  const d = (await r.json()) as { title?: string; error?: string };
  if (d.error || !d.title) throw new Error(d.error || "generation failed");
  return d.title;
}

/// Create a public share link for a meeting. The backend verifies the
/// transcript is in the cloud, uploads the compact audio, and records the
/// share via the Worker; returns the public URL. Throws with a user-facing
/// message on any failure (surfaced in the Share modal).
///
/// `clip` shares only a time range (ms from the meeting start): the audio is
/// cut to it and the transcript trimmed, so the recipient gets exactly that
/// slice. Omit it to share the whole meeting.
export async function shareMeeting(
  id: string,
  clip?: { startMs: number; endMs: number },
): Promise<{ url: string; video: boolean }> {
  // The backend does a verified push + audio upload + Worker call and blocks up
  // to 60s. Give the fetch its own ceiling so a wedged connection surfaces as a
  // retryable error instead of an endless "Creating link…" spinner.
  const ctrl = new AbortController();
  const timer = window.setTimeout(() => ctrl.abort(), 65000);
  try {
    const r = await fetch(`/api/meetings/${id}/share`, {
      method: "POST",
      headers: clip ? { "Content-Type": "application/json" } : undefined,
      body: clip ? JSON.stringify({ clip_start_ms: clip.startMs, clip_end_ms: clip.endMs }) : undefined,
      signal: ctrl.signal,
    });
    const j = (await r.json().catch(() => ({}))) as { ok?: boolean; url?: string; error?: string; video?: boolean };
    if (!r.ok || !j.ok || !j.url) throw new Error(j.error || `HTTP ${r.status}`);
    return { url: j.url, video: !!j.video };
  } finally {
    window.clearTimeout(timer);
  }
}

/// The share's screen video uploads in the background after the link exists.
/// `none` = no video, or video sharing is unavailable.
export interface ShareVideoStatus {
  state: "preparing" | "uploading" | "done" | "failed" | "none";
  progress?: number;
  error?: string;
}

export async function shareVideoStatus(
  id: string,
  clip?: { startMs: number; endMs: number },
): Promise<ShareVideoStatus> {
  const q = clip ? `?clip_start_ms=${clip.startMs}&clip_end_ms=${clip.endMs}` : "";
  const r = await fetch(`/api/meetings/${id}/share/video${q}`);
  if (!r.ok) return { state: "none" };
  return (await r.json()) as ShareVideoStatus;
}

/// Returns the cached summary or generates one on the spot (the
/// backend blocks on the Gemini call, so this request can take a few
/// seconds the first time per meeting). Pass `force=true` to skip the
/// cache and regenerate from scratch.
export async function summarize(id: string, force = false): Promise<string> {
  const url = force
    ? `/api/meetings/${id}/summarize?force=1`
    : `/api/meetings/${id}/summarize`;
  const r = await fetch(url, { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  const j = await r.json();
  if (j.error || !j.summary) throw new Error(j.error || "no summary");
  return j.summary as string;
}

/// On-demand Loom-style chapter generation. Server returns the raw
/// JSON string we persist in `meetings.chapters` so the frontend can
/// `parse(detail.chapters)` the same way the auto-generated path
/// surfaces it.
export async function generateChapters(id: string, force = false): Promise<string> {
  const url = force
    ? `/api/meetings/${id}/chapters?force=1`
    : `/api/meetings/${id}/chapters`;
  const r = await fetch(url, { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  const j = await r.json();
  if (j.error || !j.chapters) throw new Error(j.error || "no chapters");
  return j.chapters as string;
}

/// Test-mode tier flip. Server forwards to the Cloudflare Worker
/// which calls Supabase admin to set `app_metadata.tier` for the
/// signed-in user, then refreshes the local session so the new tier
/// shows up immediately. Used by the Settings → General test block.
/// In-app news item the Dashboard banner surfaces over "Ready when
/// you are." Pulled from the Cloudflare Worker so we can ship
/// announcements (survey invites, release call-outs, …) without
/// pushing a new app build. `audience` filters which tier sees the
/// item; `dismissible` lets the user kill it from localStorage
/// permanently (banner ids are stored in `corder.news.dismissed`).
export type NewsAction = "open_url" | "open_settings" | "dismiss";

export interface NewsItem {
  id: string;
  title: string;
  body?: string;
  cta_label?: string;
  cta_url?: string;
  cta_action?: NewsAction;
  secondary_label?: string;
  secondary_action?: NewsAction;
  audience?: "all" | "free" | "paid" | "pro" | "max";
  dismissible?: boolean;
}

export async function getNews(): Promise<NewsItem[]> {
  try {
    const r = await fetch("/api/news", { cache: "no-store" });
    if (!r.ok) return [];
    const j = await r.json();
    if (!Array.isArray(j.items)) return [];
    return (j.items as NewsItem[]).filter((it) => !!it.id && !!it.title);
  } catch { return []; }
}

export async function setTestTier(tier: "free" | "pro" | "max"): Promise<string> {
  const r = await fetch("/api/billing/test-set-tier", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ tier }),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  const j = await r.json();
  if (!j.ok) throw new Error(j.error ?? "tier change failed");
  return (j.tier as string) ?? tier;
}

export async function cancelTranscription(id: string): Promise<void> {
  const r = await fetch(`/api/meetings/${id}/cancel-transcription`, { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export async function getLastError(id: string): Promise<string | null> {
  const r = await fetch(`/api/meetings/${id}/last-error`);
  if (!r.ok) return null;
  const j = await r.json();
  return (j.error as string | null) ?? null;
}

export async function setExpectedSpeakers(id: string, count: number | null): Promise<void> {
  const r = await fetch(`/api/meetings/${id}/expected-speakers`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ count }),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export interface RecordingState {
  active: boolean;
  meeting_id?: string;
  started_at_ms?: number;
  stopping?: boolean;
}

export async function getRecordingState(): Promise<RecordingState> {
  const r = await fetch("/api/recording/state");
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return r.json();
}

export async function stopRecordingNow(): Promise<void> {
  const r = await fetch("/api/recording/stop", { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

export async function startRecordingNow(): Promise<void> {
  const r = await fetch("/api/recording/start", { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

/// Ask macOS for Screen Recording (the ghost-video CTA). The native side
/// enables screen video, registers Corder with the OS, and opens the Settings
/// pane. No-op outside the WKWebView host (dev browser).
export function requestScreenRecording(): void {
  const w = window as Window & { corderRequestScreenRecording?: () => void };
  w.corderRequestScreenRecording?.();
}

export interface Settings {
  /// All locales the LangPicker can show. Untranslated locales fall
  /// back to English at runtime (see `pickStrings` in i18n.ts), the
  /// backend just stores the code, no translation work needed here.
  language?: string;
  vocabulary?: string;
  /** write-only: send a new Gemini key. Never returned by GET. */
  gemini_key?: string;
  /** read-only: whether a key is on disk. */
  gemini_key_set?: boolean;
  /** Functional toggles. Absent ⇒ unchanged on POST; default true. */
  notifications?: boolean;
  /** floating recording HUD (the live equalizer pill); default on. */
  hud_enabled?: boolean;
  capture_video?: boolean;
  /** record screen video at native resolution (up to 4K) instead of the small
   *  default. Opt-in + sign-in-gated; the toggle is only shown to a signed-in
   *  user with screen video on. */
  capture_video_hires?: boolean;
  /** read-only: macOS Screen Recording currently granted to Corder. Video
   *  capture is unavailable (ghosted) until this is true. */
  screen_recording_granted?: boolean;
  /** read-only: Terminal command that connects Claude Code to Corder (MCP). */
  mcp_command?: string;
  /** mic+system are one switch server-side (dual-track invariant). */
  capture_audio?: boolean;
  auto_transcribe?: boolean;
  auto_title?: boolean;
  sync_transcripts?: boolean;
  local_only?: boolean;
  summary_provider?: "cloud" | "local";
  local_llm_endpoint?: string;
  local_llm_model?: string;
  local_llm_context_tokens?: number;
  auto_summary?: boolean;
  auto_chapters?: boolean;
  /** Dashboard statistics block visibility (paid-only toggle, default off). */
  stats_enabled?: boolean;
  /** Silent pre-roll: start capturing on call detection (opt-in, default off). */
  preroll?: boolean;
  /** register Corder as a login item (launch on boot). */
  launch_at_login?: boolean;
  /** forced transcription language (ISO-639-1, e.g. "ru"); "" = auto. */
  transcription_language?: string;
  telemetry?: boolean;
  /** automatic updates: silent background download + install on next quit. */
  auto_update?: boolean;
  /** user-managed bundle ids for the call auto-detector. */
  meeting_whitelist?: string[];
  meeting_blacklist?: string[];
  /** read-only: bundle ids recently seen owning the mic. */
  detected_mic_apps?: string[];
  /** Preferred mic input device, stored as the stable Core Audio UID.
   *  Empty string / null = "use system default". */
  mic_device_uid?: string | null;
  /** read-only: discoverable input devices (current system default first). */
  audio_input_devices?: AudioInputDevice[];
  /** Paddle-issued licence key the user pasted into the Welcome wizard.
   *  Empty / null = Free tier. */
  licence_key?: string | null;
  /** Display name from the sign-in provider. Shown as the top line in
   *  the profile popover header. */
  user_name?: string | null;
  /** Email used to sign in. Shown under the name in the profile
   *  popover header. */
  user_email?: string | null;
  /** read-only: server-derived "this licence currently looks Pro" flag.
   *  Free tier when false. */
  is_pro?: boolean;
  /** read-only: account carries the admin role (`app_metadata.role ==
   *  "admin"`), mirrored from the Supabase session. Drives the blue
   *  profile avatar. Display-only, never a privilege grant. */
  is_admin?: boolean;
  /** read-only: paid-tier ladder rung. `free` = baseline, `pro` = paying
   *  customer, `max` = top-tier unlimited bundle. Drives the profile
   *  tier badge styling and the Sidebar Upgrade-card visibility. */
  tier?: "free" | "pro" | "max";
  /** read-only: has the user finished the Welcome wizard at least once?
   *  AppDelegate uses this to decide whether to auto-open the wizard
   *  on launch. The wizard's final step flips it. */
  onboarding_completed?: boolean;
  /** ASR provider override. `"auto"` = no override, use the tier
   *  default (Free → whisperLocal, Pro/Max → whisper). The three
   *  concrete values map 1:1 to the Swift `TranscriptionProvider`
   *  rawValues. POST `"auto"` to clear the override. */
  transcription_provider?: "auto" | "gemini" | "whisper" | "groq" | "whisperLocal";
  /** read-only: is the *currently picked* WhisperKit variant fully
   *  downloaded? Convenience flag, per-variant state lives in
   *  `whisper_local_models`. */
  whisper_local_model_ready?: boolean;
  /** Picked Whisper Local variant id (e.g. "openai_whisper-large-v3_turbo").
   *  Persists across launches; POST the same field to switch. */
  whisper_local_variant?: string;
  /** Upsell-dismiss timestamps keyed by upsell kind ("speed", "best",
   *  "unlimited"). Stored as a JSON string on the native side because
   *  `UserDefaults` is the only persistent storage we trust across
   *  launches (WKWebView localStorage gets wiped if the listening
   *  port rotates, Костя's case). Empty / absent = no snooze. */
  upsell_snooze?: string;
  /** Per-variant catalogue with ready/progress state. The picker
   *  renders this directly; the DownloadButton under the picker reads
   *  the currently picked entry to decide between idle / Download /
   *  Progress states. */
  whisper_local_models?: WhisperLocalModel[];
  /** read-only: is this Mac Apple Silicon? WhisperKit's Core ML
   *  artefacts are arm64-only; the picker still surfaces the option
   *  on Intel but the pipeline falls back to cloud at runtime. */
  apple_silicon?: boolean;
}

/** One installable WhisperKit variant the user can pick. */
export interface WhisperLocalModel {
  id: string;
  label: string;
  size_label: string;
  size_mb: number;
  ready: boolean;
  /** 0.0–1.0 while WhisperKit is fetching this variant; absent when
   *  no download is in flight. */
  progress?: number | null;
}

/** Start an async download for a Whisper Local variant. Returns the
 *  freshly-snapshot Settings (progress entry will be present on
 *  subsequent polls). Idempotent: a variant already on disk no-ops. */
export async function downloadWhisperLocal(id: string): Promise<Settings> {
  const r = await fetch("/api/whisper-local/download", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ id }),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return r.json();
}

export interface AudioInputDevice {
  uid: string;
  name: string;
  manufacturer?: string | null;
  /** "BuiltIn" / "USB" / "Bluetooth" / "Virtual" / "Aggregate" / "Continuity" / etc. */
  transport?: string | null;
  is_system_default: boolean;
}

export async function getSettings(): Promise<Settings> {
  const r = await fetch("/api/settings");
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return r.json();
}

export async function setSettings(s: Settings): Promise<Settings> {
  const r = await fetch("/api/settings", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(s),
  });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  const fresh: Settings = await r.json();
  window.dispatchEvent(new CustomEvent<Settings>("corder-settings-updated", { detail: fresh }));
  return fresh;
}

export interface InstalledApp {
  bundle: string;
  name: string;
  /** Corder has seen this app own the mic recently. */
  recent: boolean;
}

export async function getInstalledApps(): Promise<InstalledApp[]> {
  const r = await fetch("/api/installed-apps");
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return r.json();
}

export function appIconSrc(bundle: string): string {
  return `/api/app-icon/${encodeURIComponent(bundle)}`;
}

export function audioSrc(id: string): string {
  return `/api/meetings/${id}/audio`;
}

export function videoSrc(id: string): string {
  return `/api/meetings/${id}/video`;
}

/// Download-only: the screen video muxed WITH the mixed audio into one
/// .mp4 (video passthrough, AAC audio). `videoSrc` above stays the
/// silent stream the in-app preview player uses.
export function videoWithAudioSrc(id: string): string {
  return `/api/meetings/${id}/video-audio.mp4`;
}

/// Download-only: the audio mix as compressed AAC .m4a (the playback
/// `audioSrc` serves the raw .wav the scrubber needs for instant seeks).
export function audioM4ASrc(id: string): string {
  return `/api/meetings/${id}/audio.m4a`;
}

export function transcriptSrc(id: string): string {
  return `/api/meetings/${id}/transcript.txt`;
}

export function transcriptMdSrc(id: string): string {
  return `/api/meetings/${id}/transcript.md`;
}

export function transcriptJsonSrc(id: string): string {
  return `/api/meetings/${id}/transcript.json`;
}

export function bundleSrc(id: string): string {
  return `/api/meetings/${id}/bundle.zip`;
}

export interface UpdateStatus { available: boolean; version?: string }

export async function getUpdateStatus(): Promise<UpdateStatus> {
  const r = await fetch("/api/update-status");
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return r.json();
}

export async function triggerUpdateCheck(): Promise<void> {
  const r = await fetch("/api/update-check", { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

/** Clears the local account state (licence key, display name, tier)
 *  and resets `onboardingCompleted` so the Welcome wizard re-opens on
 *  next launch / window load. There is no server session to invalidate
 *  yet; this is purely a local-state reset that happens on the Swift
 *  side via `AppSettings.setLicenceKey(nil)` etc. */
export async function signOut(): Promise<void> {
  const r = await fetch("/api/account/signout", { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}

/** Hard delete, wipes every meeting / speaker / segment / summary /
 *  audio file owned by the signed-in user from Supabase + local
 *  state, then relaunches the app on the Welcome wizard. GDPR
 *  "right to be forgotten" path. */
export async function deleteAccount(): Promise<void> {
  const r = await fetch("/api/account/delete", { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
}


/** "Archive old sessions?" nudge, see StorageAdvice.swift. */
export interface StorageAdvice {
  warn: boolean;
  total_bytes: number;
  free_bytes: number;
  old_count: number;
  old_bytes: number;
  older_than_days: number;
}

export async function getStorageAdvice(): Promise<StorageAdvice | null> {
  try {
    const r = await fetch("/api/storage-advice");
    return r.ok ? r.json() : null;
  } catch { return null; }
}

export async function archiveOldSessions(): Promise<number> {
  const r = await fetch("/api/storage-advice/archive-old", { method: "POST" });
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  return (await r.json()).archived ?? 0;
}

export async function dismissStorageAdvice(): Promise<void> {
  await fetch("/api/storage-advice/dismiss", { method: "POST" });
}

export async function testLocalLLM(settings: Settings): Promise<string> {
  const response = await fetch("/api/settings/local-llm/test", {
    method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(settings),
  });
  const result = await response.json();
  if (!response.ok || result.error || !result.model) throw new Error(result.error || "local_llm_request_failed");
  return result.model as string;
}

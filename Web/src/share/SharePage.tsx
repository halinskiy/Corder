import React from "react";
import { Loader2 } from "lucide-react";
import { ShareTranscript } from "./ShareTranscript";
import { ShareSummary } from "./ShareSummary";
import { ShareChapters } from "./ShareChapters";
import { SharePlayer } from "./SharePlayer";
import { ShareVideo } from "./ShareVideo";
import { ShareGate } from "./ShareGate";
import { ShareDownload } from "./ShareDownload";
import { ShareExport } from "./ShareExport";
import { ShareSearch } from "./ShareSearch";
import { formatDuration } from "../format";
import { fetchShare, tokenFromLocation, ShareGone, type Share } from "./shareApi";

type Tab = "transcript" | "summary" | "chapters";

const DOWNLOAD_URL = "https://getcorder.com";

/// The public share page.
///
/// A document, not an app window. The page is a canvas — the landing's dot-grid
/// and blobs — and on it sits a single sheet carrying the transcript, the way a
/// Google Doc sits on its own backdrop. Everything else is pinned to a corner
/// and never touches the reading column:
///
///   top-left      the brand mark. There is no nav bar: on a page whose whole
///                 job is to be read, a marketing strip competes with the text.
///   bottom-left   the audio, fixed, so any moment of the meeting is playable
///                 while reading any part of it.
///   bottom-right  the download orb — the landing's own CorderPresence orb
///                 (state B of its morph): same 56px, same accent, same icon,
///                 same hover. Its mirror on the landing is the cookie circle,
///                 which is why the audio takes that side.
///
/// Earlier cuts built this as an app window with tabs and rails, and it kept
/// fighting itself. A shared meeting is a document, and a document wants a page.
export function SharePage() {
  const [share, setShare] = React.useState<Share | null>(null);
  const [state, setState] = React.useState<"loading" | "ready" | "gone" | "error">("loading");
  const [currentTimeSec, setCurrentTimeSec] = React.useState(0);
  const [query, setQuery] = React.useState("");
  const [readingMs, setReadingMs] = React.useState(0);
  const [tab, setTab] = React.useState<Tab>("transcript");
  const mediaRef = React.useRef<HTMLMediaElement>(null);
  const [videoFailed, setVideoFailed] = React.useState(false);

  React.useEffect(() => {
    const token = tokenFromLocation();
    if (!token) { setState("gone"); return; }
    let alive = true;
    fetchShare(token)
      .then((s) => { if (alive) { setShare(s); setState("ready"); } })
      .catch((e) => { if (alive) setState(e instanceof ShareGone ? "gone" : "error"); });
    return () => { alive = false; };
  }, []);

  // The link was opened while the owner's video was still uploading: check
  // every 15 s (for at most 30 min) and swap the video in once it lands,
  // carrying over the audio's position and play state.
  const pendingUrl = share?.videoPendingUrl ?? null;
  const [resumeAt, setResumeAt] = React.useState<{ sec: number; play: boolean } | null>(null);
  React.useEffect(() => {
    if (!pendingUrl) return;
    let tries = 0;
    const id = window.setInterval(async () => {
      if (++tries > 120) { window.clearInterval(id); return; }
      const r = await fetch(pendingUrl, { method: "HEAD" }).catch(() => null);
      if (!r || !r.ok) return;
      window.clearInterval(id);
      const a = mediaRef.current;
      setResumeAt(a ? { sec: a.currentTime, play: !a.paused } : null);
      setShare((s) => (s ? { ...s, videoUrl: pendingUrl, videoPendingUrl: null } : s));
    }, 15000);
    return () => window.clearInterval(id);
  }, [pendingUrl]);

  const seek = (sec: number) => {
    const a = mediaRef.current;
    if (!a) return;
    try { a.currentTime = sec; void a.play(); } catch { /* not seekable yet */ }
  };

  if (state === "loading") {
    return (
      <div className="sp-page sp-page--center">
        <Loader2 size={22} strokeWidth={2.5} className="sp-spin" aria-hidden />
      </div>
    );
  }

  if (state === "gone" || state === "error" || !share) {
    const gone = state === "gone";
    return (
      <div className="sp-page sp-page--center">
        <Atmosphere />
        <div className="sp-notice">
          <h1 className="sp-notice-title">
            {gone ? "This link has expired" : "Something went wrong"}
          </h1>
          <p className="sp-notice-body">
            {gone
              ? "Shared links last 30 days. Ask whoever sent it for a fresh one."
              : "The link could not be loaded. Try again in a moment."}
          </p>
          <a className="sp-cta sp-cta--primary" href={DOWNLOAD_URL}>Get Corder</a>
        </div>
      </div>
    );
  }

  const { detail, chapters, ownerName, audioUrl } = share;
  const videoUrl = videoFailed ? null : share.videoUrl;
  const started = new Date(detail.started_at);
  const q = query.trim().toLowerCase();
  const matchCount = q ? detail.segments.filter((s) => s.text.toLowerCase().includes(q)).length : null;

  // Tabs only appear when there's a second surface to switch to. A share with
  // just a transcript stays the plain document it always was.
  const hasSummary = !!detail.summary && detail.summary.trim().length > 0;
  const hasChapters = chapters.length > 0;
  const showTabs = hasSummary || hasChapters;
  // Guard against a stale tab if the active surface has no content.
  const activeTab: Tab =
    (tab === "summary" && !hasSummary) || (tab === "chapters" && !hasChapters) ? "transcript" : tab;

  return (
    <div className="sp-page">
      <Atmosphere />
      <ShareGate ownerName={ownerName} downloadUrl={DOWNLOAD_URL} />

      <a className="sp-brand" href={DOWNLOAD_URL} aria-label="Corder">
        <img src="/brand-mark-256.png" width={56} height={56} alt="" />
      </a>

      <div className="sp-tools">
        <ShareSearch query={query} onQuery={setQuery} count={matchCount} />
        <ShareExport detail={detail} audioUrl={audioUrl} />
      </div>

      <main className="sp-sheet-wrap">
        <article className="sp-sheet">
          <header className={"sp-doc-head" + (showTabs ? " sp-doc-head--tabbed" : "")}>
            <h1 className="sp-doc-title">{detail.title || "Untitled meeting"}</h1>
            <p className="sp-doc-meta">
              {started.toLocaleDateString("en-GB", { day: "numeric", month: "long", year: "numeric" })}
              <i aria-hidden />
              {formatDuration(detail.duration_ms ?? 0)}
              {detail.speakers.length > 0 && (
                <>
                  <i aria-hidden />
                  {detail.speakers.length} {detail.speakers.length === 1 ? "speaker" : "speakers"}
                </>
              )}
              {ownerName && (
                <>
                  <i aria-hidden />
                  <span className="sp-doc-by">shared by {ownerName}</span>
                </>
              )}
            </p>
          </header>

          {videoUrl && (
            <ShareVideo
              videoRef={mediaRef as React.RefObject<HTMLVideoElement>}
              src={videoUrl}
              resumeAt={resumeAt}
              onFailed={() => setVideoFailed(true)}
            />
          )}

          {showTabs && (
            <nav className="sp-tabs" aria-label="Sections">
              <button
                type="button"
                className={"sp-tab" + (activeTab === "transcript" ? " is-active" : "")}
                onClick={() => setTab("transcript")}
              >
                Transcript
              </button>
              {hasSummary && (
                <button
                  type="button"
                  className={"sp-tab" + (activeTab === "summary" ? " is-active" : "")}
                  onClick={() => setTab("summary")}
                >
                  Summary
                </button>
              )}
              {hasChapters && (
                <button
                  type="button"
                  className={"sp-tab" + (activeTab === "chapters" ? " is-active" : "")}
                  onClick={() => setTab("chapters")}
                >
                  Chapters
                </button>
              )}
            </nav>
          )}

          {/* Transcript stays mounted (display-toggled) so its scroll position
              and the reading-minimap survive a tab flip, exactly like the app's
              left column. Summary / Chapters are cheap, mounted only when live. */}
          <div style={{ display: activeTab === "transcript" ? "block" : "none" }}>
            <ShareTranscript
              detail={detail}
              currentTimeSec={currentTimeSec}
              onSeek={seek}
              query={query}
              onReading={setReadingMs}
            />
          </div>
          {hasSummary && activeTab === "summary" && (
            <ShareSummary markdown={detail.summary!} />
          )}
          {hasChapters && activeTab === "chapters" && (
            <ShareChapters chapters={chapters} currentTimeSec={currentTimeSec} onSeek={seek} />
          )}
        </article>
      </main>

      <SharePlayer
        mediaRef={mediaRef}
        audioUrl={audioUrl}
        hasVideo={!!videoUrl}
        durationMs={detail.duration_ms ?? 0}
        currentTimeSec={currentTimeSec}
        onTimeUpdate={setCurrentTimeSec}
        onSeek={seek}
        detail={detail}
        readingMs={readingMs}
      />

      <ShareDownload downloadUrl={DOWNLOAD_URL} ownerName={ownerName} />
    </div>
  );
}

/// The landing's hero atmosphere: two un-blurred blobs (blur + animation were
/// dropped there in May, when six animated blurred fills pinned Speed Index at
/// 12.9s) under a masked dot-grid.
function Atmosphere() {
  return (
    <div className="sp-atmos" aria-hidden>
      <span className="sp-blob sp-blob--tr" />
      <span className="sp-blob sp-blob--bl" />
      <div className="sp-dots" />
    </div>
  );
}

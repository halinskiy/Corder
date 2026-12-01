import React from "react";

/// The screen video, at the top of the sheet.
///
/// It is the page's media element when present: the bottom dock scrubs it,
/// transcript lines seek it, exactly as they drive the audio otherwise. Click
/// toggles play, double-click or the corner button goes fullscreen (the
/// browser's own player there, with its own timeline). Scrolled out of view
/// while playing, the frame floats in the corner above the dock so the picture
/// stays in sight while reading; pausing puts it back.
export function ShareVideo({
  videoRef, src, resumeAt, onFailed,
}: {
  videoRef: React.RefObject<HTMLVideoElement>;
  src: string;
  /// Swapped in mid-listen: continue from the audio's position.
  resumeAt?: { sec: number; play: boolean } | null;
  /// The video can't play (unsupported, gone): the page falls back to audio.
  onFailed: () => void;
}) {
  const boxRef = React.useRef<HTMLDivElement>(null);
  const [playing, setPlaying] = React.useState(false);
  const [inView, setInView] = React.useState(true);
  const [ratio, setRatio] = React.useState(16 / 9);

  React.useEffect(() => {
    const box = boxRef.current;
    if (!box || typeof IntersectionObserver === "undefined") return;
    const io = new IntersectionObserver(([e]) => setInView(e.intersectionRatio > 0.25), {
      threshold: [0, 0.25, 0.5],
    });
    io.observe(box);
    return () => io.disconnect();
  }, []);

  // Native controls only in fullscreen: inline, the dock is the timeline.
  React.useEffect(() => {
    const v = videoRef.current;
    if (!v) return;
    const sync = () => {
      const fs = document.fullscreenElement === v
        || (document as Document & { webkitFullscreenElement?: Element }).webkitFullscreenElement === v;
      v.controls = fs;
    };
    document.addEventListener("fullscreenchange", sync);
    document.addEventListener("webkitfullscreenchange", sync);
    return () => {
      document.removeEventListener("fullscreenchange", sync);
      document.removeEventListener("webkitfullscreenchange", sync);
    };
  }, [videoRef]);

  const toggle = () => {
    const v = videoRef.current;
    if (!v) return;
    if (v.paused) v.play().catch(() => {});
    else v.pause();
  };

  const fullscreen = () => {
    const v = videoRef.current as (HTMLVideoElement & { webkitEnterFullscreen?: () => void }) | null;
    if (!v) return;
    if (v.requestFullscreen) {
      v.requestFullscreen().catch(() => v.webkitEnterFullscreen?.());
    } else {
      // iOS Safari: only the native player can go fullscreen.
      v.webkitEnterFullscreen?.();
    }
  };

  const mini = playing && !inView;

  return (
    <div className="sp-video" ref={boxRef} style={{ aspectRatio: String(ratio) }}>
      <div className={"sp-video-frame" + (mini ? " is-mini" : "")}>
        <video
          ref={videoRef}
          src={src}
          preload="metadata"
          playsInline
          onClick={toggle}
          onDoubleClick={fullscreen}
          onPlay={() => setPlaying(true)}
          onPause={() => setPlaying(false)}
          onEnded={() => setPlaying(false)}
          onError={onFailed}
          onLoadedMetadata={(e) => {
            const v = e.currentTarget;
            if (v.videoWidth > 0 && v.videoHeight > 0) setRatio(v.videoWidth / v.videoHeight);
            if (resumeAt && resumeAt.sec > 0) v.currentTime = resumeAt.sec;
            if (resumeAt?.play) v.play().catch(() => {});
          }}
        />
        {!playing && (
          <button type="button" className="sp-video-play" onClick={toggle} aria-label="Play">
            <svg viewBox="0 0 16 16" fill="currentColor" aria-hidden>
              <path d="M4 2.5v11c0 .6.7 1 1.2.6l8.4-5.5a.7.7 0 0 0 0-1.2L5.2 1.9C4.7 1.5 4 1.9 4 2.5z" />
            </svg>
          </button>
        )}
        <button type="button" className="sp-video-fs" onClick={fullscreen} aria-label="Fullscreen" title="Fullscreen">
          <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden>
            <path d="M4 4h6v2H6v4H4V4zm10 0h6v6h-2V6h-4V4zM4 14h2v4h4v2H4v-6zm14 0h2v6h-6v-2h4v-4z" />
          </svg>
        </button>
      </div>
    </div>
  );
}

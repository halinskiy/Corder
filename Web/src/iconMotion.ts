// Icon motion: every icon in a button, menu row or other clickable host
// plays a short move that fits its meaning when the pointer enters the
// host (once per entry, never in a loop; the click never waits for it).
//
// Rules (the same as Qeepl's LucideMotion, values carried over 1:1):
// - the icon's parts move, not the whole glyph, each around its own pivot
//   in the 24x24 Lucide field (y down);
// - every motion starts and ends in the icon's rest shape, so it can be
//   cut and restarted at any moment;
// - 320-680 ms; peak, small undershoot, rest (1 -> 1.12 -> 0.985 -> 1);
// - three curves, set per keyframe (each one runs to the next keyframe);
// - prefers-reduced-motion: nothing moves.
//
// Lucide icons are recognised by their `lucide-<name>` class; hand-drawn
// glyphs opt in with `data-motion="<name>"`. Icons drawn in another viewBox
// (16x16 for example) get the same motion scaled to their field.

const EASE = {
  out: "cubic-bezier(0.2, 0.8, 0.3, 1)",
  io: "cubic-bezier(0.45, 0, 0.3, 1)",
  in: "cubic-bezier(0.6, 0, 0.9, 0.45)",
  linear: "linear",
} as const;
type Ease = keyof typeof EASE;

/** One pose: shift in field units, uniform or per-axis scale, rotation in degrees. */
type Pose = { x?: number; y?: number; s?: number; sx?: number; sy?: number; r?: number };
/** Keyframe: [time 0..1, pose or style values, curve to the next keyframe]. */
type Key = [number, Pose | Record<string, string | number>, Ease?];

type Track = {
  /** Indexes of the svg's children that move together; omitted = all. */
  parts?: number[];
  /** Pivot in field units; default the field centre (12, 12). */
  origin?: [number, number];
  keys: Key[];
  /** "style" keys are passed through as plain CSS (opacity, dash). */
  kind?: "pose" | "style";
  delay?: number;
};
type Motion = { ms: number; tracks: Track[]; dash?: boolean };

const REST: Pose = {};
const breathe = (peak: number, under: number, ms = 360): Motion => ({
  ms,
  tracks: [{ keys: [[0, REST, "out"], [0.45, { s: peak }, "io"], [0.78, { s: under }, "io"], [1, REST]] }],
});
const spin = (deg: number, ms: number): Motion => ({
  ms,
  tracks: [{ keys: [[0, REST, "io"], [1, { r: deg }]] }],
});
const offLeft: Motion = {
  ms: 480,
  tracks: [{ keys: [[0, REST, "in"], [0.42, { x: -26 }, "linear"], [0.4201, { x: 26 }, "out"], [1, REST]] }],
};

const MOTIONS: Record<string, Motion> = {
  x: breathe(1.12, 0.985, 320),
  plus: breathe(1.2, 0.97, 340),
  minus: breathe(0.74, 1.03, 340),
  square: breathe(0.8, 1.03, 340),
  pause: breathe(0.8, 1.03, 340),

  // The magnifier circles once, as if looking around.
  search: {
    ms: 600,
    tracks: [{
      keys: Array.from({ length: 13 }, (_, i): Key => {
        const a = (i / 12) * Math.PI * 2;
        return [i / 12, { x: -1.5 + 1.5 * Math.cos(a), y: -1.5 * Math.sin(a) }, "io"];
      }),
    }],
  },

  // The tick runs off its end and writes itself again.
  check: {
    ms: 480,
    dash: true,
    tracks: [{
      kind: "style",
      keys: [
        [0, { strokeDasharray: "1 2", strokeDashoffset: 0, opacity: 1 }, "in"],
        [0.3, { strokeDasharray: "0.06 2", strokeDashoffset: -0.94, opacity: 1 }, "linear"],
        [0.32, { strokeDasharray: "0 2", strokeDashoffset: -1, opacity: 0 }, "linear"],
        [0.38, { strokeDasharray: "0 2", strokeDashoffset: 0, opacity: 0 }, "linear"],
        [0.4, { strokeDasharray: "0.04 2", strokeDashoffset: 0, opacity: 1 }, "out"],
        [1, { strokeDasharray: "1 2", strokeDashoffset: 0, opacity: 1 }],
      ],
    }],
  },

  // Two sheets part and come back together.
  copy: {
    ms: 380,
    tracks: [
      { parts: [0], keys: [[0, REST, "out"], [0.4, { x: 1.5, y: 1.5 }, "io"], [1, REST]] },
      { parts: [1], keys: [[0, REST, "out"], [0.4, { x: -1.2, y: -1.2 }, "io"], [1, REST]] },
    ],
  },

  // Two snips around the hinge.
  scissors: {
    ms: 560,
    tracks: [
      { parts: [0, 1, 4], keys: [[0, REST, "io"], [0.22, { r: -16 }, "io"], [0.46, REST, "io"], [0.7, { r: -16 }, "io"], [1, REST]] },
      { parts: [2, 3], keys: [[0, REST, "io"], [0.22, { r: 16 }, "io"], [0.46, REST, "io"], [0.7, { r: 16 }, "io"], [1, REST]] },
    ],
  },

  "chevron-down": {
    ms: 380,
    tracks: [{ keys: [[0, REST, "out"], [0.4, { y: 3.5, sy: 0.82 }, "io"], [1, REST]] }],
  },
  "chevron-up": {
    ms: 380,
    tracks: [{ keys: [[0, REST, "out"], [0.4, { y: -3.5, sy: 0.82 }, "io"], [1, REST]] }],
  },
  "chevron-left": offLeft,
  "arrow-left": offLeft,

  // The arrow jumps out of the box: lucide `external-link` / hand-drawn "open".
  external: {
    ms: 400,
    tracks: [{ parts: [1], keys: [[0, REST, "out"], [0.4, { x: 2.4, y: -2.4 }, "io"], [0.75, { x: -0.3, y: 0.3 }, "io"], [1, REST]] }],
  },

  // The arrow drops into the tray; the tray gives under it.
  download: {
    ms: 560,
    tracks: [
      { parts: [0, 2], keys: [[0, REST, "in"], [0.15, { y: -1 }, "out"], [0.45, { y: 3 }, "io"], [1, REST]] },
      { parts: [1], keys: [[0, REST, "linear"], [0.45, REST, "out"], [0.6, { y: 0.8 }, "io"], [0.75, REST]] },
    ],
  },

  // The lid lifts off its left hinge and clicks shut; the box settles.
  archive: {
    ms: 600,
    tracks: [
      { parts: [0], origin: [2, 8], keys: [[0, REST, "out"], [0.3, { y: -2, r: -8 }, "linear"], [0.5, { y: -2, r: -8 }, "in"], [0.72, { y: 0.4 }, "out"], [0.86, { y: -0.15 }, "io"], [1, REST]] },
      { parts: [1, 2], keys: [[0, REST, "linear"], [0.7, REST, "out"], [0.78, { y: 0.5 }, "io"], [1, REST]] },
    ],
  },

  "refresh-cw": spin(180, 560),
  "rotate-ccw": spin(-360, 640),
  "life-buoy": spin(90, 600),
  // Heroicons cog: six teeth, so one tooth is 60 degrees.
  settings: spin(60, 600),

  star: {
    ms: 560,
    tracks: [{
      origin: [12, 12.7],
      keys: [[0, REST, "out"], [0.45, { s: 1.15, r: 40 }, "io"], [0.78, { s: 0.98, r: 66 }, "io"], [1, { r: 72 }]],
    }],
  },

  play: {
    ms: 380,
    tracks: [{ keys: [[0, REST, "out"], [0.4, { x: 1.6 }, "io"], [0.75, { x: -0.3 }, "io"], [1, REST]] }],
  },

  // Each arrow runs a little further along its own way; the second one later.
  shuffle: {
    ms: 420,
    tracks: [
      { parts: [1, 2], keys: [[0, REST, "out"], [0.45, { x: 1.5 }, "io"], [1, REST]] },
      { parts: [0, 3, 4], delay: 70, keys: [[0, REST, "out"], [0.45, { x: 1.5 }, "io"], [1, REST]] },
    ],
  },

  // The person behind peeks up, then the one in front.
  users: {
    ms: 480,
    tracks: [
      { parts: [1, 2], keys: [[0, REST, "out"], [0.4, { y: -1.5 }, "io"], [1, REST]] },
      { parts: [0, 3], delay: 80, keys: [[0, REST, "out"], [0.4, { y: -1 }, "io"], [1, REST]] },
    ],
  },

  "maximize-2": {
    ms: 400,
    tracks: [
      { parts: [0, 1], keys: [[0, REST, "out"], [0.4, { x: 1.5, y: -1.5 }, "io"], [0.75, { x: -0.3, y: 0.3 }, "io"], [1, REST]] },
      { parts: [2, 3], keys: [[0, REST, "out"], [0.4, { x: -1.5, y: 1.5 }, "io"], [0.75, { x: 0.3, y: -0.3 }, "io"], [1, REST]] },
    ],
  },

  // The three nodes pulse in turn; the links stay.
  "share-2": {
    ms: 480,
    tracks: [
      { parts: [0], origin: [18, 5], keys: [[0, REST, "out"], [0.35, { s: 1.3 }, "io"], [1, REST]] },
      { parts: [1], origin: [6, 12], delay: 70, keys: [[0, REST, "out"], [0.35, { s: 1.3 }, "io"], [1, REST]] },
      { parts: [2], origin: [18, 19], delay: 140, keys: [[0, REST, "out"], [0.35, { s: 1.3 }, "io"], [1, REST]] },
    ],
  },

  // The brackets open apart and close back.
  "code-xml": {
    ms: 400,
    tracks: [
      { parts: [0], keys: [[0, REST, "out"], [0.4, { x: 1.5 }, "io"], [0.75, { x: -0.3 }, "io"], [1, REST]] },
      { parts: [1], keys: [[0, REST, "out"], [0.4, { x: -1.5 }, "io"], [0.75, { x: 0.3 }, "io"], [1, REST]] },
    ],
  },

  shield: breathe(1.1, 0.985),
  "credit-card": breathe(1.1, 0.985),
  "file-audio": breathe(1.1, 0.985),
  user: breathe(1.1, 0.985),
};
// lucide-react names some icons by alias; map them onto the same motion.
const ALIAS: Record<string, string> = {
  "settings-2": "settings",
};

/** Clickable things whose icons answer the pointer. */
const HOST =
  'button, a[href], [role="button"], [role="menuitem"], [role="menuitemradio"], [role="tab"], [role="option"], summary, label';

function motionName(svg: SVGSVGElement): string | null {
  const own = svg.getAttribute("data-motion");
  if (own) return own;
  for (const c of Array.from(svg.classList)) {
    if (!c.startsWith("lucide-")) continue;
    const n = c.slice(7);
    if (MOTIONS[n]) return n;
    if (ALIAS[n]) return ALIAS[n];
  }
  return null;
}

function transformOf(p: Pose, k: number): string {
  const sx = p.sx ?? p.s ?? 1;
  const sy = p.sy ?? p.s ?? 1;
  return `translate(${(p.x ?? 0) * k}px, ${(p.y ?? 0) * k}px) rotate(${p.r ?? 0}deg) scale(${sx}, ${sy})`;
}

/** Play `name` on `svg` now; returns the started animations (for the frame sheet). */
export function playIconMotion(svg: SVGSVGElement, name = motionName(svg)): Animation[] {
  const m = name ? MOTIONS[name] : undefined;
  if (!m) return [];
  const vb = svg.viewBox?.baseVal;
  const k = vb && vb.width ? vb.width / 24 : 1;
  const kids = Array.from(svg.children).filter(
    (el): el is SVGGraphicsElement => !(el instanceof SVGTitleElement) && el.tagName !== "defs",
  );
  const started: Animation[] = [];
  // Parts move past the 24x24 field (the archive lid lifts above y=0) and an
  // svg clips at its viewBox by default, so the motion was cut at the edge.
  svg.style.overflow = "visible";
  for (const t of m.tracks) {
    const els = t.parts ? t.parts.map((i) => kids[i]).filter(Boolean) : kids;
    const [ox, oy] = t.origin ?? [12, 12];
    const frames: Keyframe[] = t.keys.map(([offset, v, ease]) => {
      const f: Keyframe = { offset, easing: EASE[ease ?? "linear"] };
      if (t.kind === "style") Object.assign(f, v);
      else f.transform = transformOf(v as Pose, k);
      return f;
    });
    for (const el of els) {
      el.getAnimations().forEach((a) => a.cancel());
      if (t.kind !== "style") {
        el.style.transformBox = "view-box";
        el.style.transformOrigin = `${ox * k}px ${oy * k}px`;
      }
      if (m.dash) el.setAttribute("pathLength", "1");
      started.push(el.animate(frames, { duration: m.ms, delay: t.delay ?? 0 }));
    }
  }
  return started;
}

const reduce = typeof window !== "undefined" ? window.matchMedia("(prefers-reduced-motion: reduce)") : null;

/** One delegated listener for the whole app: icons move on pointer entry. */
export function installIconMotion(): void {
  document.addEventListener(
    "pointerover",
    (e) => {
      if (reduce?.matches) return;
      const host = (e.target as Element | null)?.closest?.(HOST);
      if (!host) return;
      // Moving between the host's own children is not a new entry.
      const from = e.relatedTarget as Node | null;
      if (from && host.contains(from)) return;
      if (host.matches(':disabled, [aria-disabled="true"]')) return;
      host.querySelectorAll("svg").forEach((svg) => {
        // An icon inside a nested button belongs to that button.
        if (svg.parentElement?.closest(HOST) !== host) return;
        playIconMotion(svg as SVGSVGElement);
      });
    },
    { passive: true },
  );
}

export const ICON_MOTION_NAMES = Object.keys(MOTIONS);

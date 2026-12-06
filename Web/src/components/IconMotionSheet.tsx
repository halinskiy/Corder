// Dev only (main.tsx, #icon-motion): each icon frozen at five moments of its
// motion, to check by frames that it ends in its rest shape and that nothing
// leaves the field where it should not.
import { useEffect, useRef } from "react";
import type { LucideIcon } from "lucide-react";
import {
  X, Plus, Search, Check, Copy, Scissors, ChevronDown, ArrowLeft, Download, RefreshCw, RotateCcw,
  LifeBuoy, Star, Play, Square, Shuffle, Users, Maximize2, Share2, CodeXml, Shield, CreditCard, FileAudio,
} from "lucide-react";
import { playIconMotion } from "../iconMotion";

const MOMENTS = [0, 0.25, 0.45, 0.78, 0.999];
const ICONS: [string, LucideIcon][] = [
  ["x", X], ["plus", Plus], ["search", Search], ["check", Check], ["copy", Copy], ["scissors", Scissors],
  ["chevron-down", ChevronDown], ["arrow-left", ArrowLeft], ["download", Download], ["refresh-cw", RefreshCw],
  ["rotate-ccw", RotateCcw], ["life-buoy", LifeBuoy], ["star", Star], ["play", Play], ["square", Square],
  ["shuffle", Shuffle], ["users", Users], ["maximize-2", Maximize2], ["share-2", Share2], ["code-xml", CodeXml],
  ["shield", Shield], ["credit-card", CreditCard], ["file-audio", FileAudio],
];

function Cell({ Icon, t }: { Icon: (typeof ICONS)[number][1]; t: number }) {
  const ref = useRef<HTMLSpanElement>(null);
  useEffect(() => {
    const svg = ref.current?.querySelector("svg");
    if (!svg) return;
    for (const a of playIconMotion(svg)) {
      a.pause();
      const d = (a.effect?.getTiming().duration as number) ?? 0;
      const delay = (a.effect?.getTiming().delay as number) ?? 0;
      a.currentTime = delay + t * d;
    }
  }, [t]);
  return <span ref={ref} className="ims-cell"><Icon size={48} strokeWidth={2} /></span>;
}

export function IconMotionSheet() {
  return (
    <div className="ims">
      <style>{`.ims{padding:32px;font:14px Inter,sans-serif;color:var(--fg)}.ims-row{display:flex;align-items:center;gap:16px;margin-bottom:8px}.ims-name{width:120px}.ims-cell{display:inline-flex;outline:1px dashed #ccc}`}</style>
      <div className="ims-row"><span className="ims-name" />{MOMENTS.map((m) => <span key={m} style={{ width: 48 }}>{m}</span>)}</div>
      {ICONS.map(([n, I]) => (
        <div key={n} className="ims-row"><span className="ims-name">{n}</span>{MOMENTS.map((m) => <Cell key={m} Icon={I} t={m} />)}</div>
      ))}
    </div>
  );
}

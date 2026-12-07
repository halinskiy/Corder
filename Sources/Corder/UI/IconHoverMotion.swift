import SwiftUI

/// Native twin of `Web/src/iconMotion.ts`: an icon inside a button plays
/// one short motion each time the pointer enters the button. The button
/// style publishes its hover state through `\.buttonHovered`; the icon
/// starts its keyframes on the false → true edge only.
enum IconMotion {
    /// scale 1.12 → 0.985 → 1, like "user" / "shield" on the web side.
    case breathe
    /// scale 1.3 → 0.95 → 1, the record dot.
    case pop
    /// scale 0.8 → 1.03 → 1, like "square" / "pause".
    case press
    /// lifts 2 pt and settles, like the stacked-cards / archive lid.
    case lift
}

private struct ButtonHoveredKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    var buttonHovered: Bool {
        get { self[ButtonHoveredKey.self] }
        set { self[ButtonHoveredKey.self] = newValue }
    }
}

private struct MotionFrame { var scale: CGFloat = 1; var y: CGFloat = 0 }

private struct IconHoverMotionModifier: ViewModifier {
    let motion: IconMotion
    @Environment(\.buttonHovered) private var hovered
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var plays = 0

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: MotionFrame(), trigger: plays) { view, f in
                view.scaleEffect(f.scale).offset(y: f.y)
            } keyframes: { _ in
                KeyframeTrack(\.scale) { scaleKeys }
                KeyframeTrack(\.y) { yKeys }
            }
            .onChange(of: hovered) { _, now in
                if now && !reduceMotion { plays += 1 }
            }
    }

    @KeyframeTrackContentBuilder<CGFloat>
    private var scaleKeys: some KeyframeTrackContent<CGFloat> {
        switch motion {
        case .breathe:
            CubicKeyframe(1.12, duration: 0.13)
            CubicKeyframe(0.985, duration: 0.12)
            CubicKeyframe(1, duration: 0.11)
        case .pop:
            CubicKeyframe(1.3, duration: 0.13)
            CubicKeyframe(0.95, duration: 0.12)
            CubicKeyframe(1, duration: 0.11)
        case .press:
            CubicKeyframe(0.8, duration: 0.12)
            CubicKeyframe(1.03, duration: 0.12)
            CubicKeyframe(1, duration: 0.10)
        case .lift:
            CubicKeyframe(1, duration: 0.4)
        }
    }

    @KeyframeTrackContentBuilder<CGFloat>
    private var yKeys: some KeyframeTrackContent<CGFloat> {
        switch motion {
        case .lift:
            CubicKeyframe(-2.5, duration: 0.16)
            CubicKeyframe(0.4, duration: 0.14)
            CubicKeyframe(0, duration: 0.10)
        default:
            CubicKeyframe(0, duration: 0.36)
        }
    }
}

extension View {
    /// Plays `motion` once each time the enclosing button is hovered.
    func iconHoverMotion(_ motion: IconMotion) -> some View {
        modifier(IconHoverMotionModifier(motion: motion))
    }
}

// MARK: - Open library: the stack flips one card (variant B1, 07.12.2026)

/// Hand-drawn twin of the `rectangle.stack` SF Symbol whose cards can move:
/// on hover the front card drops out and every card behind steps forward,
/// a new one fading in at the back. The end frame equals the start frame,
/// so one progress value 0...1 drives the whole cycle.
struct LibraryStackIcon: View {
    @Environment(\.buttonHovered) private var hovered
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var plays = 0

    private struct Card { var x, y, w, h, o: Double }
    // Slots in a 24-unit field (front, line 1, line 2, hidden back).
    private static let slots: [Card] = [
        Card(x: 3, y: 8.5, w: 18, h: 12.5, o: 1),
        Card(x: 5.5, y: 5, w: 13, h: 0, o: 1),
        Card(x: 8, y: 1.75, w: 8, h: 0, o: 1),
        Card(x: 10, y: -1, w: 4, h: 0, o: 0),
    ]
    private static let out = Card(x: 3, y: 14.5, w: 18, h: 12.5, o: 0)
    private static let step = 0.44          // one card's move, seconds
    private static let total = step * 1.28  // last card starts at 0.28 * step

    var body: some View {
        Canvas { _, _ in }
            .frame(width: 18, height: 18)
            .keyframeAnimator(initialValue: 0.0, trigger: plays) { _, p in
                Canvas { ctx, size in Self.draw(ctx, size: size, progress: p) }
                    .frame(width: 18, height: 18)
            } keyframes: { _ in
                MoveKeyframe(0.0)
                LinearKeyframe(1.0, duration: Self.total)
            }
            .onChange(of: hovered) { _, now in
                if now && !reduceMotion { plays += 1 }
            }
    }

    private static func ease(_ t: Double, _ kind: Int) -> Double {
        let t = min(1, max(0, t))
        switch kind {
        case 1: return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2   // in-out
        case 2: let c = 1.6; return 1 + (c + 1) * pow(t - 1, 3) + c * pow(t - 1, 2) // back
        default: return 1 - pow(1 - t, 3)                                       // out
        }
    }

    private static func mix(_ a: Card, _ b: Card, _ k: Double) -> Card {
        Card(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k,
             w: a.w + (b.w - a.w) * k, h: a.h + (b.h - a.h) * k, o: a.o + (b.o - a.o) * k)
    }

    private static func draw(_ ctx: GraphicsContext, size: CGSize, progress p: Double) {
        let sec = p * total
        func local(_ delay: Double) -> Double { (sec - delay * step) / step }
        // Back to front; the leaving front card is drawn last so it stays on top.
        let cards: [Card] = [
            mix(slots[3], slots[2], ease(local(0.28), 0)),
            mix(slots[2], slots[1], ease(local(0.20), 0)),
            mix(slots[1], slots[0], ease(local(0.12), 2)),
            p >= 1 ? slots[0] : mix(slots[0], out, ease(local(0), 1)),
        ]
        let s = size.width / 24
        var layer = ctx
        for c in cards where c.o > 0.01 {
            layer.opacity = c.o
            let rect = CGRect(x: c.x * s, y: c.y * s, width: c.w * s, height: max(c.h, 0) * s)
            let path: Path
            if c.h < 0.3 {
                path = Path { $0.move(to: CGPoint(x: rect.minX, y: rect.minY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.minY)) }
            } else {
                path = Path(roundedRect: rect, cornerRadius: min(2.4, c.h / 2 + 0.8) * s, style: .continuous)
                // Punch the card's face out so the cards behind it never show through.
                layer.blendMode = .destinationOut
                layer.fill(path, with: .color(.black))
                layer.blendMode = .normal
            }
            layer.stroke(path, with: .foreground, style: StrokeStyle(lineWidth: 1.45, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - Start recording: the dot beats once and a filled circle spreads (variant C1)

struct RecordDot: View {
    @Environment(\.buttonHovered) private var hovered
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var plays = 0

    private struct Beat { var dot: CGFloat = 1; var wave: CGFloat = 1; var waveOpacity: Double = 0 }

    var body: some View {
        Circle().fill(Color.red).frame(width: 8, height: 8)
            .keyframeAnimator(initialValue: Beat(), trigger: plays) { view, b in
                view.scaleEffect(b.dot)
                    .background(
                        Circle().fill(Color.red.opacity(0.22))
                            .frame(width: 8, height: 8)
                            .scaleEffect(b.wave)
                            .opacity(b.waveOpacity)
                    )
            } keyframes: { _ in
                KeyframeTrack(\.dot) {
                    CubicKeyframe(1.45, duration: 0.14)
                    CubicKeyframe(0.96, duration: 0.15)
                    CubicKeyframe(1, duration: 0.13)
                }
                KeyframeTrack(\.wave) {
                    MoveKeyframe(1)
                    CubicKeyframe(9, duration: 0.8)
                }
                KeyframeTrack(\.waveOpacity) {
                    MoveKeyframe(1)
                    CubicKeyframe(0, duration: 0.8)
                }
            }
            .onChange(of: hovered) { _, now in
                if now && !reduceMotion { plays += 1 }
            }
    }
}

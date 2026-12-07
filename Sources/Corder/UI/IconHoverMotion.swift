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

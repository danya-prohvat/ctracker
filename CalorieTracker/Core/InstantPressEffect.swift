import SwiftUI

/// Touch-down feedback that doesn't wait for the button to register: the
/// moment the finger lands the view squeezes, dims and ticks a soft haptic;
/// a finger that moves on to scroll releases the effect. For the Today
/// empty-state CTAs (user request 2026-11-11): `ButtonStyle.isPressed` inside
/// a ScrollView arrives too late for a quick tap, so those buttons looked
/// inert. Pair with `.plain`.
///
/// Touch tracking must stay passive (fixed 2026-12-21): on iOS 18+ a
/// `DragGesture(minimumDistance: 0)` — even as `simultaneousGesture` —
/// recognizes immediately and swallows a scroll that starts on the button
/// (the list didn't move, the button pressed instead), so there it is the
/// UIKit `TouchDownRecognizer`, which never recognizes. The drag stays only
/// as the iOS 17 fallback, where it coexists with scrolling. Don't bring the
/// drag back for iOS 18+.
struct InstantPressEffect: ViewModifier {
    var scale: CGFloat = 0.95
    @State private var pressed = false

    func body(content: Content) -> some View {
        tracked(
            content
                .scaleEffect(pressed ? scale : 1)
                .opacity(pressed ? 0.85 : 1)
                .animation(pressed ? .easeOut(duration: 0.08)
                                   : .spring(response: 0.32, dampingFraction: 0.55),
                           value: pressed)
                .sensoryFeedback(.impact(flexibility: .soft), trigger: pressed) { _, isDown in isDown }
        )
    }

    @ViewBuilder
    private func tracked(_ view: some View) -> some View {
        if #available(iOS 18.0, *) {
            view.gesture(TouchDownGesture { pressed = $0 })
        } else {
            view.simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        // Release well before the scroll view's own ~10 pt
                        // pan threshold: once the scroll takes the touch the
                        // drag may be cancelled without `onEnded`, and the
                        // button would stay squeezed.
                        let moved = hypot(value.translation.width, value.translation.height)
                        pressed = moved < 6
                    }
                    .onEnded { _ in pressed = false }
            )
        }
    }
}

/// Bridges `TouchDownRecognizer` into SwiftUI (iOS 18+).
@available(iOS 18.0, *)
private struct TouchDownGesture: UIGestureRecognizerRepresentable {
    let onPressChanged: (Bool) -> Void

    func makeUIGestureRecognizer(context: Context) -> TouchDownRecognizer {
        let recognizer = TouchDownRecognizer(target: nil, action: nil)
        recognizer.cancelsTouchesInView = false
        recognizer.delaysTouchesBegan = false
        recognizer.delaysTouchesEnded = false
        recognizer.onPressChanged = onPressChanged
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: TouchDownRecognizer, context: Context) {
        recognizer.onPressChanged = onPressChanged
    }
}

extension View {
    /// Instant squeeze + dim + soft haptic on touch-down (see `InstantPressEffect`).
    func instantPressEffect(scale: CGFloat = 0.95) -> some View {
        modifier(InstantPressEffect(scale: scale))
    }
}

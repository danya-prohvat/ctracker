import UIKit
import UIKit.UIGestureRecognizerSubclass

/// A passive touch tracker that never recognizes: it reports "finger down"
/// the moment a touch lands (gesture recognizers get touches before the scroll
/// view's content-touch delay) and fails as soon as the finger lifts or moves
/// ≥ `slop` points, so it can neither claim the touch from a scroll view's
/// pan nor take the tap from a button. Backs `InstantPressEffect` on iOS 18+,
/// where a SwiftUI `DragGesture(minimumDistance: 0)` — even simultaneous —
/// recognizes at once and blocks scrolling that starts on the button
/// (fixed 2026-12-21).
final class TouchDownRecognizer: UIGestureRecognizer {
    /// Released before the scroll view's ~10 pt pan threshold.
    var slop: CGFloat = 6
    var onPressChanged: ((Bool) -> Void)?

    private var start: CGPoint?
    private var isDown = false {
        didSet { if isDown != oldValue { onPressChanged?(isDown) } }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        guard start == nil, touches.count == 1, let touch = touches.first else {
            release()
            return
        }
        start = touch.location(in: nil)
        isDown = true
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesMoved(touches, with: event)
        guard let start, let touch = touches.first else { return }
        let point = touch.location(in: nil)
        if hypot(point.x - start.x, point.y - start.y) >= slop { release() }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesEnded(touches, with: event)
        release()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesCancelled(touches, with: event)
        release()
    }

    override func reset() {
        super.reset()
        start = nil
        isDown = false
    }

    private func release() {
        isDown = false
        if state == .possible { state = .failed }
    }
}

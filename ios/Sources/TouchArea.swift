import SwiftUI
import UIKit

/// Raw touch tracking. Unlike SwiftUI gestures, several of these work at the
/// same time without waiting for each other, which matters for driving.
struct TouchArea: UIViewRepresentable {
    var changed: (CGPoint, CGSize) -> Void
    var ended: () -> Void

    func makeUIView(context: Context) -> TouchView {
        TouchView()
    }

    func updateUIView(_ view: TouchView, context: Context) {
        view.changed = changed
        view.ended = ended
    }

    final class TouchView: UIView {
        var changed: ((CGPoint, CGSize) -> Void)?
        var ended: (() -> Void)?
        private var finger: UITouch?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isMultipleTouchEnabled = true
            isExclusiveTouch = false
        }

        required init?(coder: NSCoder) { fatalError("not used") }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard finger == nil, let touch = touches.first else { return }
            finger = touch
            changed?(touch.location(in: self), bounds.size)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let finger, touches.contains(finger) else { return }
            changed?(finger.location(in: self), bounds.size)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            finish(touches)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            finish(touches)
        }

        private func finish(_ touches: Set<UITouch>) {
            guard let finger, touches.contains(finger) else { return }
            self.finger = nil
            ended?()
        }
    }
}

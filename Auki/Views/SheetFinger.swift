import SwiftUI

/// How far the finger on a sheet has gone up or down since it landed.
///
/// A sheet follows a finger wherever on it the finger is, and what lies under the finger comes
/// along. So to a button in the sheet the finger has not moved, and SwiftUI presses it when the
/// finger lifts: a finger that rests a fifth of a second on the list's card and then drags the
/// sheet down opened that card's pharmacy, over the sheet it had just moved, and one on "Soita"
/// would have called. (A quicker finger is the scroll view's, and presses nothing.) A press that
/// was a drag does nothing: what a sheet's buttons do asks here first.
///
/// Changing it draws nothing.
@MainActor
final class SheetFinger {
    /// As far as a finger may go and still press: where the system's own drag of a sheet begins.
    nonisolated static let slop: CGFloat = 10
    /// How long after the finger has lifted its press may come. The button's and this one's order is the system's.
    nonisolated static let after: TimeInterval = 0.2

    private var landedAt: CGFloat?
    private var travel: CGFloat = 0
    private var liftedAt: TimeInterval = -.infinity
    private let clock: () -> TimeInterval

    init(clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }) {
        self.clock = clock
    }

    /// A finger landed at this height of the screen. One that lands while it is down is another finger.
    func landed(at y: CGFloat) {
        guard landedAt == nil else { return }
        landedAt = y
        travel = 0
    }

    func moved(to y: CGFloat) {
        guard let landedAt else { return }
        travel = max(travel, abs(y - landedAt))
    }

    func lifted() {
        landedAt = nil
        liftedAt = clock()
    }

    /// True while a finger drags, and at the moment it lifts. What presses without a finger, VoiceOver or a switch, is never a drag.
    var drags: Bool { travel > Self.slop && (landedAt != nil || clock() - liftedAt < Self.after) }

    /// What a button does, unless its press was a drag.
    func press(_ action: () -> Void) {
        if !drags { action() }
    }

    /// The same for what leaves the app: a call, a link.
    var openURL: OpenURLAction {
        OpenURLAction { url in self.drags ? .discarded : .systemAction }
    }
}

extension View {
    /// Follows the finger on the sheet this is the content of, for what its buttons and its links do.
    func follows(_ finger: SheetFinger) -> some View {
        environment(\.openURL, finger.openURL)
            .background(SheetFingerWatch(finger: finger).accessibilityHidden(true))
    }
}

/// Puts a recognizer that recognizes nothing on the sheet's own view. It takes no touch from
/// anything, waits for nothing and holds nothing up: it only reads where the finger is on the screen.
private struct SheetFingerWatch: UIViewControllerRepresentable {
    let finger: SheetFinger

    final class Watch: UIGestureRecognizer {
        var finger: SheetFinger?
        /// The finger that landed first: the one that presses.
        private var touch: UITouch?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            guard touch == nil, let first = touches.first else { return }
            touch = first
            finger?.landed(at: first.location(in: nil).y)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
            if let touch, touches.contains(touch) { finger?.moved(to: touch.location(in: nil).y) }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { ended(touches, event) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { ended(touches, event) }

        private func ended(_ touches: Set<UITouch>, _ event: UIEvent) {
            if let touch, touches.contains(touch) { lift() }
            // The last finger has left the screen: there was nothing here to recognize.
            if event.allTouches?.allSatisfy({ $0.phase == .ended || $0.phase == .cancelled }) ?? true { state = .failed }
        }

        private func lift() {
            touch = nil
            finger?.lifted()
        }

        override func reset() {
            super.reset()
            if touch != nil { lift() }
        }

        // The sheet's drag and the scroll view's begin as ever, and this goes on reading.
        override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }
        override func canBePrevented(by other: UIGestureRecognizer) -> Bool { false }
    }

    final class Controller: UIViewController {
        let watch = Watch()

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            // The sheet's hosting controller: the topmost one this is a child of.
            var host: UIViewController = self
            while let parent = host.parent { host = parent }
            guard host !== self, watch.view !== host.view else { return }
            watch.cancelsTouchesInView = false
            watch.delaysTouchesEnded = false
            host.view.addGestureRecognizer(watch)
        }
    }

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.view.isUserInteractionEnabled = false
        controller.watch.finger = finger
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.watch.finger = finger
    }
}

import GameController

/// Reads a game controller and moves the pad controls with it.
final class Gamepad: ObservableObject {
    @Published private(set) var name: String?

    /// Controls which the controller can move right now. Empty while editing.
    var controls: [PadControl] = []
    private weak var manager: HubManager?
    private var last: [GamepadInput: Float] = [:]
    private var observers: [NSObjectProtocol] = []

    func attach(_ manager: HubManager) {
        self.manager = manager
        guard observers.isEmpty else { return }
        for name in [Notification.Name.GCControllerDidConnect, .GCControllerDidDisconnect] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.refresh()
            })
        }
        refresh()
    }

    /// Forgets the state, so the next movement counts as new.
    func reset() { last = [:] }

    private func refresh() {
        let controller = GCController.controllers().first { $0.extendedGamepad != nil }
        name = controller.map { $0.vendorName ?? "Kontroler" }
        // Release whatever the previous controller was holding.
        apply([:])
        controller?.extendedGamepad?.valueChangedHandler = { [weak self] pad, _ in
            self?.apply(Gamepad.read(pad))
        }
    }

    private static func read(_ pad: GCExtendedGamepad) -> [GamepadInput: Float] {
        [
            .leftX: pad.leftThumbstick.xAxis.value, .leftY: pad.leftThumbstick.yAxis.value,
            .rightX: pad.rightThumbstick.xAxis.value, .rightY: pad.rightThumbstick.yAxis.value,
            .l2: pad.leftTrigger.value, .r2: pad.rightTrigger.value,
            .l1: pad.leftShoulder.value, .r1: pad.rightShoulder.value,
            .a: pad.buttonA.value, .b: pad.buttonB.value, .x: pad.buttonX.value, .y: pad.buttonY.value,
            .up: pad.dpad.up.value, .down: pad.dpad.down.value,
            .left: pad.dpad.left.value, .right: pad.dpad.right.value,
        ]
    }

    private func apply(_ state: [GamepadInput: Float]) {
        guard let manager else { return }
        let map = GamepadInput.map(controls)
        for control in controls {
            guard let input = map[control.id] else { continue }
            // Only changes count, so the controller does not fight with touch.
            let old = control.gamepadValue(last[input] ?? 0)
            let new = control.gamepadValue(state[input] ?? 0)
            guard old != new else { continue }
            switch control.kind {
            case .button:
                manager.set(control, value: new)
            case .toggle:
                if new == 1 { manager.set(control, value: manager.value(of: control) == 0 ? 1 : 0) }
            case .verticalSlider, .horizontalSlider:
                // A slider which does not spring back keeps its last position.
                if new != 0 || control.springBack { manager.set(control, value: new) }
            }
        }
        last = state
    }
}

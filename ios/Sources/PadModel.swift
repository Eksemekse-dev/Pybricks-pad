import Foundation

enum ControlKind: String, Codable, CaseIterable, Identifiable {
    case button, toggle, verticalSlider, horizontalSlider

    var id: String { rawValue }
    var isSlider: Bool { self == .verticalSlider || self == .horizontalSlider }

    var title: String {
        switch self {
        case .button: return "Przycisk"
        case .toggle: return "Przełącznik"
        case .verticalSlider: return "Suwak pionowy"
        case .horizontalSlider: return "Suwak poziomy"
        }
    }
}

enum GamepadInput: String, Codable, CaseIterable, Identifiable {
    case off, leftX, leftY, rightX, rightY, l2, r2, l1, r1, a, b, x, y, up, down, left, right

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "Brak"
        case .leftX: return "Lewa gałka ↔"
        case .leftY: return "Lewa gałka ↕"
        case .rightX: return "Prawa gałka ↔"
        case .rightY: return "Prawa gałka ↕"
        case .l1: return "L1"
        case .r1: return "R1"
        case .l2: return "L2"
        case .r2: return "R2"
        case .a: return "A / ✕"
        case .b: return "B / ○"
        case .x: return "X / □"
        case .y: return "Y / △"
        case .up: return "Krzyżak góra"
        case .down: return "Krzyżak dół"
        case .left: return "Krzyżak lewo"
        case .right: return "Krzyżak prawo"
        }
    }

    /// Controls without their own choice get the next free input of their kind.
    static func map(_ controls: [PadControl]) -> [UUID: GamepadInput] {
        var result: [UUID: GamepadInput] = [:]
        var taken = Set(controls.compactMap(\.input))
        for control in controls {
            var input = control.input
            if input == nil {
                let wanted: [GamepadInput]
                switch control.kind {
                case .verticalSlider: wanted = [.leftY, .rightY]
                case .horizontalSlider: wanted = [.rightX, .leftX]
                case .button, .toggle: wanted = [.a, .b, .x, .y, .l1, .r1, .up, .down, .left, .right]
                }
                input = wanted.first { !taken.contains($0) }
            }
            if let input, input != .off {
                result[control.id] = input
                taken.insert(input)
            }
        }
        return result
    }
}

/// Where a control goes on a BuWizz 3.0 Pro.
struct BuWizzOutput: Codable, Equatable {
    /// 0...5. Only 0...3 (PU ports) can be a servo.
    var port = 0
    var isServo = false
    /// Servo: degrees from the centre at full deflection to the right (or up).
    var angle = 90
    /// Servo: the same to the left (or down). Nil means equal to `angle`.
    var angleLeft: Int?
    /// Servo: correction of the centre in degrees.
    var trim: Int?
    /// Motor: percent of full power.
    var power = 100
    var invert = false
}

struct PadControl: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var kind: ControlKind
    /// Centre of the control as a fraction of the pad size.
    var x: Double = 0.5
    var y: Double = 0.5
    var scale: Double = 1.0
    var color: Int = 0
    /// Sliders only: go back to zero when released.
    var springBack = true
    /// Sliders only: 0...100 instead of -100...100.
    var onlyPositive = false
    /// Hubs that receive this control. Empty means all of them.
    var hubs: Set<UUID> = []

    /// Game controller input. Nil means automatic.
    var input: GamepadInput?
    var buwizz: BuWizzOutput?

    /// Turns a raw controller value (-1...1) into the value of this control.
    func gamepadValue(_ raw: Float) -> Int {
        guard kind.isSlider else { return raw > 0.5 ? 1 : 0 }
        // Sticks rarely rest exactly in the middle.
        if abs(raw) < 0.12 { return 0 }
        let value = Int((raw * 100).rounded())
        return max(range.lowerBound, min(range.upperBound, value))
    }

    var range: ClosedRange<Int> { onlyPositive ? 0...100 : -100...100 }
}

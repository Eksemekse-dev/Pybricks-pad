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

    var range: ClosedRange<Int> { onlyPositive ? 0...100 : -100...100 }
}

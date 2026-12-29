import SwiftUI
import UIKit

enum Palette {
    static let colors: [Color] = [
        Color(red: 0.21, green: 0.52, blue: 1.00),
        Color(red: 0.20, green: 0.78, blue: 0.35),
        Color(red: 1.00, green: 0.27, blue: 0.23),
        Color(red: 1.00, green: 0.76, blue: 0.03),
        Color(red: 0.69, green: 0.32, blue: 0.87),
        Color(red: 1.00, green: 0.55, blue: 0.10),
        Color(red: 0.16, green: 0.75, blue: 0.80),
        Color(red: 0.55, green: 0.58, blue: 0.66),
    ]

    static func color(_ index: Int) -> Color {
        colors[((index % colors.count) + colors.count) % colors.count]
    }
}

extension ControlKind {
    func size(scale: Double) -> CGSize {
        let base: CGSize
        switch self {
        case .button, .toggle: base = CGSize(width: 92, height: 92)
        case .verticalSlider: base = CGSize(width: 78, height: 220)
        case .horizontalSlider: base = CGSize(width: 220, height: 78)
        }
        return CGSize(width: base.width * scale, height: base.height * scale)
    }
}

/// Draws one control. `value` is 0/1 for buttons and -100...100 for sliders.
struct ControlFace: View {
    let control: PadControl
    let value: Int

    private var tint: Color { Palette.color(control.color) }

    var body: some View {
        let size = control.kind.size(scale: control.scale)
        Group {
            if control.kind.isSlider {
                slider(size)
            } else {
                button
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private var button: some View {
        let on = value != 0
        let shape = RoundedRectangle(cornerRadius: control.kind == .toggle ? 24 : 100, style: .continuous)
        return ZStack {
            shape.fill(LinearGradient(colors: [tint.opacity(on ? 1 : 0.55), tint.opacity(on ? 0.85 : 0.28)],
                                      startPoint: .top, endPoint: .bottom))
            shape.strokeBorder(tint.opacity(on ? 1 : 0.8), lineWidth: 2)
            label.padding(8)
        }
        .shadow(color: tint.opacity(on ? 0.7 : 0), radius: 18)
        .scaleEffect(on && control.kind == .button ? 0.93 : 1)
        .animation(.easeOut(duration: 0.08), value: on)
    }

    private var label: some View {
        Text(control.name)
            .font(.system(size: 15 * max(0.9, control.scale), weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.6)
    }

    private func slider(_ size: CGSize) -> some View {
        let vertical = control.kind == .verticalSlider
        let thickness = vertical ? size.width : size.height
        let travel = (vertical ? size.height : size.width) - thickness
        let range = control.range
        let fraction = CGFloat(value - range.lowerBound) / CGFloat(range.upperBound - range.lowerBound)
        let offset = (fraction - 0.5) * travel
        let shape = RoundedRectangle(cornerRadius: thickness / 2, style: .continuous)

        return ZStack {
            shape.fill(Color.white.opacity(0.07))
            shape.strokeBorder(tint.opacity(0.6), lineWidth: 2)
            Circle()
                .fill(LinearGradient(colors: [tint, tint.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                .frame(width: thickness - 12, height: thickness - 12)
                .overlay(Text("\(value)")
                    .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundColor(.white))
                .shadow(color: tint.opacity(0.6), radius: 10)
                .offset(x: vertical ? 0 : offset, y: vertical ? -offset : 0)
        }
        .overlay(alignment: vertical ? .bottom : .center) {
            label
                .fixedSize()
                .offset(y: vertical ? 24 : size.height / 2 + 14)
        }
    }
}

/// A control the user can operate.
struct LiveControl: View {
    let control: PadControl
    @EnvironmentObject private var manager: HubManager
    @State private var value = 0

    var body: some View {
        ControlFace(control: control, value: value)
            .overlay(TouchArea(changed: touch, ended: release))
            .onAppear { value = manager.value(of: control) }
            .onReceive(manager.objectWillChange.receive(on: DispatchQueue.main)) { _ in
                value = manager.value(of: control)
            }
    }

    private func set(_ new: Int) {
        guard new != value else { return }
        value = new
        manager.set(control, value: new)
    }

    private func touch(_ point: CGPoint, _ size: CGSize) {
        switch control.kind {
        case .button:
            if value == 0 { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
            set(1)
        case .toggle:
            // Flip once per touch, ignore finger movement.
            if !toggled {
                toggled = true
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                set(value == 0 ? 1 : 0)
            }
        case .verticalSlider, .horizontalSlider:
            let vertical = control.kind == .verticalSlider
            let thickness = vertical ? size.width : size.height
            let travel = max(1, (vertical ? size.height : size.width) - thickness)
            let position = (vertical ? size.height - point.y : point.x) - thickness / 2
            let fraction = min(1, max(0, position / travel))
            let range = control.range
            var new = range.lowerBound + Int((fraction * CGFloat(range.upperBound - range.lowerBound)).rounded())
            if abs(new) <= 5 { new = 0 }
            set(new)
        }
    }

    @State private var toggled = false

    private func release() {
        toggled = false
        if control.kind == .button || (control.kind.isSlider && control.springBack) {
            set(0)
        }
    }
}

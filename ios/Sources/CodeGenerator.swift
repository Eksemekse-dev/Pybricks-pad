import Foundation

/// Builds a Pybricks program skeleton matching the controls on the pad.
enum CodeGenerator {
    static func quote(_ text: String) -> String {
        let escaped = text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }

    static func program(for controls: [PadControl]) -> String {
        var lines = [
            "from pybricks.iodevices import PhonePad",
            "from pybricks.pupdevices import Motor",
            "from pybricks.parameters import Port",
            "from pybricks.tools import wait",
            "",
            "# required=True: program czeka na telefon.",
            "# required=False: dziala tez bez telefonu.",
            "pad = PhonePad(required=False)",
            "# motor = Motor(Port.A)",
            "",
        ]

        for (index, control) in controls.enumerated() where !control.kind.isSlider {
            let name = quote(control.name)
            lines += [
                "@pad.on_press(\(name))",
                "def press_\(index)():",
                "    print(\(name), \"wcisniety\")",
                "",
                "@pad.on_release(\(name))",
                "def release_\(index)():",
                "    pass  # np. motor.stop()",
                "",
            ]
        }

        let sliders = controls.filter { $0.kind.isSlider }
        lines.append("while True:")
        lines.append("    pad.update()")
        for (index, control) in sliders.enumerated() {
            lines.append("    slider_\(index) = pad.value(\(quote(control.name)))  # \(control.range.lowerBound)..\(control.range.upperBound)")
            lines.append("    # motor.dc(slider_\(index))")
        }
        lines.append("    wait(10)")
        return lines.joined(separator: "\n") + "\n"
    }
}

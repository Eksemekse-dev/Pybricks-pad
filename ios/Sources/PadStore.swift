import Foundation

/// The pad layout, saved in UserDefaults.
final class PadStore: ObservableObject {
    @Published var controls: [PadControl] {
        didSet { save() }
    }

    private static let key = "pad.controls"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([PadControl].self, from: data) {
            controls = saved
        } else {
            controls = [
                PadControl(name: "gaz", kind: .verticalSlider, x: 0.12, y: 0.52),
                PadControl(name: "skret", kind: .horizontalSlider, x: 0.76, y: 0.74, color: 1),
                PadControl(name: "klakson", kind: .button, x: 0.72, y: 0.30, color: 2),
                PadControl(name: "swiatla", kind: .toggle, x: 0.86, y: 0.30, color: 3),
            ]
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(controls) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }

    /// Names are the link to the Python code, so keep them unique and short.
    func uniqueName(_ wanted: String, excluding id: UUID? = nil) -> String {
        let taken = Set(controls.filter { $0.id != id }.map(\.name))
        let base = PadProtocol.clipName(wanted.isEmpty ? "przycisk" : wanted)
        var name = base
        var number = 2
        while taken.contains(name) {
            var stem = base
            while (stem + "\(number)").utf8.count > PadProtocol.maxNameBytes { stem.removeLast() }
            name = stem + "\(number)"
            number += 1
        }
        return name
    }
}

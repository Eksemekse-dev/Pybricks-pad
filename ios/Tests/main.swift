// Command line tests for the parts without UI. See .github/workflows/ios.yml.
import Foundation

func check(_ condition: Bool, _ message: String) {
    if !condition {
        print("FAIL: \(message)")
        exit(1)
    }
}

typealias Record = PadProtocol.Record

check(PadProtocol.encode(Record(name: "gaz", isSlider: false, value: 1)) == [3, 1, 103, 97, 122], "button")
check(PadProtocol.encode(Record(name: "s", isSlider: true, value: -50)) == [0x81, 206, 115], "slider")
check(PadProtocol.encode(Record(name: "s", isSlider: true, value: 900))[1] == 100, "clamp")
check(PadProtocol.clipName("światłaświatłaświatła").utf8.count <= 16, "clip")

var queue: [Record] = []
PadProtocol.enqueue(Record(name: "s", isSlider: true, value: 1), into: &queue)
PadProtocol.enqueue(Record(name: "a", isSlider: false, value: 1), into: &queue)
PadProtocol.enqueue(Record(name: "a", isSlider: false, value: 0), into: &queue)
PadProtocol.enqueue(Record(name: "s", isSlider: true, value: 9), into: &queue)
check(queue.count == 3 && queue[0].value == 9, "slider coalesces, button edges stay")

let first = PadProtocol.takeMessage(from: &queue, limit: 8)
check(first == Data([0x07, 0x50, 0x50, 0x81, 9, 115]), "message respects the limit")
let rest = PadProtocol.takeMessage(from: &queue, limit: 100)
check(rest == Data([0x07, 0x50, 0x50, 1, 1, 97, 1, 0, 97]), "rest in one message")
check(PadProtocol.takeMessage(from: &queue, limit: 100) == nil, "empty")

check(PadProtocol.programRunning(event: Data([0, 0x40, 0, 0, 0, 0, 0])) == true, "running")
check(PadProtocol.programRunning(event: Data([0, 0x08, 0, 0, 0])) == false, "idle")
check(PadProtocol.programRunning(event: Data([1, 0x40, 0, 0, 0])) == nil, "stdout")

let controls = [
    PadControl(name: "klakson", kind: .button),
    PadControl(name: "g\"az", kind: .verticalSlider),
]
let code = CodeGenerator.program(for: controls)
if CommandLine.arguments.count > 1 {
    try! code.write(toFile: CommandLine.arguments[1], atomically: true, encoding: .utf8)
}
let auto = [
    PadControl(name: "gaz", kind: .verticalSlider),
    PadControl(name: "skret", kind: .horizontalSlider),
    PadControl(name: "a", kind: .button),
    PadControl(name: "b", kind: .toggle, input: .a),
]
let mapped = GamepadInput.map(auto)
check(mapped[auto[0].id] == .leftY && mapped[auto[1].id] == .rightX, "sticks")
check(mapped[auto[2].id] == .b && mapped[auto[3].id] == .a, "explicit input is not given twice")
check(auto[0].gamepadValue(0.05) == 0 && auto[0].gamepadValue(-1) == -100, "dead zone and range")
check(auto[2].gamepadValue(0.9) == 1 && auto[2].gamepadValue(0.2) == 0, "button threshold")

let packet = CamProtocol.packet(Data([1, 2, 3]))
check(CamProtocol.length(of: Data(packet.prefix(4))) == 3, "frame length")
check(CamProtocol.length(of: Data([0xFF, 0, 0, 0])) == nil, "huge frame refused")
print("swift: OK")

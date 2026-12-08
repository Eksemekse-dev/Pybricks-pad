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

let first = PadProtocol.takeMessage(from: &queue, limit: 9)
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
print("swift: OK")

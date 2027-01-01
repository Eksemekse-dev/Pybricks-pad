import Foundation

/// BuWizz 3.0 Pro commands, as used by BuWizzPad.
enum BuWizzProtocol {
    static let servoMode: UInt8 = 0x15
    static let pwmMode: UInt8 = 0x10

    /// What the pad asks the brick to do.
    struct Output: Equatable {
        /// Ports 1-6, -127...127.
        var power = [Int](repeating: 0, count: 6)
        /// Servo ports (0-3) and their angle from the centre in degrees.
        var servo: [Int: Int] = [:]
    }

    /// Controls which share a port are added up.
    static func mix(_ controls: [PadControl], value: (PadControl) -> Int) -> Output {
        var output = Output()
        let servoPorts = Set(controls.compactMap { $0.buwizz }.filter(\.isServo).map(\.port))
        var trims: [Int: Int] = [:]
        for control in controls {
            guard let target = control.buwizz, (0..<6).contains(target.port) else { continue }
            let input = Double(value(control)) / (control.kind.isSlider ? 100 : 1)
            let amount = input * (target.invert ? -1 : 1)
            if servoPorts.contains(target.port) {
                // A port is either a servo or a motor, never both.
                guard target.isServo else { continue }
                let limit = input < 0 ? target.angleLeft ?? target.angle : target.angle
                output.servo[target.port, default: 0] += Int((amount * Double(limit)).rounded())
                if let trim = target.trim { trims[target.port] = trim }
            } else {
                let power = output.power[target.port] + Int((amount * Double(target.power) * 1.27).rounded())
                output.power[target.port] = max(-127, min(127, power))
            }
        }
        for (port, angle) in output.servo {
            output.servo[port] = max(-180, min(180, angle + (trims[port] ?? 0)))
        }
        return output
    }

    static func little(_ value: Int32) -> [UInt8] {
        withUnsafeBytes(of: value.littleEndian) { Array($0) }
    }

    static func motors(_ output: Output, zero: [Int32]) -> [UInt8] {
        var bytes: [UInt8] = [0x31]
        for port in 0..<4 {
            let value = output.servo[port].map { zero[port] &+ Int32($0) } ?? Int32(output.power[port])
            bytes += little(value)
        }
        bytes += [UInt8(bitPattern: Int8(output.power[4])), UInt8(bitPattern: Int8(output.power[5]))]
        return bytes + [0, 0] // brake and LUT flags
    }

    static func portModes(servo: Set<Int>) -> [UInt8] {
        [0x50] + (0..<4).map { servo.contains($0) ? servoMode : pwmMode }
    }

    static func servoReference(_ refs: [Int32]) -> [UInt8] {
        [0x52] + refs.flatMap(little)
    }

    /// Default servo PID values, the same as in BrickController2.
    static func pid(port: Int) -> [UInt8] {
        let params: [Float] = [0, 0, 0.6, 0.5, 0.01, -1, 20, 50]
        var bytes: [UInt8] = [0x53, UInt8(port)]
        bytes += params.flatMap { little(Int32(bitPattern: $0.bitPattern)) }
        return bytes + [127, 5, 10, servoMode]
    }

    /// Encoder positions of the four PU ports, from a status report.
    static func positions(status: Data) -> [Int32]? {
        let bytes = [UInt8](status)
        guard bytes.count >= 54, bytes[0] == 0x01 else { return nil }
        return (0..<4).map { port in
            let offset = 26 + port * 8
            let raw = (0..<4).reduce(UInt32(0)) { $0 | UInt32(bytes[offset + $1]) << (8 * $1) }
            return Int32(bitPattern: raw)
        }
    }
}

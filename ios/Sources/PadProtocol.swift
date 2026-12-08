import Foundation

/// Wire format shared with the firmware (pb_type_iodevices_phonepad.c).
enum PadProtocol {
    static let maxNameBytes = 16
    static let maxControls = 24

    static let stopProgram = Data([0x00])
    static let startProgram = Data([0x01])
    /// Write app data command followed by the PhonePad marker (offset 0x5050).
    static let header: [UInt8] = [0x07, 0x50, 0x50]

    struct Record: Equatable {
        var name: String
        var isSlider: Bool
        var value: Int
    }

    static func clipName(_ name: String) -> String {
        var result = name
        while result.utf8.count > maxNameBytes { result.removeLast() }
        return result
    }

    static func encode(_ record: Record) -> [UInt8] {
        let name = Array(clipName(record.name).utf8)
        let value = Int8(max(-100, min(100, record.value)))
        let first = UInt8(name.count) | (record.isSlider ? 0x80 : 0)
        return [first, UInt8(bitPattern: value)] + name
    }

    /// Takes as many records from the front of the queue as fit in one write.
    static func takeMessage(from queue: inout [Record], limit: Int) -> Data? {
        var bytes = header
        while let record = queue.first {
            if record.name.isEmpty {
                queue.removeFirst()
                continue
            }
            let encoded = encode(record)
            if bytes.count + encoded.count > limit && bytes.count > header.count { break }
            bytes += encoded
            queue.removeFirst()
        }
        return bytes.count > header.count ? Data(bytes) : nil
    }

    /// Sliders only need their newest position. Button edges must all arrive.
    static func enqueue(_ record: Record, into queue: inout [Record]) {
        if record.isSlider, let index = queue.firstIndex(where: { $0.name == record.name }) {
            queue[index] = record
        } else {
            queue.append(record)
        }
    }

    /// True if the status report says a user program is running.
    static func programRunning(event: Data) -> Bool? {
        let bytes = [UInt8](event)
        guard bytes.count >= 5, bytes[0] == 0x00 else { return nil }
        return bytes[1] & (1 << 6) != 0
    }
}

import Foundation

/// Wire format between PybricksCam and PybricksPad.
/// Viewer sends the 6 digit code, the host answers with frames:
/// 4 bytes of big endian length followed by a JPEG.
enum CamProtocol {
    static let service = "_pybrickscam._tcp"
    static let codeLength = 6
    /// Fixed, so the viewer can also connect by IP address alone.
    static let port: UInt16 = 5055
    static let maxFrame = 2_000_000

    static func packet(_ jpeg: Data) -> Data {
        var length = UInt32(jpeg.count).bigEndian
        var data = Data(bytes: &length, count: 4)
        data.append(jpeg)
        return data
    }

    /// Nil for a length which cannot be a real frame.
    static func length(of header: Data) -> Int? {
        guard header.count == 4 else { return nil }
        let value = header.reduce(0) { $0 << 8 | Int($1) }
        return value > 0 && value <= maxFrame ? value : nil
    }
}

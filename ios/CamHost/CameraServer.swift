import AVFoundation
import CoreImage
import Network
import UIKit

/// Captures the camera and streams JPEG frames to viewers which know the code.
final class CameraServer: NSObject, ObservableObject {
    @Published private(set) var status = "Uruchamiam…"
    let code: String
    let session = AVCaptureSession()

    private final class Viewer {
        let connection: NWConnection
        var allowed = false
        var busy = false
        init(_ connection: NWConnection) { self.connection = connection }
    }

    /// Everything below is only touched on this queue.
    private let queue = DispatchQueue(label: "camera")
    private let output = AVCaptureVideoDataOutput()
    private let context = CIContext()
    private var listener: NWListener?
    private var viewers: [Viewer] = []
    private var wrongCodes = 0
    private var advertise = true
    @Published private(set) var addresses: [String] = []
    private var position = AVCaptureDevice.Position.back
    private var lastFrame = CMTime.zero
    private var orientation = AVCaptureVideoOrientation.landscapeRight

    override init() {
        if let saved = UserDefaults.standard.string(forKey: "cam.code") {
            code = saved
        } else {
            code = String(format: "%06d", Int.random(in: 0...999_999))
            UserDefaults.standard.set(code, forKey: "cam.code")
        }
        super.init()
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        NotificationCenter.default.addObserver(self, selector: #selector(rotated),
                                               name: UIDevice.orientationDidChangeNotification, object: nil)
    }

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { granted in
            self.queue.async {
                guard granted else { return self.show("Włącz dostęp do aparatu w Ustawieniach.") }
                if self.session.inputs.isEmpty { self.configure() }
                if !self.session.isRunning { self.session.startRunning() }
                if self.listener == nil { self.listen() }
            }
        }
    }

    func stop() {
        queue.async {
            self.listener?.cancel()
            self.listener = nil
            self.viewers.forEach { $0.connection.cancel() }
            self.viewers = []
            self.session.stopRunning()
        }
    }

    func flip() {
        queue.async {
            self.position = self.position == .back ? .front : .back
            self.configure()
        }
    }

    @objc private func rotated() {
        let device = UIDevice.current.orientation
        queue.async {
            // Device and video landscape directions are opposite to each other.
            if device == .landscapeLeft { self.orientation = .landscapeRight }
            else if device == .landscapeRight { self.orientation = .landscapeLeft }
            else { return }
            self.applyOrientation()
        }
    }

    private func configure() {
        session.beginConfiguration()
        session.sessionPreset = .vga640x480
        session.inputs.forEach(session.removeInput)
        if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
           let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) {
            session.addInput(input)
        }
        if session.outputs.isEmpty && session.canAddOutput(output) {
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: queue)
            session.addOutput(output)
        }
        applyOrientation()
        session.commitConfiguration()
    }

    private func applyOrientation() {
        guard let connection = output.connection(with: .video), connection.isVideoOrientationSupported else { return }
        connection.videoOrientation = orientation
    }

    private func listen() {
        let parameters = NWParameters.tcp
        // Also works directly between two iPhones without a router.
        parameters.includePeerToPeer = advertise
        parameters.allowLocalEndpointReuse = true
        guard let listener = try? NWListener(using: parameters, on: NWEndpoint.Port(rawValue: CamProtocol.port)!) else { return show("Nie można uruchomić serwera.") }
        if advertise {
            listener.service = NWListener.Service(name: UIDevice.current.name, type: CamProtocol.service)
        }
        listener.newConnectionHandler = { [weak self] in self?.accept($0) }
        listener.stateUpdateHandler = { [weak self, weak listener] state in
            guard let self, let listener, self.listener === listener else { return }
            switch state {
            case .ready:
                self.report()
            case .waiting(let error):
                self.show(Self.explain(error))
            case .failed(let error):
                listener.cancel()
                self.listener = nil
                self.show(Self.explain(error))
                // Try again, every other time without automatic discovery,
                // so connecting by IP address still works.
                self.advertise.toggle()
                self.queue.asyncAfter(deadline: .now() + 3) {
                    if self.listener == nil && self.session.isRunning { self.listen() }
                }
            default:
                break
            }
        }
        listener.start(queue: queue)
        self.listener = listener
    }

    /// IPv4 addresses on Wi-Fi and on the personal hotspot.
    private static func localAddresses() -> [String] {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return [] }
        defer { freeifaddrs(list) }
        var result: [String] = []
        var next = list
        while let entry = next {
            next = entry.pointee.ifa_next
            let interface = String(cString: entry.pointee.ifa_name)
            guard interface.hasPrefix("en") || interface.hasPrefix("bridge"),
                  let address = entry.pointee.ifa_addr, address.pointee.sa_family == UInt8(AF_INET) else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count),
                           nil, 0, NI_NUMERICHOST) == 0 {
                result.append(String(cString: host))
            }
        }
        return result
    }

    private static func explain(_ error: NWError) -> String {
        // -65570: the user has not allowed access to the local network.
        if case .dns(let code) = error, code == -65570 {
            return "Włącz: Ustawienia → PybricksCam → Sieć lokalna."
        }
        return "Błąd sieci (\(error)). Próbuję ponownie…"
    }

    private func accept(_ connection: NWConnection) {
        // Ten wrong codes block new viewers until the app is restarted.
        guard wrongCodes < 10, viewers.count < 4 else { return connection.cancel() }
        let viewer = Viewer(connection)
        viewers.append(viewer)
        connection.stateUpdateHandler = { [weak self, weak viewer] state in
            guard let self, let viewer else { return }
            switch state {
            case .failed, .cancelled: self.drop(viewer)
            default: break
            }
        }
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: CamProtocol.codeLength,
                           maximumLength: CamProtocol.codeLength) { [weak self, weak viewer] data, _, _, _ in
            guard let self, let viewer else { return }
            if data == Data(self.code.utf8) {
                viewer.allowed = true
                self.report()
                self.watch(viewer)
            } else {
                self.wrongCodes += 1
                self.drop(viewer)
            }
        }
    }

    /// The viewer sends nothing more, so any end of reading means it left.
    private func watch(_ viewer: Viewer) {
        viewer.connection.receive(minimumIncompleteLength: 1, maximumLength: 64) { [weak self, weak viewer] _, _, done, error in
            guard let self, let viewer else { return }
            if done || error != nil { self.drop(viewer) } else { self.watch(viewer) }
        }
    }

    private func drop(_ viewer: Viewer) {
        guard let index = viewers.firstIndex(where: { $0 === viewer }) else { return }
        viewers.remove(at: index)
        viewer.connection.cancel()
        report()
    }

    private func report() {
        let count = viewers.filter(\.allowed).count
        let found = Self.localAddresses()
        DispatchQueue.main.async { self.addresses = found }
        show(count == 0 ? "Czekam na PybricksPad…" : "Oglądający: \(count)")
    }

    private func show(_ text: String) {
        DispatchQueue.main.async { self.status = text }
    }
}

extension CameraServer: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        // At most about 20 frames per second, and none for slow viewers,
        // so the picture never lags behind.
        let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        guard CMTimeGetSeconds(CMTimeSubtract(time, lastFrame)) >= 0.045 else { return }
        let ready = viewers.filter { $0.allowed && !$0.busy }
        guard !ready.isEmpty, let pixels = CMSampleBufferGetImageBuffer(sampleBuffer),
              let jpeg = context.jpegRepresentation(
                of: CIImage(cvPixelBuffer: pixels), colorSpace: CGColorSpaceCreateDeviceRGB(),
                options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.5])
        else { return }
        lastFrame = time
        let packet = CamProtocol.packet(jpeg)
        for viewer in ready {
            viewer.busy = true
            viewer.connection.send(content: packet, completion: .contentProcessed { [weak self, weak viewer] error in
                guard let self, let viewer else { return }
                viewer.busy = false
                if error != nil { self.drop(viewer) }
            })
        }
    }
}

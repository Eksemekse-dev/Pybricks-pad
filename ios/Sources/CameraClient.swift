import Network
import SwiftUI
import UIKit

/// Finds PybricksCam hosts and receives the picture from one of them.
/// Everything runs on the main queue.
final class CameraClient: ObservableObject {
    @Published private(set) var hosts: [String] = []
    @Published private(set) var image: UIImage?
    @Published private(set) var status = "Wyłączona"
    @Published private(set) var selected = UserDefaults.standard.string(forKey: "cam.host")
    @Published var code = UserDefaults.standard.string(forKey: "cam.code") ?? ""

    /// For connecting without discovery. The default is the phone which shares its hotspot.
    @Published var address = UserDefaults.standard.string(forKey: "cam.address") ?? "172.20.10.1"

    private var browser: NWBrowser?
    private var endpoints: [String: NWEndpoint] = [:]
    private var connection: NWConnection?

    func start() {
        guard browser == nil else { return }
        let parameters = NWParameters()
        parameters.includePeerToPeer = true
        let browser = NWBrowser(for: .bonjour(type: CamProtocol.service, domain: nil), using: parameters)
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            guard let self else { return }
            self.endpoints = [:]
            for result in results {
                if case let .service(name, _, _, _) = result.endpoint { self.endpoints[name] = result.endpoint }
            }
            self.hosts = self.endpoints.keys.sorted()
            if self.connection == nil { self.open() }
        }
        browser.start(queue: .main)
        self.browser = browser
        open()
    }

    func stop() {
        browser?.cancel()
        browser = nil
        close()
    }

    func connect(_ host: String) {
        selected = host
        UserDefaults.standard.set(host, forKey: "cam.host")
        UserDefaults.standard.set(code, forKey: "cam.code")
        close()
        start()
        open()
    }

    func connectByAddress() {
        address = address.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        UserDefaults.standard.set(address, forKey: "cam.address")
        connect("ip:" + address)
    }

    func disconnect() {
        selected = nil
        UserDefaults.standard.removeObject(forKey: "cam.host")
        close()
    }

    private func close() {
        connection?.cancel()
        connection = nil
        image = nil
        status = "Wyłączona"
    }

    private func open() {
        guard connection == nil, let selected, code.count == CamProtocol.codeLength else { return }
        let endpoint: NWEndpoint
        if selected.hasPrefix("ip:") {
            endpoint = .hostPort(host: NWEndpoint.Host(String(selected.dropFirst(3))),
                                 port: NWEndpoint.Port(rawValue: CamProtocol.port)!)
        } else if let found = endpoints[selected] {
            endpoint = found
        } else {
            return
        }
        let parameters = NWParameters.tcp
        parameters.includePeerToPeer = true
        let connection = NWConnection(to: endpoint, using: parameters)
        self.connection = connection
        status = "Łączę…"
        connection.stateUpdateHandler = { [weak self, weak connection] state in
            guard let self, let connection, self.connection === connection else { return }
            switch state {
            case .ready:
                connection.send(content: Data(self.code.utf8), completion: .contentProcessed { _ in })
                self.readHeader(connection)
            case .failed, .waiting:
                self.retry(connection)
            default:
                break
            }
        }
        connection.start(queue: .main)
    }

    private func readHeader(_ connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 4, maximumLength: 4) { [weak self] data, _, _, _ in
            guard let self, self.connection === connection else { return }
            guard let data, let length = CamProtocol.length(of: data) else { return self.retry(connection) }
            self.readFrame(connection, length)
        }
    }

    private func readFrame(_ connection: NWConnection, _ length: Int) {
        connection.receive(minimumIncompleteLength: length, maximumLength: length) { [weak self] data, _, _, _ in
            guard let self, self.connection === connection else { return }
            guard let data, data.count == length else { return self.retry(connection) }
            if let image = UIImage(data: data) {
                self.image = image
                self.status = "Połączona"
            }
            self.readHeader(connection)
        }
    }

    private func retry(_ failed: NWConnection) {
        failed.cancel()
        image = nil
        status = "Brak obrazu. Sprawdź kod i drugi telefon."
        // Keep `connection` set meanwhile, so browsing does not start a second one.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self, self.connection === failed else { return }
            self.connection = nil
            self.open()
        }
    }
}

struct CameraView: View {
    @EnvironmentObject private var camera: CameraClient
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Kod z drugiego iPhone'a") {
                    TextField("6 cyfr", text: $camera.code)
                        .keyboardType(.numberPad)
                }
                Section {
                    if camera.hosts.isEmpty {
                        Text("Szukam… Otwórz PybricksCam na drugim telefonie.")
                            .foregroundColor(.secondary)
                    }
                    ForEach(camera.hosts, id: \.self) { host in
                        Button {
                            camera.connect(host)
                        } label: {
                            HStack {
                                Text(host)
                                Spacer()
                                if camera.selected == host { Image(systemName: "checkmark") }
                            }
                        }
                        .disabled(camera.code.count != CamProtocol.codeLength)
                    }
                } header: {
                    Text("Kamery")
                } footer: {
                    Text(camera.status)
                }
                Section {
                    TextField("172.20.10.1", text: $camera.address)
                        .keyboardType(.decimalPad)
                    Button("Połącz po IP") { camera.connectByAddress() }
                        .disabled(camera.code.count != CamProtocol.codeLength || camera.address.isEmpty)
                } header: {
                    Text("Hotspot / adres IP")
                } footer: {
                    Text("Wpisz IP widoczne w PybricksCam. Gdy hotspot udostępnia telefon z kamerą, to 172.20.10.1.")
                }
                if camera.selected != nil {
                    Button("Wyłącz kamerę", role: .destructive) { camera.disconnect() }
                }
            }
            .navigationTitle("Kamera")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Gotowe") { dismiss() }
                }
            }
        }
    }
}

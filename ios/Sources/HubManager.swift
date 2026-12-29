import CoreBluetooth
import SwiftUI

private let serviceUUID = CBUUID(string: "C5F50001-8280-46DA-89F4-6D8051E4AEEF")
private let commandUUID = CBUUID(string: "C5F50002-8280-46DA-89F4-6D8051E4AEEF")
private let capabilitiesUUID = CBUUID(string: "C5F50003-8280-46DA-89F4-6D8051E4AEEF")

/// One hub, either found by scanning or remembered from before.
final class Hub: ObservableObject, Identifiable {
    let id: UUID
    @Published var name: String
    @Published var isReady = false
    @Published var isProgramRunning = false
    /// The user wants this hub: connect whenever it is visible.
    @Published var isWanted = false

    var peripheral: CBPeripheral?
    var command: CBCharacteristic?
    /// Largest command the hub says it accepts.
    var hubLimit = Int.max
    var queue: [PadProtocol.Record] = []
    var writeStarted: Date?

    init(id: UUID, name: String) {
        self.id = id
        self.name = name
    }
}

/// Connects to any number of Pybricks hubs and mirrors the pad state to them.
final class HubManager: NSObject, ObservableObject {
    @Published private(set) var hubs: [Hub] = []
    @Published private(set) var bluetoothMessage: String?

    private var central: CBCentralManager!
    private var values: [UUID: (control: PadControl, value: Int)] = [:]
    private var timer: Timer?
    private var lastResync = Date.distantPast
    private static let key = "pad.hubs"

    override init() {
        super.init()
        let saved = UserDefaults.standard.dictionary(forKey: Self.key) as? [String: String] ?? [:]
        hubs = saved.compactMap { entry in
            guard let id = UUID(uuidString: entry.key) else { return nil }
            let hub = Hub(id: id, name: entry.value)
            hub.isWanted = true
            return hub
        }.sorted { $0.name < $1.name }
        central = CBCentralManager(delegate: self, queue: .main)
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.tick()
        }
        // Common modes keep it running while the user is touching the screen.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    var readyCount: Int { hubs.filter(\.isReady).count }

    // MARK: - User actions

    func scan() {
        guard central.state == .poweredOn else { return }
        central.scanForPeripherals(withServices: [serviceUUID])
    }

    func stopScan() {
        if central.state == .poweredOn { central.stopScan() }
    }

    func connect(_ hub: Hub) {
        hub.isWanted = true
        remember()
        if let peripheral = hub.peripheral {
            central.connect(peripheral)
        }
        objectWillChange.send()
    }

    func disconnect(_ hub: Hub) {
        hub.isWanted = false
        remember()
        if let peripheral = hub.peripheral {
            central.cancelPeripheralConnection(peripheral)
        }
        reset(hub)
    }

    func startProgram(_ hub: Hub) { send(PadProtocol.startProgram, to: hub) }
    func stopProgram(_ hub: Hub) { send(PadProtocol.stopProgram, to: hub) }

    // MARK: - Pad state

    func set(_ control: PadControl, value: Int) {
        if values[control.id]?.value == value { return }
        objectWillChange.send()
        values[control.id] = (control, value)
        for hub in hubs where hub.isReady && receives(hub, control) {
            PadProtocol.enqueue(record(control, value), into: &hub.queue)
            pump(hub)
        }
    }

    func value(of control: PadControl) -> Int {
        values[control.id]?.value ?? 0
    }

    /// Releases everything, for example when the app goes to the background.
    func releaseAll() {
        for entry in values.values where entry.value != 0 {
            if entry.control.kind == .button || (entry.control.kind.isSlider && entry.control.springBack) {
                set(entry.control, value: 0)
            }
        }
        objectWillChange.send()
    }

    /// Sets everything to zero and forgets it. Used before editing the layout,
    /// so removed or renamed controls do not stay active on the hubs.
    func clearAll() {
        for entry in values.values {
            set(entry.control, value: 0)
        }
        values = [:]
        objectWillChange.send()
    }

    // MARK: - Sending

    private func receives(_ hub: Hub, _ control: PadControl) -> Bool {
        control.hubs.isEmpty || control.hubs.contains(hub.id)
    }

    private func record(_ control: PadControl, _ value: Int) -> PadProtocol.Record {
        PadProtocol.Record(name: control.name, isSlider: control.kind.isSlider, value: value)
    }

    private func send(_ data: Data, to hub: Hub) {
        guard let peripheral = hub.peripheral, let command = hub.command else { return }
        peripheral.writeValue(data, for: command, type: .withResponse)
    }

    /// One write in flight per hub, so a slow hub does not delay the others.
    private func pump(_ hub: Hub) {
        guard hub.isReady, hub.writeStarted == nil, let peripheral = hub.peripheral else { return }
        let limit = min(hub.hubLimit, peripheral.maximumWriteValueLength(for: .withoutResponse))
        guard let data = PadProtocol.takeMessage(from: &hub.queue, limit: limit) else { return }
        hub.writeStarted = Date()
        send(data, to: hub)
    }

    private func tick() {
        // Resend the full state twice a second. This brings a freshly started
        // program up to date and repairs anything that got lost.
        let resync = Date().timeIntervalSince(lastResync) > 0.5
        if resync { lastResync = Date() }

        for hub in hubs where hub.isReady {
            if let started = hub.writeStarted, Date().timeIntervalSince(started) > 1 {
                hub.writeStarted = nil
            }
            if resync && hub.queue.isEmpty {
                hub.queue = values.values
                    .filter { receives(hub, $0.control) }
                    .map { record($0.control, $0.value) }
            }
            pump(hub)
        }
    }

    private func reset(_ hub: Hub) {
        hub.isReady = false
        hub.isProgramRunning = false
        hub.command = nil
        hub.queue = []
        hub.writeStarted = nil
        objectWillChange.send()
    }

    private func remember() {
        let wanted = hubs.filter(\.isWanted).map { ($0.id.uuidString, $0.name) }
        UserDefaults.standard.set(Dictionary(uniqueKeysWithValues: wanted), forKey: Self.key)
    }

    private func hub(for peripheral: CBPeripheral) -> Hub? {
        hubs.first { $0.id == peripheral.identifier }
    }
}

extension HubManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            bluetoothMessage = nil
            // A pending connect never times out, so this also covers hubs
            // which are switched on later.
            for peripheral in central.retrievePeripherals(withIdentifiers: hubs.filter(\.isWanted).map(\.id)) {
                guard let hub = hub(for: peripheral) else { continue }
                hub.peripheral = peripheral
                peripheral.delegate = self
                central.connect(peripheral)
            }
        case .unauthorized:
            bluetoothMessage = "Włącz dostęp do Bluetooth dla PybricksPad w Ustawieniach."
        case .poweredOff:
            bluetoothMessage = "Bluetooth jest wyłączony."
        default:
            bluetoothMessage = nil
        }
        if central.state != .poweredOn {
            hubs.forEach(reset)
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let advertised = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        if let hub = hub(for: peripheral) {
            if let advertised, hub.name != advertised { hub.name = advertised }
            hub.peripheral = peripheral
        } else {
            let hub = Hub(id: peripheral.identifier, name: advertised ?? peripheral.name ?? "Pybricks")
            hub.peripheral = peripheral
            hubs.append(hub)
        }
        peripheral.delegate = self
        if hub(for: peripheral)?.isWanted == true && peripheral.state == .disconnected {
            central.connect(peripheral)
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        reconnect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        reconnect(peripheral)
    }

    private func reconnect(_ peripheral: CBPeripheral) {
        guard let hub = hub(for: peripheral) else { return }
        reset(hub)
        if hub.isWanted && central.state == .poweredOn {
            central.connect(peripheral)
        }
    }
}

extension HubManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] where service.uuid == serviceUUID {
            peripheral.discoverCharacteristics([commandUUID, capabilitiesUUID], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let hub = hub(for: peripheral) else { return }
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == commandUUID {
                hub.command = characteristic
                // Subscribing is what makes the hub report "connected".
                peripheral.setNotifyValue(true, for: characteristic)
            } else if characteristic.uuid == capabilitiesUUID {
                peripheral.readValue(for: characteristic)
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard let hub = hub(for: peripheral), characteristic.isNotifying else { return }
        hub.isReady = true
        lastResync = .distantPast
        objectWillChange.send()
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let hub = hub(for: peripheral), let data = characteristic.value else { return }
        if characteristic.uuid == capabilitiesUUID, data.count >= 2 {
            hub.hubLimit = Int(data[data.startIndex]) | Int(data[data.startIndex + 1]) << 8
        } else if let running = PadProtocol.programRunning(event: data), hub.isProgramRunning != running {
            hub.isProgramRunning = running
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let hub = hub(for: peripheral) else { return }
        hub.writeStarted = nil
        pump(hub)
    }
}

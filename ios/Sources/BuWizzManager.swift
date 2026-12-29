import CoreBluetooth
import Foundation

private let serviceUUID = CBUUID(string: "500592D1-74FB-4481-88B3-9919B1676E93")

/// One BuWizz 3.0 Pro, next to any number of Pybricks hubs.
/// It has its own Bluetooth central, so the two never get in each other's way.
final class BuWizzManager: NSObject, ObservableObject {
    @Published private(set) var isReady = false
    @Published private(set) var isWanted = false
    @Published private(set) var status = "Rozłączony"
    @Published private(set) var voltage: Double?

    /// Gives the current outputs. Set by the app.
    var output: () -> BuWizzProtocol.Output = { BuWizzProtocol.Output() }

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var characteristic: CBCharacteristic?
    private var timer: Timer?

    private var positions: [Int32]?
    private var zero: [Int32] = [0, 0, 0, 0]
    private var configured: Set<Int>?
    private var steps: [[UInt8]] = []

    private static let key = "buwizz.id"

    override init() {
        super.init()
        isWanted = UserDefaults.standard.string(forKey: Self.key) != nil
        central = CBCentralManager(delegate: self, queue: .main)
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func connect() {
        isWanted = true
        guard central.state == .poweredOn else {
            status = "Włącz Bluetooth"
            return
        }
        status = "Szukam…"
        if let saved = UserDefaults.standard.string(forKey: Self.key).flatMap(UUID.init(uuidString:)),
           let known = central.retrievePeripherals(withIdentifiers: [saved]).first {
            open(known)
        } else {
            central.scanForPeripherals(withServices: nil)
        }
    }

    /// Also forgets the brick, so another one can be picked next time.
    func disconnect() {
        isWanted = false
        UserDefaults.standard.removeObject(forKey: Self.key)
        if central.state == .poweredOn {
            central.stopScan()
            if let peripheral { central.cancelPeripheralConnection(peripheral) }
        }
        peripheral = nil
        reset()
        status = "Rozłączony"
    }

    /// The current motor positions become the servo centre.
    func recentre() {
        if let positions { zero = positions }
    }

    private func open(_ found: CBPeripheral) {
        peripheral = found
        found.delegate = self
        central.connect(found)
    }

    private func reset() {
        isReady = false
        characteristic = nil
        positions = nil
        configured = nil
        steps = []
        voltage = nil
    }

    private func write(_ bytes: [UInt8], reliably: Bool = false) {
        guard let peripheral, let characteristic else { return }
        let canSkip = characteristic.properties.contains(.writeWithoutResponse)
        let response = !canSkip || (reliably && characteristic.properties.contains(.write))
        peripheral.writeValue(Data(bytes), for: characteristic, type: response ? .withResponse : .withoutResponse)
    }

    /// Runs every 100 ms. Also called directly to stop quickly.
    func tick() {
        guard isReady, let positions else { return }
        let wanted = output()
        let servo = Set(wanted.servo.keys)
        if configured != servo { configure(servo, positions: positions) }
        if !steps.isEmpty {
            // One setup command per tick: the brick needs time between them.
            write(steps.removeFirst(), reliably: true)
        } else {
            write(BuWizzProtocol.motors(wanted, zero: zero))
        }
    }

    private func configure(_ servo: Set<Int>, positions: [Int32]) {
        let previous = configured ?? []
        configured = servo
        for port in servo.subtracting(previous) { zero[port] = positions[port] }
        let modes = BuWizzProtocol.portModes(servo: servo)
        guard !servo.isEmpty else {
            steps = [modes]
            return
        }
        var refs: [Int32] = [0, 0, 0, 0]
        var idle = BuWizzProtocol.Output()
        for port in servo {
            refs[port] = zero[port]
            idle.servo[port] = 0
        }
        let reference = BuWizzProtocol.servoReference(refs)
        steps = [[0x33] + [UInt8](repeating: 0, count: 12), reference]
        // The brick does not always accept the mode the first time.
        for _ in 0..<4 {
            steps.append(modes)
            steps += servo.sorted().map { BuWizzProtocol.pid(port: $0) }
            steps.append(reference)
            steps.append(BuWizzProtocol.motors(idle, zero: zero))
        }
    }
}

extension BuWizzManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            if isWanted { connect() }
        } else {
            reset()
            peripheral = nil
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover found: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? found.name ?? ""
        let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        guard name.localizedCaseInsensitiveContains("buwizz") || services.contains(serviceUUID) else { return }
        central.stopScan()
        open(found)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices(nil)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        reconnect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        reconnect(peripheral)
    }

    private func reconnect(_ lost: CBPeripheral) {
        guard lost === peripheral else { return }
        reset()
        if isWanted && central.state == .poweredOn {
            status = "Szukam…"
            central.connect(lost)
        }
    }
}

extension BuWizzManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        for service in peripheral.services ?? [] {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for found in service.characteristics ?? [] {
            let id = found.uuid.uuidString
            guard id.hasPrefix("50052901") || id == "2901" else { continue }
            characteristic = found
            peripheral.setNotifyValue(true, for: found)
            UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: Self.key)
            isReady = true
            status = "Połączony: \(peripheral.name ?? "BuWizz")"
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value, let found = BuWizzProtocol.positions(status: data) else { return }
        positions = found
        let volts = 9 + Double([UInt8](data)[2]) * 0.05
        if voltage != volts { voltage = volts }
    }
}

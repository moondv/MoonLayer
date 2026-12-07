import AppKit
import Foundation
import Combine
import CoreBluetooth

enum ConnectionState: String {
    case scanning = "스캔 중"
    case connected = "연결됨"
    case disconnected = "끊김"
}

/// 키가 눌릴 때마다 새로 생성되는 이벤트. id가 매번 달라서 같은 키를 연달아 눌러도 감지된다.
struct KeyEvent: Identifiable, Equatable {
    let id = UUID()
    let rawNumber: Int
}

/// 한 번이라도 연결해 본 기기. 이름은 사용자가 바꿀 수 있다.
struct DeviceRecord: Codable, Identifiable, Equatable {
    var id: UUID
    var originalName: String
    var customName: String?
    var lastSeen: Date

    var displayName: String {
        if let customName, !customName.trimmingCharacters(in: .whitespaces).isEmpty {
            return customName
        }
        return originalName
    }
}

final class BLEManager: NSObject, ObservableObject {

    static let serviceUUID = CBUUID(string: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E")
    static let notifyCharacteristicUUID = CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E")
    static let deviceName = "ESP32-Keypad"
    private static let mappingDefaultsKey = "BLEManager.keyMapping"
    private static let devicesDefaultsKey = "BLEManager.knownDevices"
    private static let autoReconnectKey = "BLEManager.autoReconnect"

    @Published var connectionState: ConnectionState = .disconnected
    @Published var lastKeyEvent: KeyEvent?
    /// 실제로 전송된 키 번호(rawNumber) → 화면에 표시할 위치(1...16) 매핑
    @Published private(set) var keyMapping: [Int: Int] = [:]

    @Published private(set) var knownDevices: [DeviceRecord] = []
    @Published private(set) var connectedDeviceID: UUID?
    @Published private(set) var rssi: Int?
    @Published private(set) var connectedSince: Date?
    @Published private(set) var totalPresses = 0
    /// 마지막으로 연결이 끊겼을 때의 시각과 사유
    @Published private(set) var lastDisconnect: String?
    @Published var autoReconnect: Bool {
        didSet { UserDefaults.standard.set(autoReconnect, forKey: Self.autoReconnectKey) }
    }

    private var centralManager: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var manuallyDisconnected = false
    private var rssiTimer: AnyCancellable?
    private var watchdog: AnyCancellable?
    private var wakeObserver: AnyCancellable?
    private var activity: NSObjectProtocol?

    override init() {
        if UserDefaults.standard.object(forKey: Self.autoReconnectKey) == nil {
            autoReconnect = true
        } else {
            autoReconnect = UserDefaults.standard.bool(forKey: Self.autoReconnectKey)
        }
        super.init()
        loadMapping()
        loadDevices()
        centralManager = CBCentralManager(delegate: self, queue: nil)

        // 백그라운드로 가도 macOS가 앱을 재우지 않게 해서 연결과 재연결이 멈추지 않게 한다.
        activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiatedAllowingIdleSystemSleep],
            reason: "BLE keypad connection"
        )
        // 끊긴 채로 오래 있으면 15초마다 다시 붙여 본다.
        watchdog = Timer.publish(every: 15, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.ensureConnecting() }
        // 잠자기에서 깨어나면 연결이 끊겨 있으니 바로 다시 붙인다.
        wakeObserver = NSWorkspace.shared.notificationCenter
            .publisher(for: NSWorkspace.didWakeNotification)
            .sink { [weak self] _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self?.ensureConnecting() }
            }
    }

    // MARK: 키 매핑

    /// 매핑이 없으면 원래 번호를 그대로 위치로 사용한다.
    func position(for rawNumber: Int) -> Int {
        keyMapping[rawNumber] ?? rawNumber
    }

    func mappedRawNumber(forPosition position: Int) -> Int? {
        keyMapping.first { $0.value == position }?.key
    }

    func mapKey(_ rawNumber: Int, toPosition position: Int) {
        keyMapping = keyMapping.filter { $0.value != position && $0.key != rawNumber }
        keyMapping[rawNumber] = position
        saveMapping()
    }

    func resetMapping() {
        keyMapping.removeAll()
        saveMapping()
    }

    private func loadMapping() {
        guard let data = UserDefaults.standard.data(forKey: Self.mappingDefaultsKey),
              let decoded = try? JSONDecoder().decode([Int: Int].self, from: data) else { return }
        keyMapping = decoded
    }

    private func saveMapping() {
        guard let data = try? JSONEncoder().encode(keyMapping) else { return }
        UserDefaults.standard.set(data, forKey: Self.mappingDefaultsKey)
    }

    // MARK: 기기 관리

    var connectedDevice: DeviceRecord? {
        guard let connectedDeviceID else { return nil }
        return knownDevices.first { $0.id == connectedDeviceID }
    }

    func rename(_ id: UUID, to name: String) {
        guard let index = knownDevices.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        knownDevices[index].customName = trimmed.isEmpty ? nil : trimmed
        saveDevices()
    }

    func forget(_ id: UUID) {
        guard id != connectedDeviceID else { return }
        knownDevices.removeAll { $0.id == id }
        saveDevices()
    }

    /// 연결을 끊고 자동 재연결도 멈춘다. `reconnect()`로 다시 시작한다.
    func disconnect() {
        manuallyDisconnected = true
        centralManager.stopScan()
        if let peripheral {
            centralManager.cancelPeripheralConnection(peripheral)
        } else {
            connectionState = .disconnected
        }
    }

    func reconnect() {
        manuallyDisconnected = false
        if let peripheral, connectionState == .connected {
            centralManager.cancelPeripheralConnection(peripheral)
        } else {
            centralManager.stopScan()
            ensureConnecting()
        }
    }

    private func loadDevices() {
        guard let data = UserDefaults.standard.data(forKey: Self.devicesDefaultsKey),
              let decoded = try? JSONDecoder().decode([DeviceRecord].self, from: data) else { return }
        knownDevices = decoded
    }

    private func saveDevices() {
        guard let data = try? JSONEncoder().encode(knownDevices) else { return }
        UserDefaults.standard.set(data, forKey: Self.devicesDefaultsKey)
    }

    private func recordConnection(of peripheral: CBPeripheral) {
        let name = peripheral.name ?? Self.deviceName
        if let index = knownDevices.firstIndex(where: { $0.id == peripheral.identifier }) {
            knownDevices[index].originalName = name
            knownDevices[index].lastSeen = Date()
        } else {
            knownDevices.append(
                DeviceRecord(id: peripheral.identifier, originalName: name, customName: nil, lastSeen: Date())
            )
        }
        saveDevices()
    }

    // MARK: 스캔

    private func startScanning() {
        guard centralManager.state == .poweredOn else { return }
        connectionState = .scanning
        centralManager.scanForPeripherals(withServices: [Self.serviceUUID], options: nil)
    }

    /// 끊겨 있으면 다시 연결한다. 이미 알고 있는 기기에는 곧바로 연결을 걸어 두고(기기가 나타나면 자동으로 붙는다),
    /// 스캔도 함께 돌려서 어느 쪽이든 먼저 되는 쪽으로 붙는다.
    private func ensureConnecting() {
        guard autoReconnect, !manuallyDisconnected,
              centralManager.state == .poweredOn,
              connectionState != .connected else { return }

        if let id = knownDevices.last?.id,
           let known = centralManager.retrievePeripherals(withIdentifiers: [id]).first {
            peripheral = known
            if known.state == .disconnected {
                centralManager.connect(known, options: nil)
            }
        }
        if !centralManager.isScanning {
            startScanning()
        }
    }

    private func handleLostConnection() {
        peripheral = nil
        connectedDeviceID = nil
        connectedSince = nil
        rssi = nil
        rssiTimer = nil
        connectionState = .disconnected
        ensureConnecting()
    }

    /// 키 번호별 액션을 이후에 이곳에 추가할 수 있습니다. 지금은 로그만 남깁니다.
    private func handleKey(_ number: Int) {
        print("Key pressed: \(number)")
    }
}

extension BLEManager: CBCentralManagerDelegate {

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            if !manuallyDisconnected { ensureConnecting() }
        default:
            connectionState = .disconnected
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name
        guard name == Self.deviceName || peripheral.name == Self.deviceName else { return }
        guard connectionState != .connected else { return }

        self.peripheral = peripheral
        centralManager.stopScan()
        centralManager.connect(peripheral, options: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connectionState = .connected
        connectedDeviceID = peripheral.identifier
        connectedSince = Date()
        recordConnection(of: peripheral)
        peripheral.delegate = self
        peripheral.discoverServices([Self.serviceUUID])
        peripheral.readRSSI()
        rssiTimer = Timer.publish(every: 3, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.peripheral?.readRSSI() }
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        handleLostConnection()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        let time = Date().formatted(date: .omitted, time: .shortened)
        lastDisconnect = "\(time) · " + (error?.localizedDescription ?? "기기가 연결을 끊었어요")
        handleLostConnection()
    }
}

extension BLEManager: CBPeripheralDelegate {

    func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        guard error == nil else { return }
        rssi = RSSI.intValue
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let services = peripheral.services else { return }
        for service in services where service.uuid == Self.serviceUUID {
            peripheral.discoverCharacteristics([Self.notifyCharacteristicUUID], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard error == nil, let characteristics = service.characteristics else { return }
        for characteristic in characteristics where characteristic.uuid == Self.notifyCharacteristicUUID {
            peripheral.setNotifyValue(true, for: characteristic)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil,
              let data = characteristic.value,
              let text = String(data: data, encoding: .utf8),
              let number = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return }

        totalPresses += 1
        lastKeyEvent = KeyEvent(rawNumber: number)
        handleKey(number)
    }
}

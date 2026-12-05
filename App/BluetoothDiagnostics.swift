import CoreBluetooth
import Combine
import Foundation

struct DiscoveredDevice: Identifiable {
    let id: UUID
    var maskedName: String
    var evidence: IdentityEvidence
    var rssi: Int
    var connectable: Bool
}

struct GATTRecord: Codable, Identifiable {
    var id: String { service + "/" + characteristic }
    let service: String
    let characteristic: String
    let properties: UInt
}

struct VersionReading: Codable, Identifiable {
    var id: String { characteristic }
    let characteristic: String
    let label: String
    let value: String
    let readAt: Date
}

/// All CoreBluetooth callbacks and mutations run on the main queue (Swift 5 mode).
/// Strictly allows three standard Device Information reads. No UART writes/subscriptions.
final class BluetoothDiagnostics: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published private(set) var devices: [DiscoveredDevice] = []
    @Published private(set) var status = "正在检查蓝牙权限"
    @Published private(set) var isScanning = false
    @Published private(set) var isBusy = false
    @Published private(set) var connected = false
    @Published private(set) var poweredOn = false
    @Published private(set) var records: [GATTRecord] = []
    @Published private(set) var versions: [VersionReading] = []
    @Published private(set) var events: [String] = []
    @Published private(set) var selectedEvidence = IdentityEvidence.unknown
    private var central: CBCentralManager!
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var active: CBPeripheral?
    private var scanTimer: Timer?
    private var sessionTimer: Timer?
    private var pendingServices = Set<ObjectIdentifier>()
    private var disconnecting = Set<UUID>()
    private var reads: [CBCharacteristic] = []
    private var pendingRead: CBCharacteristic?
    private var sessionID = UUID()

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func scan() {
        guard poweredOn, !isBusy else { return }
        stopScan()
        devices = []
        peripherals = [:]
        status = "扫描中（15 秒）"
        isScanning = true
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
        scanTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: false) { [weak self] _ in
            self?.stopScan()
        }
    }

    func stopScan() {
        scanTimer?.invalidate()
        scanTimer = nil
        central.stopScan()
        if isScanning { status = "扫描结束，共 \(devices.count) 个设备" }
        isScanning = false
    }

    func connect(_ device: DiscoveredDevice) {
        guard poweredOn, !isBusy, device.connectable, let peripheral = peripherals[device.id] else { return }
        guard !disconnecting.contains(device.id) else { status = "正在结束上次连接，请稍后重试"; return }
        stopScan()
        records = []; versions = []; events = []; reads = []; pendingRead = nil
        pendingServices = []
        selectedEvidence = device.evidence
        sessionID = UUID()
        active = peripheral
        peripheral.delegate = self
        isBusy = true
        status = "正在连接"
        armTimeout(seconds: 12, message: "连接超时")
        central.connect(peripheral, options: nil)
    }

    func disconnect() { finish("已断开；保留的版本为本次历史读取结果") }
    func suspend() {
        stopScan()
        if isBusy { finish("已暂停；回到前台后请重新连接") }
    }

    private func note(_ message: String) {
        events.append(message)
        if events.count > 100 { events.removeFirst(events.count - 100) }
    }

    private func armTimeout(seconds: Double, message: String) {
        sessionTimer?.invalidate()
        let token = sessionID
        sessionTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            guard let self = self, self.sessionID == token else { return }
            self.finish(message)
        }
    }

    private func finish(_ message: String) {
        sessionTimer?.invalidate(); sessionTimer = nil
        let old = active
        active = nil
        sessionID = UUID()
        reads = []; pendingRead = nil; pendingServices = []
        connected = false; isBusy = false
        status = message; note(message)
        if let old = old, old.state != .disconnected {
            disconnecting.insert(old.identifier)
            central.cancelPeripheralConnection(old)
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        poweredOn = central.state == .poweredOn
        switch central.state {
        case .poweredOn: status = "蓝牙可用，等待扫描"
        case .unauthorized: status = "蓝牙权限未授权，请在系统设置中允许"
        case .poweredOff: status = "请开启蓝牙"
        case .unsupported: status = "此设备不支持 BLE"
        case .resetting: status = "蓝牙正在重置"
        default: status = "蓝牙状态未知"
        }
        if !poweredOn {
            let reason = status
            stopScan()
            if isBusy { finish(reason) }
            status = reason
            devices = []; peripherals = [:]
            if central.state == .poweredOff || central.state == .resetting { disconnecting = [] }
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard isScanning else { return }
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name
        let services = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []).map(\.uuidString)
        let item = DiscoveredDevice(id: peripheral.identifier, maskedName: DeviceIdentity.maskedName(name),
            evidence: DeviceIdentity.classify(name: name, services: services), rssi: RSSI.intValue,
            connectable: (advertisementData[CBAdvertisementDataIsConnectable] as? NSNumber)?.boolValue ?? false)
        if let index = devices.firstIndex(where: { $0.id == item.id }) {
            devices[index] = item
        } else if devices.count < 100 {
            devices.append(item)
        } else { return }
        peripherals[item.id] = peripheral
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard active === peripheral else { central.cancelPeripheralConnection(peripheral); return }
        connected = true
        status = "读取服务与标准版本信息"
        armTimeout(seconds: 20, message: "服务或版本读取超时；已结束连接")
        peripheral.discoverServices(nil)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        disconnecting.remove(peripheral.identifier)
        guard active === peripheral else { return }
        finish("连接失败（\((error as NSError?)?.code ?? 0)）")
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        disconnecting.remove(peripheral.identifier)
        guard active === peripheral else { return }
        finish("设备连接已断开；保留历史读取结果")
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard active === peripheral else { return }
        guard error == nil else { finish("服务发现失败"); return }
        let services = peripheral.services ?? []
        guard !services.isEmpty else { finish("设备未公开服务"); return }
        // Read only 180A; inspect UART characteristics without enabling notifications.
        let relevant = services.filter {
            $0.uuid.uuidString == ReadOnlyPolicy.informationService || ReadOnlyPolicy.uartServices.contains($0.uuid.uuidString)
        }
        note("发现 \(services.count) 个服务，检查 \(relevant.count) 个相关服务")
        guard !relevant.isEmpty else { finish("未发现标准版本或参考 UART 服务"); return }
        pendingServices = Set(relevant.map { ObjectIdentifier($0) })
        for service in relevant { peripheral.discoverCharacteristics(nil, for: service) }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard active === peripheral else { return }
        guard error == nil else { finish("特征发现失败"); return }
        for characteristic in service.characteristics ?? [] {
            records.append(GATTRecord(service: service.uuid.uuidString, characteristic: characteristic.uuid.uuidString,
                                      properties: characteristic.properties.rawValue))
            if ReadOnlyPolicy.mayRead(service: service.uuid.uuidString, characteristic: characteristic.uuid.uuidString),
               characteristic.properties.contains(.read) { reads.append(characteristic) }
        }
        pendingServices.remove(ObjectIdentifier(service))
        if pendingServices.isEmpty { readNext(peripheral) }
    }

    private func readNext(_ peripheral: CBPeripheral) {
        guard active === peripheral, pendingRead == nil else { return }
        guard !reads.isEmpty else {
            finish(versions.isEmpty ? "读取结束；未获得标准版本信息，专有仪表版本未验证" : "标准版本读取完成；专有仪表版本仍未验证")
            return
        }
        let characteristic = reads.removeFirst()
        pendingRead = characteristic
        peripheral.readValue(for: characteristic)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard active === peripheral, pendingRead === characteristic else { return }
        pendingRead = nil
        if let error = error {
            note("标准字段 \(characteristic.uuid.uuidString) 读取失败（\((error as NSError).code)）")
        } else if let value = characteristic.value, let text = VersionText.decode(value) {
            let uuid = characteristic.uuid.uuidString
            versions.append(VersionReading(characteristic: uuid, label: ReadOnlyPolicy.fields[uuid] ?? uuid,
                                           value: text, readAt: Date()))
        } else { note("版本字段为空或编码无效") }
        readNext(peripheral)
    }

    func peripheral(_ peripheral: CBPeripheral, didModifyServices invalidatedServices: [CBService]) {
        guard active === peripheral else { return }
        finish("GATT 服务已变化，请重新连接")
    }

    func exportReport(observations: [SpeedObservation]) throws -> URL {
        struct Report: Encodable {
            let schemaVersion: Int
            let generatedAt: Date
            let connectionStatus: String
            let identityEvidence: IdentityEvidence
            let reportedConfiguration: [String: String]
            let liveSpeedStatus: String
            let versions: [VersionReading]
            let gatt: [GATTRecord]
            let events: [String]
            let manualBenchObservations: [SpeedObservation]
            let manualAssessment: String
        }
        let report = Report(schemaVersion: 1, generatedAt: Date(), connectionStatus: status,
            identityEvidence: selectedEvidence,
            reportedConfiguration: ["model": "NZ MIX 2025（用户提供）", "prefix": "0PDBL（用户提供）",
                "dashboard": "1.3.14（用户提供，未由设备验证）", "central": "5.11.1（用户提供，未由设备验证）",
                "controller": "凌博260 MAX（用户提供）"],
            liveSpeedStatus: "未实现：缺少目标车型已验证只读寄存器及认证抓包",
            versions: versions, gatt: records, events: events,
            manualBenchObservations: observations, manualAssessment: SpeedDiagnostic.assess(observations))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("NZMix-diagnostic-report.json")
        try encoder.encode(report).write(to: url, options: .atomic)
        return url
    }
}

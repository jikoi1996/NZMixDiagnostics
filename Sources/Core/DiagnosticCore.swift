import Foundation

public enum ReadOnlyPolicy {
    public static let informationService = "180A"
    public static let fields = ["2A26": "BLE 设备固件版本", "2A27": "BLE 设备硬件版本", "2A28": "BLE 设备软件版本"]
    public static let uartServices = [
        "6E400001-B5A3-F393-E0A9-E50E24DCCA9E",
        "6E400001-0000-0000-006E-696E65626F74"
    ]
    public static func mayRead(service: String, characteristic: String) -> Bool {
        service.uppercased() == informationService && fields[characteristic.uppercased()] != nil
    }
    // No write API, command builder, pairing or firmware loader exists in this release.
}

public enum IdentityEvidence: String, Codable {
    case targetPrefix = "广播名称匹配 0PDBL；车型仍待核实"
    case uartService = "存在参考 UART 服务；不能据此确认车型"
    case unknown = "未识别设备"
}

public enum DeviceIdentity {
    public static func classify(name: String?, services: [String]) -> IdentityEvidence {
        let normalized = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if normalized.hasPrefix("0PDBL"), normalized.utf8.allSatisfy({
            (48...57).contains($0) || (65...90).contains($0)
        }) { return .targetPrefix }
        if services.contains(where: { ReadOnlyPolicy.uartServices.contains($0.uppercased()) }) {
            return .uartService
        }
        return .unknown
    }
    public static func maskedName(_ name: String?) -> String {
        guard let name = name, !name.isEmpty else { return "未广播名称" }
        return String(name.prefix(5)) + "…"
    }
}

public enum VersionText {
    public static func decode(_ data: Data) -> String? {
        guard !data.isEmpty, data.count <= 128,
              let raw = String(data: data, encoding: .utf8) else { return nil }
        let clean = raw.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.controlCharacters))
        guard !clean.isEmpty, !clean.unicodeScalars.contains(where: {
            CharacterSet.controlCharacters.contains($0)
        }) else { return nil }
        return clean
    }
}

/// Manually recorded bench observations, never claimed to be BLE telemetry.
public struct SpeedObservation: Codable, Equatable {
    public let referenceKPH: Double
    public let dashboardKPH: Double
    public init?(referenceKPH: Double, dashboardKPH: Double) {
        guard referenceKPH.isFinite, dashboardKPH.isFinite,
              (0...200).contains(referenceKPH), (0...200).contains(dashboardKPH) else { return nil }
        self.referenceKPH = referenceKPH
        self.dashboardKPH = dashboardKPH
    }
}

public enum SpeedDiagnostic {
    public static func assess(_ samples: [SpeedObservation]) -> String {
        let below = samples.filter { $0.referenceKPH >= 10 && $0.referenceKPH <= 23 }
        let above = samples.filter { $0.referenceKPH >= 28 }
        guard below.count >= 2, above.count >= 3,
              let low = above.map(\.referenceKPH).min(),
              let high = above.map(\.referenceKPH).max(), high - low >= 8 else {
            return "证据不足：至少记录 2 个 10–23 km/h 点及 3 个 ≥28 km/h 点，高速点跨度至少 8 km/h。"
        }
        if below.allSatisfy({ abs($0.referenceKPH - $0.dashboardKPH) <= 2 }),
           above.allSatisfy({ abs($0.dashboardKPH - 25) <= 1 }) {
            return "人工观测符合约 25 km/h 显示平台；无法区分控制器输出封顶、转换链路封顶或仪表封顶。仍需同步验证通信数据。"
        }
        return "人工观测未满足本工具的 25 km/h 平台判据；不能由此判定车辆正常或定位原因。"
    }
}

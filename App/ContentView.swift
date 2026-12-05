import SwiftUI

struct ContentView: View {
    @ObservedObject var bluetooth: BluetoothDiagnostics
    @State private var showAll = false
    @State private var reference = ""
    @State private var dashboard = ""
    @State private var observations: [SpeedObservation] = []
    @State private var reportURL: URL?
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("车辆档案 · 用户提供，尚未验证") {
                    LabeledContent("车型", value: "NZ MIX 2025 · 0PDBL")
                    LabeledContent("仪表 / 中控", value: "1.3.14 / 5.11.1")
                    LabeledContent("控制器", value: "凌博260 MAX")
                    Text("固件兼容性与恢复路径未验证。本版只进行标准版本读取，无刷写或车辆参数修改功能。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("蓝牙") {
                    Text(bluetooth.status).accessibilityIdentifier("connectionStatus")
                    HStack {
                        Button(bluetooth.isScanning ? "停止扫描" : "扫描蓝牙") {
                            reportURL = nil
                            if bluetooth.isScanning { bluetooth.stopScan() } else { bluetooth.scan() }
                        }.disabled(!bluetooth.poweredOn || bluetooth.isBusy)
                        Spacer()
                        if bluetooth.isBusy { Button("断开") { bluetooth.disconnect(); reportURL = nil } }
                    }
                    Toggle("显示所有附近设备", isOn: $showAll)
                    ForEach(bluetooth.devices.filter { showAll || $0.evidence != .unknown }) { device in
                        Button {
                            reportURL = nil
                            bluetooth.connect(device)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(device.maskedName + " · \(device.rssi) dBm")
                                Text(device.evidence.rawValue).font(.caption)
                                Text(device.connectable ? "点击连接并读取标准版本" : "设备未声明可连接").font(.caption)
                            }
                        }.disabled(bluetooth.isBusy || !device.connectable)
                    }
                    if bluetooth.devices.isEmpty {
                        Text("保持手机靠近车辆；若未发现候选设备，可开启显示所有附近设备。")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section("只读版本 · BLE 设备返回") {
                    if bluetooth.versions.isEmpty { Text("尚未读取到标准版本") }
                    ForEach(bluetooth.versions) { version in
                        VStack(alignment: .leading) {
                            LabeledContent(version.label, value: version.value)
                            Text(version.readAt.formatted()).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text("标准 180A 版本不能自动认定为仪表或中控版本。读取结束后会断开连接；这里保留读取时的结果。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Section("速度诊断") {
                    LabeledContent("BLE 实时速度", value: "未验证 · 暂不可读取")
                    Text("以下为人工测试台记录，不是蓝牙实时速度。参考速度需来自独立可信测量。")
                        .font(.footnote).foregroundStyle(.secondary)
                    TextField("参考速度 km/h", text: $reference).keyboardType(.decimalPad)
                    TextField("原车仪表速度 km/h", text: $dashboard).keyboardType(.decimalPad)
                    Button("添加人工观测点") { addObservation() }.disabled(observations.count >= 100)
                    ForEach(Array(observations.enumerated()), id: \.offset) { index, sample in
                        Text("\(index + 1). 参考 \(sample.referenceKPH, specifier: "%.1f") → 仪表 \(sample.dashboardKPH, specifier: "%.1f") km/h")
                    }
                    if !observations.isEmpty {
                        Text(SpeedDiagnostic.assess(observations))
                        Button("清空人工观测点", role: .destructive) { observations = []; reportURL = nil }
                    }
                }
                Section("诊断证据") {
                    Text("发现 \(bluetooth.records.count) 个相关 GATT 特征；不订阅专有通知、不发送认证或寄存器指令。")
                        .font(.footnote)
                    ForEach(Array(bluetooth.events.enumerated()), id: \.offset) { _, event in Text(event).font(.caption) }
                    Button("生成诊断报告") {
                        do { reportURL = try bluetooth.exportReport(observations: observations) }
                        catch { message = "报告保存失败：\(error.localizedDescription)" }
                    }.disabled(bluetooth.isBusy || bluetooth.isScanning)
                    if let reportURL = reportURL { ShareLink("分享报告快照", item: reportURL) }
                }
            }
            .navigationTitle("NZ MIX 只读诊断")
            .alert("提示", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("确定") { message = nil }
            } message: { Text(message ?? "") }
        }
    }

    private func addObservation() {
        let ref = Double(reference.replacingOccurrences(of: ",", with: "."))
        let dash = Double(dashboard.replacingOccurrences(of: ",", with: "."))
        guard let ref = ref, let dash = dash,
              let point = SpeedObservation(referenceKPH: ref, dashboardKPH: dash) else {
            message = "请输入 0–200 范围内的有效速度。"; return
        }
        observations.append(point); reference = ""; dashboard = ""; reportURL = nil
    }
}

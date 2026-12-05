# NZ MIX 2025 iOS 只读诊断 · 0.1.0 开发版

本项目包含 SwiftUI/CoreBluetooth 应用、原生 Xcode 工程、独立 Swift 核心包与 XCTest 单元测试，以及 GitHub 云端构建流程。最低 iOS 16。当前交付是源码，尚未在 Xcode 编译、签名或连接实车验证。

用户提供档案：NZ MIX 2025、设备前缀 0PDBL、仪表 v1.3.14、中控 v5.11.1、凌博260 MAX。这些信息单独标为“用户提供”，不会冒充设备读取结果。

## 已实现与实际边界

| 功能 | 本版实现 | 验证状态 |
|---|---|---|
| BLE 扫描 | 前台扫描 15 秒、RSSI、名称脱敏、最多 100 台设备 | 代码实现，待 iPhone 验证 |
| 候选识别 | 严格匹配五位 0PDBL；参考 UART 服务仅作为弱证据 | 核心测试已编写，未执行 |
| BLE 连接 | 用户选择、12 秒连接超时、20 秒发现/读取超时、后台断开 | 待实机验证 |
| 标准版本读取 | 仅 180A 下可读的 2A26/2A27/2A28 | 设备可能不提供；不能等同仪表或中控版本 |
| 仪表/中控专有版本 | 不发送猜测命令 | 尚未实现，缺少目标协议证据 |
| BLE 实时速度 | 显示“未验证 · 暂不可读取” | 尚未实现，缺少寄存器、单位及认证证据 |
| 速度诊断 | 人工测试台数据录入及 25 km/h 平台判据 | 不等于实时速度读取，不定位故障模块 |
| 导出证据 | 标准版本、特征 UUID/属性、事件、人工观测点 JSON | 本地生成，由用户选择分享 |
| 显示修改、OTA、控制器配置 | 无相关入口或发送代码 | 原厂固件及恢复路径未验证 |

代码中没有 `writeValue`、`setNotifyValue`、配对密钥、固件文件或 IAP 指令。GATT 服务发现不是固件兼容性验证；连上 BLE 也不能证明仪表适配。

## 只有 Windows，没有 Mac、没有付费开发者账号

可采用“GitHub 云端 Mac 编译 → Windows 本地签名安装”。不需要把 Apple ID 交给 GitHub，本项目的云端构建不使用 Apple 凭据。

1. 解压项目，在 GitHub 新建你自己的仓库，把本目录内容放在仓库根目录。注意必须包括 `.github/workflows/ios.yml` 隐藏目录，以及整个 `NZMixDiagnostics.xcodeproj`，不要只上传 Swift 文件。GitHub 网页上传时若漏掉隐藏目录，可手动创建同路径的工作流文件。私有仓库的云端构建可能消耗账户额度。
2. 在仓库 Actions 中打开 **iOS validation**，选 **Run workflow**。首次上传也会自动触发。
3. 流程将先执行 `swift test`，再编译模拟器与真机代码。任何失败都应查看对应日志；不能把本项目附带的工作流视为已经构建成功。
4. 成功后，在该次运行的 Artifacts 下载 `NZMixDiagnostics-unsigned-needs-local-signing`。先解压下载的 ZIP，取出 `NZMixDiagnostics-unsigned.ipa`。这是 arm64 iPhone 应用的未签名包，不能直接点击安装。
5. 从 [Sideloadly 官网](https://sideloadly.io/) 安装 Windows 版，并按其当前说明安装所需 Apple 组件。USB 连接 iPhone，解锁并选择信任电脑。
6. 将 IPA 拖入 Sideloadly，选择自己的 iPhone，使用自己的普通 Apple ID 在本机签名安装。密码和验证码不要发到聊天或放进仓库。此项目无需注入插件或开启额外修改选项。
7. 按 iOS 提示信任开发者；若提示开发者模式，进入“设置 → 隐私与安全性 → 开发者模式”，开启并重启。实际安装是否通过取决于 Apple 账户、设备系统及 Sideloadly 当前支持情况，尚未验证。
8. Sideloadly 官方说明免费账号签名通常 7 天有效，到期需要续签，可按其说明设置自动续签。首次启动允许蓝牙权限。

参考：[GitHub 云端 macOS 运行器](https://docs.github.com/en/actions/reference/runners/github-hosted-runners)、[Sideloadly 免费账号及 Windows 安装说明](https://sideloadly.io/)、[Apple 开发者模式](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)。不需要为了先验证源码和 BLE 扫描而购买 Mac。当前没有代你创建仓库或执行云端构建。

## 若以后有 Mac

使用 Xcode 15 或更新版本打开 `NZMixDiagnostics.xcodeproj`。选择 NZMixDiagnostics scheme。真机运行需在 Signing & Capabilities 选择自己的 Team，必要时改成唯一 Bundle Identifier，再选择 iPhone 并运行。最低 iOS 16；模拟器可检查界面，不能替代对真实车辆的 BLE 验证。

在项目根目录运行：

```sh
swift test
xcodebuild -project NZMixDiagnostics.xcodeproj -scheme NZMixDiagnostics -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

若使用付费开发者账号做云端签名，应另行设置自己的签名证书与描述文件；[GitHub 官方签名文档](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications)说明了 Secrets 配置。本版不包含带凭据的签名流程。

## 首次实车验证

先在车辆静止时做扫描与版本读取，结束后导出报告。扫描可能只显示完整名称的前五位，防止误公开完整 SN；选择候选设备前请确认在自己车辆附近。名称匹配不具有认证作用。

设备不广播服务 UUID 时仍可通过无服务过滤扫描被发现；若设备不广播 0PDBL 名称，打开“显示所有附近设备”。每次连接清空旧版本与发现结果；一次读取结束后自动断开。屏幕保留带读取时间的历史版本。

报告只包含相关服务的特征清单，不含完整 SN、BLE 标识符、认证密钥或原始密文。版本字符串来自设备，分享前仍建议检查内容。扫描数据仅保存在内存。人工观测也仅保存在内存，应用退出后可能丢失；需要保存时导出报告。

速度观测应由维修人员在测试台进行，参考速度应来自独立可信测量。至少 2 个 10–23 km/h 点与 3 个 ≥28 km/h 点，高速点跨度至少 8 km/h。判据只用于描述平台现象，不能判定是控制器、转换链路还是仪表封顶，更不能由它批准刷写。

## 目录与测试

- `App/`：SwiftUI 页面、蓝牙生命周期和 JSON 报告。
- `Sources/Core/`：候选识别、读取白名单、版本字符串解析、人工速度判据。
- `Tests/`：XCTest，覆盖错误设备识别、非法版本数据、读取白名单、速度判据证据不足。
- `scripts/verify_project.py`：Windows 可运行的结构检查，不替代 Swift 编译或单元测试。
- `PROTOCOL_REVIEW.md`：固定提交的源码依据与兼容性缺口。
- `TEST_STATUS.md`：本次实际检查和待做检查。

本项目采用 MIT 许可。参考仓库许可证完整保留于 `THIRD_PARTY_LICENSE_NinebotDebug.txt`。没有重新分发其固件或 Android 依赖。Ninebot 等名称属于相应权利人，本项目为非官方诊断研究工具。

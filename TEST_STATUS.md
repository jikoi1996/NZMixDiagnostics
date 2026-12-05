# 检查状态 · 2026-12-05

## 已执行：源码与项目结构检查

环境为 Windows PowerShell + Python。`swift` 与 `xcodebuild` 不可用。

运行 `python scripts/verify_project.py`，退出码 0：

```text
PASS: Info.plist, scheme XML, 4 source references, PBX IDs, read-only API boundary, test/license presence
NOT RUN: Swift compiler, XCTest, Xcode build, signing, iPhone/BLE hardware
```

检查了蓝牙权限字段、共享 scheme XML、四个应用源文件引用、PBX 标识符无悬空引用、无 GATT 写入/订阅调用、读取白名单入口、许可证及测试文件存在。这是静态结构检查，不能证明 Swift 编译成功或设备通信正常。

## 已编写但未执行：Swift 单元测试

`Tests/DiagnosticCoreTests.swift` 中 5 个 XCTest 方法覆盖：目标前缀与 MZ/NZ 区分、UART 弱证据、读取白名单、无效/超长版本数据、人工速度证据数量/跨度、非数值输入、正常速度及比例偏差不误判为平台。

没有声称这些测试已经通过。GitHub 工作流将在 macOS 上先运行它们，失败时停止后续打包。

## 未执行：iOS 编译与签名

已提供 `NZMixDiagnostics.xcodeproj` 和 `.github/workflows/ios.yml`，工作流计划执行核心测试、模拟器编译、arm64 iPhone 编译及未签名 IPA 打包。没有创建 GitHub 仓库、提交代码或触发远程构建，也没有产生可安装 IPA。

Windows 免费 Apple ID 安装步骤已写入 README；Sideloadly 安装、签名与续签未在本次执行。

## 未执行：iPhone / BLE 验收

待验证矩阵：

| 场景 | 预期 |
|---|---|
| 首次允许/拒绝蓝牙权限，系统关闭蓝牙 | 状态明确；拒绝时不扫描、不崩溃 |
| 目标广播名称、无名称、0PDBX、2PDE | 仅 0PDBL 为目标前缀候选；UART 不认定车型 |
| 扫描 15 秒、再次扫描、大量广播 | 自动停止，去重，最多 100 台 |
| 连接超时、手动取消、远端断连、立即重连 | 状态收敛；等待旧连接结束；不采纳旧回调 |
| 不存在 180A、存在但拒读、字段不可读 | 记录未提供/失败；不尝试专有命令 |
| 180A 有合法版本字段 | 显示 BLE 版本与读取时间，不标为目标仪表版本 |
| 发现/读取超过 20 秒、GATT 服务变化 | 结束连接，提示重试 |
| 切后台或锁屏 | 停止扫描并结束会话；回到前台手动重连 |
| 再连接其他设备 | 清空旧版本、事件和 GATT 结果 |
| 人工速度输入空值、负数、非数字或越界 | 拒绝并提示；不生成假速度 |
| 导出报告 | JSON 可解析；用户档案与设备读取分开；不含完整 SN 或密钥 |

## 未验证：固件兼容性与显示适配

没有目标硬件、原厂镜像、恢复测试或安全功能验证。没有实施固件写入、显示修改或动力参数更改。详细缺口见 `PROTOCOL_REVIEW.md`。

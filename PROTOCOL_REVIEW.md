# 协议与兼容性核对

核对日期：2026-12-05（Asia/Singapore）。检出的 NinebotDebug `main` 提交：`8328448d9f5b770f7715895922f50c01a86a23ed`。以该提交源码为准，不把 Releases 的标签与当前 main 混为同一版本。

## 发现

| 源码依据 | 可确认的内容 | 不能据此确认的内容 |
|---|---|---|
| `VehicleBleClient.java:76–96` | Nordic 与 Ninebot 两套服务/TX/RX UUID | 目标车辆是否提供它们、是否支持相同应用层协议 |
| `VehicleBleClient.java:675` 起 `precomm` | 初始请求明文 `5AA5003E045B00`，返回认证参数与 SN | NZ MIX v1.3.14 是否支持，不代表版本查询 |
| `NinebotEncryption2.java` | 按蓝牙名称派生初始掩码；会话计数器、MAC 与 AES 实现 | 没有目标设备测试向量，不能宣称 Swift 认证移植可用 |
| `VehicleBleClient.java` 的 pair/login/authenticate | 临时配对、认证会建立会话，配对涉及状态变化 | 不能当作纯粹无副作用的 GATT 读取直接照搬 |
| `VehicleModelCatalog.java:20–45` | MzMIX 2025 对应 2PDE，车型表按四位匹配 | 表中无 0PDB、0PDBL 或 NZ MIX 映射；不能套用 MZ 固件 |
| 客户端及 Encryption2 全文检索与阅读 | 主要是认证、灯光和 DIS/TFT IAP；未找到本目标的速度、仪表/中控版本寄存器定义 | `.bin` 名含 speed 不能证明其为速度遥测协议 |
| [v2.6.8 发布说明](https://github.com/EVWD1337/NinebotDebug/releases/tag/v2.6.8) | MZ MIX 25 为 v3.1.5；发布说明提及新固件尚未实车刷写验证 | 无 NZ MIX v1.3.14 兼容或恢复证明 |

固定源码链接：

- [VehicleBleClient](https://github.com/EVWD1337/NinebotDebug/blob/8328448d9f5b770f7715895922f50c01a86a23ed/app/src/main/java/com/reawork/tftpatcher/VehicleBleClient.java)
- [NinebotEncryption2](https://github.com/EVWD1337/NinebotDebug/blob/8328448d9f5b770f7715895922f50c01a86a23ed/app/src/main/java/com/reawork/tftpatcher/NinebotEncryption2.java)
- [VehicleModelCatalog](https://github.com/EVWD1337/NinebotDebug/blob/8328448d9f5b770f7715895922f50c01a86a23ed/app/src/main/java/com/reawork/tftpatcher/VehicleModelCatalog.java)
- [MIT 许可证](https://github.com/EVWD1337/NinebotDebug/blob/8328448d9f5b770f7715895922f50c01a86a23ed/LICENSE)

## 本版协议选择

仅读取标准 Device Information Service `180A` 中具有 `.read` 属性的 `2A26`（Firmware Revision）、`2A27`（Hardware Revision）、`2A28`（Software Revision）。标准依据为 [Bluetooth SIG Device Information Service](https://www.bluetooth.com/wp-content/uploads/Files/Specification/HTML/DIS_v1.2/out/en/index-en.html)。设备没有公开这些字段、字段需要加密或拒绝读取时，记录失败或未提供，不切换到猜测的专有命令。

这些标准字段可能属于 BLE 模块或设备总体；没有证据把它们自动映射为仪表 v1.3.14、中控 v5.11.1。原始读取值与用户提供版本分区显示。

目前没有移植 Encryption2；没有激活通知或读取专有特征值；UART UUID 仅用于发现相关特征的结构。这样可避免在目标协议尚未验证时尝试配对、认证或 IAP。iOS API 使用以 [Apple CoreBluetooth 文档](https://developer.apple.com/documentation/corebluetooth)为准。

## 后续落实真实速度及专有版本读取所需证据

1. 在自有目标车辆取得 GATT 清单、可脱敏的广播结构、明确的仪表硬件标识；确认 0PDBL 实际对应的模块与车型。
2. 在授权读取会话中取得目标版本的请求/响应测试向量，确认 Encryption2 初始帧、MAC、计数器和分片；如确需配对，应先说明其状态变化与恢复办法，再另行实现。
3. 查明只读速度及各模块版本命令的板号、命令号、索引、长度、字节序、量纲、更新周期、响应关联方式、校验方式和允许速率；没有这些信息不建立可发送的寄存器配置。
4. 测试台同步比对控制器原始速度、九号链路速度、独立参考与仪表显示，验证低速/高速、零速、断连、超时与数据过期。蓝牙速度也可能在上游封顶，不能预设为真实速度。

## 显示修改前的硬性缺口

目标仪表原厂 v1.3.14 镜像、硬件匹配关系、镜像来源/授权/哈希均未确认；没有目标设备的恢复机制或断电恢复测试。也没有固件差异分析与台架测试证明修改只影响显示、不会影响控制器输出、制动、保护或其他安全功能。

这些条件未满足，不加入显示修改、OTA 或“恢复原厂”按钮。其他车型的 stock/rescue 文件不能作为本车恢复路径。整个固件兼容性结论为“未验证”。

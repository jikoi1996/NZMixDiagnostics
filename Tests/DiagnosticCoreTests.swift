import XCTest
@testable import NZDiagnosticCore

final class DiagnosticCoreTests: XCTestCase {
    func testIdentityDoesNotConfuseMZWithNZ() {
        XCTAssertEqual(DeviceIdentity.classify(name: "0PDBL123456789", services: []), .targetPrefix)
        XCTAssertEqual(DeviceIdentity.classify(name: " 0pdbl123 ", services: []), .targetPrefix)
        XCTAssertEqual(DeviceIdentity.classify(name: "0PDBX123456789", services: []), .unknown)
        XCTAssertEqual(DeviceIdentity.classify(name: "2PDE123456789", services: []), .unknown)
        XCTAssertEqual(DeviceIdentity.classify(name: "0PDBL<script>", services: []), .unknown)
        XCTAssertEqual(DeviceIdentity.classify(name: nil, services: ReadOnlyPolicy.uartServices), .uartService)
        XCTAssertEqual(DeviceIdentity.maskedName("0PDBL123456789"), "0PDBL…")
    }
    func testReadPolicyRejectsUARTAndUnknownRegisters() {
        XCTAssertTrue(ReadOnlyPolicy.mayRead(service: "180a", characteristic: "2a26"))
        XCTAssertFalse(ReadOnlyPolicy.mayRead(service: "180A", characteristic: "2A25"))
        XCTAssertFalse(ReadOnlyPolicy.mayRead(service: ReadOnlyPolicy.uartServices[0], characteristic: "2A26"))
    }
    func testVersionParsingRejectsMalformedValues() {
        XCTAssertEqual(VersionText.decode(Data("v1.3.14\0".utf8)), "v1.3.14")
        XCTAssertNil(VersionText.decode(Data()))
        XCTAssertNil(VersionText.decode(Data([0xFF])))
        XCTAssertNil(VersionText.decode(Data("a\0b".utf8)))
        XCTAssertNil(VersionText.decode(Data(repeating: 65, count: 129)))
    }
    func testDiagnosticRequiresMultipleDistinctBenchSpeeds() {
        let samples = [(15.0, 15.0), (20, 20), (30, 25), (35, 25), (40, 25)]
            .compactMap { SpeedObservation(referenceKPH: $0.0, dashboardKPH: $0.1) }
        XCTAssertTrue(SpeedDiagnostic.assess(samples).contains("无法区分"))
        XCTAssertTrue(SpeedDiagnostic.assess(Array(samples.prefix(2))).contains("证据不足"))
        let repeated = Array(repeating: samples[2], count: 3)
        XCTAssertTrue(SpeedDiagnostic.assess(Array(samples.prefix(2)) + repeated).contains("证据不足"))
        XCTAssertNil(SpeedObservation(referenceKPH: .nan, dashboardKPH: 25))
        XCTAssertNil(SpeedObservation(referenceKPH: 30, dashboardKPH: -1))
    }
    func testDiagnosticDoesNotMistakeScalingOrNormalDisplayForPlateau() {
        let normal = [(15.0, 15.0), (20, 20), (30, 30), (35, 35), (40, 40)]
            .compactMap { SpeedObservation(referenceKPH: $0.0, dashboardKPH: $0.1) }
        XCTAssertTrue(SpeedDiagnostic.assess(normal).contains("未满足"))
        let scaled = [(15.0, 10.0), (20, 15), (30, 25), (35, 25), (40, 25)]
            .compactMap { SpeedObservation(referenceKPH: $0.0, dashboardKPH: $0.1) }
        XCTAssertTrue(SpeedDiagnostic.assess(scaled).contains("未满足"))
    }
}

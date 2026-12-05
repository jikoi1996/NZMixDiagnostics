// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NZDiagnosticCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "NZDiagnosticCore", targets: ["NZDiagnosticCore"])],
    targets: [
        .target(name: "NZDiagnosticCore", path: "Sources/Core"),
        .testTarget(name: "NZDiagnosticCoreTests", dependencies: ["NZDiagnosticCore"], path: "Tests")
    ]
)

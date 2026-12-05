import SwiftUI

@main
struct NZMixDiagnosticsApp: App {
    @StateObject private var bluetooth = BluetoothDiagnostics()
    @Environment(\.scenePhase) private var scenePhase
    var body: some Scene {
        WindowGroup {
            ContentView(bluetooth: bluetooth)
                .onChange(of: scenePhase) { phase in
                    if phase != .active { bluetooth.suspend() }
                }
        }
    }
}

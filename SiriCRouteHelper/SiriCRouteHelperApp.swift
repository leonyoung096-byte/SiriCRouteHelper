import SwiftUI

/// C-route experiment assistant.
///
/// First version is read-only diagnostics: device info, MobileGestalt
/// plist viewing (imported file), experiment wizard, PacketTunnel log
/// analysis and Markdown report export. It does not write MobileGestalt
/// and does not claim to bypass any server-side eligibility check.
@main
struct SiriCRouteHelperApp: App {
    @StateObject private var store = ExperimentStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
    }
}

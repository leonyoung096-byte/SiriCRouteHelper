import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            DeviceView()
                .tabItem { Label("设备", systemImage: "iphone") }
            GestaltView()
                .tabItem { Label("Gestalt", systemImage: "doc.text.magnifyingglass") }
            WizardView()
                .tabItem { Label("向导", systemImage: "list.bullet.clipboard") }
            LogAnalyzerView()
                .tabItem { Label("日志", systemImage: "waveform.path.ecg") }
            SafetyView()
                .tabItem { Label("安全", systemImage: "shield") }
        }
    }
}

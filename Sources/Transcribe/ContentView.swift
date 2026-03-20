import SwiftUI

enum AppTab: String, CaseIterable {
    case transcribe = "Transcribe"
    case diagram = "Diagram"
}

struct ContentView: View {
    @StateObject private var oauthManager = ClaudeOAuthManager()
    @State private var selectedTab: AppTab = .transcribe

    var body: some View {
        TabView(selection: $selectedTab) {
            TranscribeTabView()
                .tabItem { Label("Transcribe", systemImage: "waveform") }
                .tag(AppTab.transcribe)

            DiagramTabView(oauthManager: oauthManager)
                .tabItem { Label("Diagram", systemImage: "point.3.connected.trianglepath.dotted") }
                .tag(AppTab.diagram)
        }
        .frame(minWidth: 600, minHeight: 500)
    }
}

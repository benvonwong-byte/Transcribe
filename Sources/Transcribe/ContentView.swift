import SwiftUI

enum AppTab: String, CaseIterable {
    case transcribe = "Transcribe"
    case diagram = "Diagram"
}

struct ContentView: View {
    @StateObject private var oauthManager = ClaudeOAuthManager()
    @State private var selectedTab: AppTab = .transcribe
    @State private var diagramTranscript: String = ""

    var body: some View {
        TabView(selection: $selectedTab) {
            TranscribeTabView { transcript in
                diagramTranscript = transcript
                selectedTab = .diagram
            }
            .tabItem { Label("Transcribe", systemImage: "waveform") }
            .tag(AppTab.transcribe)

            DiagramTabView(oauthManager: oauthManager, transcriptText: $diagramTranscript)
                .tabItem { Label("Diagram", systemImage: "point.3.connected.trianglepath.dotted") }
                .tag(AppTab.diagram)
        }
        .frame(minWidth: 600, minHeight: 500)
    }
}

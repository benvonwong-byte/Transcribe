import SwiftUI

enum AppTab: String, CaseIterable {
    case transcribe = "Transcribe"
    case diagram = "Diagram"
}

struct ContentView: View {
    @State private var selectedTab: AppTab = .transcribe

    var body: some View {
        TabView(selection: $selectedTab) {
            Text("Transcribe tab placeholder")
                .tabItem { Label("Transcribe", systemImage: "waveform") }
                .tag(AppTab.transcribe)

            Text("Diagram tab placeholder")
                .tabItem { Label("Diagram", systemImage: "point.3.connected.trianglepath.dotted") }
                .tag(AppTab.diagram)
        }
        .frame(minWidth: 600, minHeight: 500)
    }
}

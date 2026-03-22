import SwiftUI

@main
struct TranscribeApp: App {
    init() {
        debugLog("[APP] TranscribeApp launched")
    }
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowResizability(.contentSize)
    }
}

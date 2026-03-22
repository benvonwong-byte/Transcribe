import SwiftUI

struct DiagramTabView: View {
    @ObservedObject var oauthManager: ClaudeOAuthManager
    @Binding var transcriptText: String
    @State private var diagramData: DiagramData?
    @State private var isAnalyzing = false
    @State private var errorMessage: String?
    @State private var selectedNodeInfo: (label: String, summary: String)?
    @State private var authCode: String = ""

    var body: some View {
        HSplitView {
            VStack(spacing: 12) {
                Text("Paste conversation transcript")
                    .font(.headline)
                TextEditor(text: $transcriptText)
                    .font(.body)
                    .border(Color.secondary.opacity(0.3))

                Button(isAnalyzing ? "Analyzing..." : "Generate Diagram") {
                    debugLog("[DIAGRAM] Generate clicked, text length: \(transcriptText.count)")
                    Task { await analyze() }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isAnalyzing)

                if let error = errorMessage {
                    Text(error).foregroundColor(.red).font(.caption)
                }
            }
            .frame(minWidth: 200, idealWidth: 250)
            .padding()

            ZStack {
                DiagramWebView(diagramData: diagramData) { label, summary in
                    selectedNodeInfo = (label, summary)
                }

                if let info = selectedNodeInfo {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(info.label).font(.headline)
                        Text(info.summary).font(.body)
                    }
                    .padding()
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding()
                    .onTapGesture { selectedNodeInfo = nil }
                }
            }
        }
    }

    private func analyze() async {
        isAnalyzing = true
        errorMessage = nil

        // Hardcoded test data to verify WebView rendering
        let testJSON = """
        {"nodes":[{"id":"1","label":"Loved Living Together","summary":"Valued cohabitation despite tensions"},{"id":"2","label":"Illusion of Home","summary":"Got comfortable, felt safe, but it was never truly home"},{"id":"3","label":"Partner Felt Trapped","summary":"Small bids for time felt like encroachment"},{"id":"4","label":"Different Views on Home","summary":"Speaker: open invitation. Partner: case-by-case"},{"id":"5","label":"Ironic Distance","summary":"Creating space now produces what partner wanted — too late"},{"id":"6","label":"Lesson Learned","summary":"Should have built own life and space alongside relationship"}],"edges":[{"source":"1","target":"2","relationship":"led to"},{"source":"2","target":"3","relationship":"caused"},{"source":"3","target":"4","relationship":"reveals"},{"source":"4","target":"5","relationship":"explains"},{"source":"5","target":"6","relationship":"concludes with"}]}
        """

        do {
            let data = testJSON.data(using: .utf8)!
            diagramData = try JSONDecoder().decode(DiagramData.self, from: data)
            debugLog("[DIAGRAM] diagramData set with \(diagramData!.nodes.count) nodes")
        } catch {
            errorMessage = error.localizedDescription
            debugLog("[DIAGRAM] error: \(error)")
        }
        isAnalyzing = false
    }

    private func runClaude(prompt: String) async throws -> String {
        try await TranscriptionManager.runClaude(prompt: prompt)
    }
}

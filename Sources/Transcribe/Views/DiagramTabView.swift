import SwiftUI

struct DiagramTabView: View {
    @ObservedObject var oauthManager: ClaudeOAuthManager
    @State private var transcriptText: String = ""
    @State private var diagramData: DiagramData?
    @State private var isAnalyzing = false
    @State private var errorMessage: String?
    @State private var selectedNodeInfo: (label: String, summary: String)?
    @State private var authCode: String = ""

    var body: some View {
        if !oauthManager.isAuthenticated {
            VStack(spacing: 16) {
                Text("Sign in to Claude to use Diagram")
                    .font(.title2)

                if oauthManager.isAuthenticating {
                    VStack(spacing: 12) {
                        Text("Paste the authorization code from your browser:")
                            .font(.body)
                        HStack {
                            TextField("Authorization code", text: $authCode)
                                .textFieldStyle(.roundedBorder)
                            Button("Submit") {
                                Task { await oauthManager.handleCallback(code: authCode) }
                            }
                            .disabled(authCode.isEmpty)
                        }
                        .frame(maxWidth: 400)
                    }
                } else {
                    Button("Sign in with Claude") {
                        oauthManager.startAuth()
                    }
                    .buttonStyle(.borderedProminent)
                }

                if let error = oauthManager.errorMessage {
                    Text(error).foregroundColor(.red).font(.caption)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HSplitView {
                VStack(spacing: 12) {
                    Text("Paste conversation transcript")
                        .font(.headline)
                    TextEditor(text: $transcriptText)
                        .font(.body)
                        .border(Color.secondary.opacity(0.3))

                    Button(isAnalyzing ? "Analyzing..." : "Generate Diagram") {
                        Task { await analyze() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(transcriptText.isEmpty || isAnalyzing)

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
    }

    private func analyze() async {
        isAnalyzing = true
        errorMessage = nil

        let analyzer = ConversationAnalyzer(oauthManager: oauthManager)
        do {
            diagramData = try await analyzer.analyze(transcript: transcriptText)
        } catch {
            errorMessage = error.localizedDescription
        }
        isAnalyzing = false
    }
}

# WhatsApp Voice Transcriber & Conversation Mapper — Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a native macOS SwiftUI app that transcribes WhatsApp voice messages via WhisperKit and diagrams conversation ideas via Claude OAuth + Cytoscape.js.

**Architecture:** Single-window SwiftUI app with two tabs. Tab 1 uses WhisperKit (pointed at existing local CoreML models) for drag-and-drop audio transcription. Tab 2 uses Claude (authenticated via OAuth PKCE) to extract ideas from transcripts, rendered as an interactive Cytoscape.js flowchart in a WKWebView.

**Tech Stack:** Swift/SwiftUI, WhisperKit SPM, WebKit (WKWebView), Cytoscape.js, Claude API with OAuth 2.0 PKCE, CryptoKit

---

## Task 1: Create Xcode Project and Package Dependencies

**Files:**
- Create: `Transcribe/` Xcode project (SwiftUI App, macOS 14+)
- Create: `Transcribe/Package.swift` or use Xcode SPM integration

**Step 1: Create the Xcode project**

```bash
cd /Users/vonwong/Dropbox/ClaudeCode/Transcribe
mkdir -p Transcribe.xcodeproj
```

Use `swift package init --type executable --name Transcribe` OR create via Xcode. The project should be a macOS App with SwiftUI lifecycle, deployment target macOS 14.0, bundle ID `com.vonwong.Transcribe`.

**Step 2: Add WhisperKit as a Swift Package dependency**

In `Package.swift` or via Xcode SPM:
```swift
dependencies: [
    .package(url: "https://github.com/argmaxinc/WhisperKit.git", from: "0.12.0")
]
```

**Step 3: Verify it builds**

Run: `xcodebuild -scheme Transcribe -destination 'platform=macOS' build`
Expected: BUILD SUCCEEDED

**Step 4: Commit**

```bash
git init
git add -A
git commit -m "chore: initialize Xcode project with WhisperKit dependency"
```

---

## Task 2: App Shell with Tab Navigation

**Files:**
- Create: `Transcribe/TranscribeApp.swift`
- Create: `Transcribe/ContentView.swift`

**Step 1: Create the app entry point with two tabs**

`TranscribeApp.swift`:
```swift
import SwiftUI

@main
struct TranscribeApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .windowResizability(.contentSize)
    }
}
```

`ContentView.swift`:
```swift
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
```

**Step 2: Build and run to verify tabs appear**

Run: `xcodebuild -scheme Transcribe -destination 'platform=macOS' build`
Expected: BUILD SUCCEEDED, app shows two tabs

**Step 3: Commit**

```bash
git add Transcribe/TranscribeApp.swift Transcribe/ContentView.swift
git commit -m "feat: add app shell with Transcribe and Diagram tabs"
```

---

## Task 3: Drag & Drop Zone View

**Files:**
- Create: `Transcribe/Views/DropZoneView.swift`

**Step 1: Build the drop zone UI**

```swift
import SwiftUI
import UniformTypeIdentifiers

struct DropZoneView: View {
    let onFileDrop: (URL) -> Void
    @State private var isTargeted = false

    private let supportedTypes: [UTType] = [
        .audio, .mpeg4Audio, .mp3, .wav, .aiff
    ]

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "waveform.badge.plus")
                .font(.system(size: 48))
                .foregroundColor(isTargeted ? .accentColor : .secondary)
            Text("Drop voice message here")
                .font(.title2)
                .foregroundColor(.secondary)
            Text("Supports .opus, .ogg, .m4a, .mp3, .wav")
                .font(.caption)
                .foregroundColor(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(
                    isTargeted ? Color.accentColor : Color.secondary.opacity(0.3),
                    style: StrokeStyle(lineWidth: 2, dash: [8])
                )
        )
        .padding(24)
        .onDrop(of: supportedTypes, isTargeted: $isTargeted) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url = url {
                    DispatchQueue.main.async { onFileDrop(url) }
                }
            }
            return true
        }
    }
}
```

**Step 2: Wire into ContentView placeholder**

Replace the transcribe tab placeholder:
```swift
DropZoneView { url in
    print("Dropped: \(url)")
}
```

**Step 3: Build and verify**

Run: `xcodebuild -scheme Transcribe build`
Expected: BUILD SUCCEEDED

**Step 4: Commit**

```bash
git add Transcribe/Views/DropZoneView.swift Transcribe/ContentView.swift
git commit -m "feat: add drag-and-drop zone for audio files"
```

---

## Task 4: TranscriptionManager (WhisperKit Integration)

**Files:**
- Create: `Transcribe/Services/TranscriptionManager.swift`

**Step 1: Create the transcription manager**

```swift
import Foundation
import WhisperKit

@MainActor
class TranscriptionManager: ObservableObject {
    @Published var isLoading = true
    @Published var isTranscribing = false
    @Published var transcriptionText: String = ""
    @Published var errorMessage: String?

    private var whisperKit: WhisperKit?

    private let modelPath: String = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return "\(home)/Library/Application Support/Lagos/models/models/argmaxinc/whisperkit-coreml/openai_whisper-base"
    }()

    func loadModel() async {
        do {
            whisperKit = try await WhisperKit(
                WhisperKitConfig(
                    modelFolder: modelPath,
                    verbose: false,
                    download: false
                )
            )
            isLoading = false
        } catch {
            errorMessage = "Failed to load WhisperKit model: \(error.localizedDescription)"
            isLoading = false
        }
    }

    func transcribe(fileURL: URL) async {
        guard let whisperKit = whisperKit else {
            errorMessage = "Model not loaded"
            return
        }

        isTranscribing = true
        transcriptionText = ""
        errorMessage = nil

        do {
            let results = try await whisperKit.transcribe(audioPath: fileURL.path)
            transcriptionText = results.map { $0.text }.joined(separator: " ").trimmingCharacters(in: .whitespaces)
        } catch {
            errorMessage = "Transcription failed: \(error.localizedDescription)"
        }

        isTranscribing = false
    }
}
```

**Step 2: Build and verify**

Run: `xcodebuild -scheme Transcribe build`
Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add Transcribe/Services/TranscriptionManager.swift
git commit -m "feat: add TranscriptionManager with WhisperKit integration"
```

---

## Task 5: Transcription Tab (Full UI)

**Files:**
- Modify: `Transcribe/ContentView.swift`
- Create: `Transcribe/Views/TranscribeTabView.swift`

**Step 1: Create the full transcription tab view**

```swift
import SwiftUI

struct TranscribeTabView: View {
    @StateObject private var manager = TranscriptionManager()

    var body: some View {
        VStack(spacing: 0) {
            if manager.isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Loading WhisperKit model...")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if manager.isTranscribing {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Transcribing...")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !manager.transcriptionText.isEmpty {
                VStack(spacing: 16) {
                    ScrollView {
                        Text(manager.transcriptionText)
                            .textSelection(.enabled)
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    DropZoneView { url in
                        Task { await manager.transcribe(fileURL: url) }
                    }
                    .frame(height: 120)
                }
                .padding()
            } else {
                DropZoneView { url in
                    Task { await manager.transcribe(fileURL: url) }
                }
            }

            if let error = manager.errorMessage {
                Text(error)
                    .foregroundColor(.red)
                    .font(.caption)
                    .padding()
            }
        }
        .task {
            await manager.loadModel()
        }
    }
}
```

**Step 2: Update ContentView to use TranscribeTabView**

Replace the transcribe tab content with `TranscribeTabView()`.

**Step 3: Build and verify**

Run: `xcodebuild -scheme Transcribe build`
Expected: BUILD SUCCEEDED

**Step 4: Commit**

```bash
git add Transcribe/Views/TranscribeTabView.swift Transcribe/ContentView.swift
git commit -m "feat: complete transcription tab UI with loading/transcribing/result states"
```

---

## Task 6: Claude OAuth Manager

**Files:**
- Create: `Transcribe/Services/ClaudeOAuthManager.swift`

**Step 1: Implement OAuth 2.0 PKCE flow**

```swift
import Foundation
import CryptoKit
import AppKit

@MainActor
class ClaudeOAuthManager: ObservableObject {
    @Published var isAuthenticated = false
    @Published var isAuthenticating = false
    @Published var errorMessage: String?

    private var accessToken: String?
    private var codeVerifier: String = ""
    private var state: String = ""

    private let clientId = "9d1c250a-e61b-44d9-88ed-5944d1962f5e"
    private let redirectURI = "https://console.anthropic.com/oauth/code/callback"
    private let authorizeURL = "https://claude.ai/oauth/authorize"
    private let tokenURL = "https://console.anthropic.com/v1/oauth/token"

    func startAuth() {
        isAuthenticating = true
        errorMessage = nil

        // Generate PKCE
        let verifierData = Data((0..<32).map { _ in UInt8.random(in: 0...255) })
        codeVerifier = verifierData.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        let challengeData = Data(SHA256.hash(data: Data(codeVerifier.utf8)))
        let codeChallenge = challengeData.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        state = codeVerifier // Claude Code stores verifier in state

        var components = URLComponents(string: authorizeURL)!
        components.queryItems = [
            URLQueryItem(name: "code", value: "true"),
            URLQueryItem(name: "client_id", value: clientId),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "scope", value: "org:create_api_key user:profile user:inference"),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
        ]

        if let url = components.url {
            NSWorkspace.shared.open(url)
        }
    }

    func handleCallback(code: String) async {
        do {
            var request = URLRequest(url: URL(string: tokenURL)!)
            request.httpMethod = "POST"
            request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

            let body = [
                "grant_type=authorization_code",
                "code=\(code)",
                "redirect_uri=\(redirectURI)",
                "client_id=\(clientId)",
                "code_verifier=\(codeVerifier)"
            ].joined(separator: "&")
            request.httpBody = body.data(using: .utf8)

            let (data, _) = try await URLSession.shared.data(for: request)
            let tokenResponse = try JSONDecoder().decode(OAuthTokenResponse.self, from: data)
            accessToken = tokenResponse.accessToken
            isAuthenticated = true
            isAuthenticating = false
        } catch {
            errorMessage = "OAuth failed: \(error.localizedDescription)"
            isAuthenticating = false
        }
    }

    func getAccessToken() -> String? {
        return accessToken
    }
}

struct OAuthTokenResponse: Codable {
    let accessToken: String
    let tokenType: String
    let expiresIn: Int?
    let refreshToken: String?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
    }
}
```

> **Note:** The OAuth callback uses a redirect to `console.anthropic.com`. The user will see an authorization code displayed in the browser which they copy-paste back into the app. Alternatively, we can implement a local HTTP server to capture the callback automatically — this can be refined after the initial version works.

**Step 2: Build and verify**

Run: `xcodebuild -scheme Transcribe build`
Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add Transcribe/Services/ClaudeOAuthManager.swift
git commit -m "feat: add Claude OAuth 2.0 PKCE manager"
```

---

## Task 7: Conversation Analyzer (Claude API Client)

**Files:**
- Create: `Transcribe/Services/ConversationAnalyzer.swift`

**Step 1: Create the Claude API client**

```swift
import Foundation

struct DiagramNode: Codable, Identifiable {
    let id: String
    let label: String
    let summary: String
}

struct DiagramEdge: Codable {
    let source: String
    let target: String
    let relationship: String
}

struct DiagramData: Codable {
    let nodes: [DiagramNode]
    let edges: [DiagramEdge]
}

class ConversationAnalyzer {
    private let oauthManager: ClaudeOAuthManager

    init(oauthManager: ClaudeOAuthManager) {
        self.oauthManager = oauthManager
    }

    func analyze(transcript: String) async throws -> DiagramData {
        guard let token = oauthManager.getAccessToken() else {
            throw AnalyzerError.notAuthenticated
        }

        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        let systemPrompt = """
        Analyze the following conversation transcript. Extract the main ideas as nodes and their logical connections as edges.
        Return ONLY valid JSON in this exact format, no other text:
        {
          "nodes": [{"id": "1", "label": "Short Title", "summary": "Brief description of the idea"}],
          "edges": [{"source": "1", "target": "2", "relationship": "leads to"}]
        }
        Keep it concise: max 8-12 nodes. Focus on the key ideas and how they relate.
        """

        let body: [String: Any] = [
            "model": "claude-sonnet-4-6",
            "max_tokens": 2048,
            "system": systemPrompt,
            "messages": [
                ["role": "user", "content": transcript]
            ]
        ]

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw AnalyzerError.apiError("API returned non-200 status")
        }

        // Parse the Claude response to extract the text content
        let claudeResponse = try JSONDecoder().decode(ClaudeResponse.self, from: data)
        guard let textContent = claudeResponse.content.first(where: { $0.type == "text" }),
              let jsonData = textContent.text.data(using: .utf8) else {
            throw AnalyzerError.parseError("No text in response")
        }

        return try JSONDecoder().decode(DiagramData.self, from: jsonData)
    }
}

struct ClaudeResponse: Codable {
    let content: [ContentBlock]
}

struct ContentBlock: Codable {
    let type: String
    let text: String?
}

enum AnalyzerError: LocalizedError {
    case notAuthenticated
    case apiError(String)
    case parseError(String)

    var errorDescription: String? {
        switch self {
        case .notAuthenticated: return "Not signed in to Claude"
        case .apiError(let msg): return msg
        case .parseError(let msg): return msg
        }
    }
}
```

**Step 2: Build and verify**

Run: `xcodebuild -scheme Transcribe build`
Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add Transcribe/Services/ConversationAnalyzer.swift
git commit -m "feat: add ConversationAnalyzer for Claude-powered idea extraction"
```

---

## Task 8: Cytoscape.js Diagram HTML Bundle

**Files:**
- Create: `Transcribe/Resources/diagram.html`

**Step 1: Create the bundled HTML file with Cytoscape.js**

```html
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    body { font-family: -apple-system, BlinkMacSystemFont, sans-serif; background: #1a1a2e; overflow: hidden; }
    #cy { width: 100vw; height: 100vh; }
</style>
<script src="https://unpkg.com/cytoscape@3.30.4/dist/cytoscape.min.js"></script>
<script src="https://unpkg.com/cytoscape-cose-bilkent@4.1.0/cytoscape-cose-bilkent.js"></script>
</head>
<body>
<div id="cy"></div>
<script>
    let cy;

    function initDiagram(data) {
        const elements = [];

        data.nodes.forEach(node => {
            elements.push({
                data: { id: node.id, label: node.label, summary: node.summary }
            });
        });

        data.edges.forEach(edge => {
            elements.push({
                data: {
                    id: edge.source + '-' + edge.target,
                    source: edge.source,
                    target: edge.target,
                    label: edge.relationship
                }
            });
        });

        cy = cytoscape({
            container: document.getElementById('cy'),
            elements: elements,
            style: [
                {
                    selector: 'node',
                    style: {
                        'label': 'data(label)',
                        'text-wrap': 'wrap',
                        'text-max-width': '120px',
                        'font-size': '13px',
                        'font-family': '-apple-system, BlinkMacSystemFont, sans-serif',
                        'color': '#e0e0e0',
                        'text-valign': 'center',
                        'text-halign': 'center',
                        'background-color': '#16213e',
                        'border-width': 2,
                        'border-color': '#0f3460',
                        'shape': 'roundrectangle',
                        'width': 'label',
                        'height': 'label',
                        'padding': '18px'
                    }
                },
                {
                    selector: 'node:active',
                    style: { 'border-color': '#e94560', 'border-width': 3 }
                },
                {
                    selector: 'edge',
                    style: {
                        'label': 'data(label)',
                        'font-size': '11px',
                        'color': '#888',
                        'text-rotation': 'autorotate',
                        'text-margin-y': -10,
                        'width': 2,
                        'line-color': '#0f3460',
                        'target-arrow-color': '#0f3460',
                        'target-arrow-shape': 'triangle',
                        'curve-style': 'bezier',
                        'arrow-scale': 1.2
                    }
                }
            ],
            layout: {
                name: 'cose-bilkent',
                animate: true,
                animationDuration: 500,
                nodeRepulsion: 8000,
                idealEdgeLength: 150,
                edgeElasticity: 0.1,
                nestingFactor: 0.1,
                gravity: 0.25,
                numIter: 2500,
                padding: 40
            },
            minZoom: 0.3,
            maxZoom: 3,
            wheelSensitivity: 0.3
        });

        // Tooltip on tap
        cy.on('tap', 'node', function(evt) {
            const node = evt.target;
            window.webkit.messageHandlers.nodeTapped.postMessage({
                id: node.id(),
                label: node.data('label'),
                summary: node.data('summary')
            });
        });
    }

    // Called from Swift via evaluateJavaScript
    window.loadDiagram = function(jsonString) {
        const data = JSON.parse(jsonString);
        initDiagram(data);
    };
</script>
</body>
</html>
```

**Step 2: Verify the file is in Resources and will be included in the bundle**

Ensure the file is added to the Xcode target's "Copy Bundle Resources" build phase.

**Step 3: Commit**

```bash
git add Transcribe/Resources/diagram.html
git commit -m "feat: add Cytoscape.js diagram HTML bundle"
```

---

## Task 9: Diagram WebView Wrapper

**Files:**
- Create: `Transcribe/Views/DiagramWebView.swift`

**Step 1: Create the WKWebView SwiftUI wrapper**

```swift
import SwiftUI
import WebKit

struct DiagramWebView: NSViewRepresentable {
    let diagramData: DiagramData?
    var onNodeTapped: ((String, String) -> Void)?

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let handler = context.coordinator
        config.userContentController.add(handler, name: "nodeTapped")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")

        if let htmlURL = Bundle.main.url(forResource: "diagram", withExtension: "html") {
            webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
        }

        context.coordinator.webView = webView
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        if let data = diagramData {
            context.coordinator.loadDiagram(data)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onNodeTapped: onNodeTapped)
    }

    class Coordinator: NSObject, WKScriptMessageHandler {
        var webView: WKWebView?
        var onNodeTapped: ((String, String) -> Void)?
        private var pendingData: DiagramData?

        init(onNodeTapped: ((String, String) -> Void)?) {
            self.onNodeTapped = onNodeTapped
        }

        func loadDiagram(_ data: DiagramData) {
            guard let webView = webView else { return }
            guard let jsonData = try? JSONEncoder().encode(data),
                  let jsonString = String(data: jsonData, encoding: .utf8) else { return }

            let escaped = jsonString.replacingOccurrences(of: "'", with: "\\'")
            webView.evaluateJavaScript("window.loadDiagram('\(escaped)')")
        }

        func userContentController(_ userContentController: WKUserContentController,
                                    didReceive message: WKScriptMessage) {
            if message.name == "nodeTapped",
               let body = message.body as? [String: String],
               let label = body["label"],
               let summary = body["summary"] {
                onNodeTapped?(label, summary)
            }
        }
    }
}
```

**Step 2: Build and verify**

Run: `xcodebuild -scheme Transcribe build`
Expected: BUILD SUCCEEDED

**Step 3: Commit**

```bash
git add Transcribe/Views/DiagramWebView.swift
git commit -m "feat: add WKWebView wrapper for Cytoscape.js diagrams"
```

---

## Task 10: Diagram Tab (Full UI)

**Files:**
- Create: `Transcribe/Views/DiagramTabView.swift`
- Modify: `Transcribe/ContentView.swift`

**Step 1: Create the diagram tab view**

```swift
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
                // Left: input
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

                // Right: diagram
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
```

**Step 2: Update ContentView to wire everything together**

```swift
import SwiftUI

struct ContentView: View {
    @State private var selectedTab: AppTab = .transcribe
    @StateObject private var oauthManager = ClaudeOAuthManager()
    @StateObject private var transcriptionManager = TranscriptionManager()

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
```

**Step 3: Build and verify**

Run: `xcodebuild -scheme Transcribe build`
Expected: BUILD SUCCEEDED

**Step 4: Commit**

```bash
git add Transcribe/Views/DiagramTabView.swift Transcribe/ContentView.swift
git commit -m "feat: complete diagram tab with Claude analysis and Cytoscape rendering"
```

---

## Task 11: Connect Transcribe → Diagram Flow

**Files:**
- Modify: `Transcribe/Views/TranscribeTabView.swift`
- Modify: `Transcribe/ContentView.swift`

**Step 1: Add "Diagram this" button after transcription**

Add a button in `TranscribeTabView` that passes the transcription text to the diagram tab:

```swift
// After the transcription text in TranscribeTabView
Button("Diagram this →") {
    onDiagramRequest?(manager.transcriptionText)
}
.buttonStyle(.bordered)
```

Add a callback `var onDiagramRequest: ((String) -> Void)?` to `TranscribeTabView`.

**Step 2: Wire it in ContentView**

In ContentView, pass a closure that switches to the diagram tab and pre-fills the transcript.

**Step 3: Build and verify**

Run: `xcodebuild -scheme Transcribe build`
Expected: BUILD SUCCEEDED

**Step 4: Commit**

```bash
git add Transcribe/Views/TranscribeTabView.swift Transcribe/ContentView.swift
git commit -m "feat: add 'Diagram this' button to connect transcription to diagram tab"
```

---

## Task 12: App Entitlements and Info.plist

**Files:**
- Create/Modify: `Transcribe/Transcribe.entitlements`
- Create/Modify: `Transcribe/Info.plist`

**Step 1: Add required entitlements**

```xml
<!-- Transcribe.entitlements -->
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <true/>
    <key>com.apple.security.files.user-selected.read-only</key>
    <true/>
    <key>com.apple.security.network.client</key>
    <true/>
</dict>
</plist>
```

Entitlements: sandbox enabled, read access for dropped files, network for Claude API and Cytoscape CDN.

**Step 2: Disable sandbox if model path is outside container**

The WhisperKit model lives at `~/Library/Application Support/Lagos/...` which may not be accessible in a sandboxed app. If sandboxing blocks model loading, either:
- Disable sandbox (`com.apple.security.app-sandbox` = false)
- Or add `com.apple.security.files.user-selected.read-write` and use an open panel on first launch to get access

**Step 3: Commit**

```bash
git add Transcribe/Transcribe.entitlements
git commit -m "chore: add app entitlements for file access and networking"
```

---

## Task 13: Final Integration Test

**Step 1: Build the complete app**

Run: `xcodebuild -scheme Transcribe -destination 'platform=macOS' build`
Expected: BUILD SUCCEEDED

**Step 2: Manual test — Transcription**

1. Launch the app
2. Drop a `.m4a` or `.mp3` voice message file
3. Verify transcription text appears

**Step 3: Manual test — Diagram**

1. Switch to Diagram tab
2. Sign in with Claude
3. Paste a conversation transcript
4. Click "Generate Diagram"
5. Verify interactive flowchart renders

**Step 4: Final commit**

```bash
git add -A
git commit -m "feat: complete WhatsApp Voice Transcriber & Conversation Mapper v1"
```

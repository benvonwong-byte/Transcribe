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

    @MainActor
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

        let claudeResponse = try JSONDecoder().decode(ClaudeResponse.self, from: data)
        guard let textContent = claudeResponse.content.first(where: { $0.type == "text" }),
              let text = textContent.text,
              let jsonData = text.data(using: .utf8) else {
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

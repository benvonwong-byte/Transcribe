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

        state = codeVerifier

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

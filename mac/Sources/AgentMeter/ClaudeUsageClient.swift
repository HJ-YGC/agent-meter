import Foundation
import Security

final class ClaudeUsageClient: @unchecked Sendable {
    private static let usageURL = URL(string: "https://api.anthropic.com/api/oauth/usage")!
    private static let oauthBetaHeader = "oauth-2025-04-20"
    private static let defaultUserAgent = "claude-code/2.1.337"
    private static let keychainService = "Claude Code-credentials"

    private let timeout: TimeInterval
    private let fileManager: FileManager
    private let session: URLSession

    init(
        timeout: TimeInterval = 15,
        fileManager: FileManager = .default,
        session: URLSession = .shared
    ) {
        self.timeout = timeout
        self.fileManager = fileManager
        self.session = session
    }

    func fetch() async throws -> ClaudeUsageSnapshot {
        guard let credentials = loadCredentials() else {
            throw ClaudeUsageError.credentialsNotFound
        }

        var request = URLRequest(url: Self.usageURL, timeoutInterval: timeout)
        request.httpMethod = "GET"
        request.setValue("Bearer \(credentials.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue(Self.oauthBetaHeader, forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(Self.defaultUserAgent, forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw ClaudeUsageError.network(error.localizedDescription)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ClaudeUsageError.invalidResponse
        }

        switch httpResponse.statusCode {
        case 200...299:
            return try ClaudeUsageParser.parseUsage(data: data, planType: credentials.subscriptionType)
        case 401, 403:
            throw ClaudeUsageError.unauthorized
        case 429:
            throw ClaudeUsageError.rateLimited
        default:
            let message = extractServerMessage(from: data)
            throw ClaudeUsageError.server(httpResponse.statusCode, message)
        }
    }

    private func loadCredentials() -> ClaudeUsageParser.Credentials? {
        if let envToken = ProcessInfo.processInfo.environment["CLAUDE_OAUTH_TOKEN"]?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !envToken.isEmpty {
            return ClaudeUsageParser.Credentials(accessToken: envToken, subscriptionType: nil)
        }

        let home = fileManager.homeDirectoryForCurrentUser.path
        let fileCandidates = [
            "\(home)/.claude/.credentials.json",
            "\(home)/.credentials.json"
        ]
        for path in fileCandidates {
            if let data = fileManager.contents(atPath: path),
               let credentials = ClaudeUsageParser.parseCredentials(data: data) {
                return credentials
            }
        }

        if let keychainData = readKeychainItem(service: Self.keychainService),
           let credentials = ClaudeUsageParser.parseCredentials(data: keychainData) {
            return credentials
        }

        return nil
    }

    private func readKeychainItem(service: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return nil
        }
        return data
    }

    private func extractServerMessage(from data: Data) -> String? {
        guard
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }
        if let error = object["error"] as? [String: Any], let message = error["message"] as? String {
            return message
        }
        return object["message"] as? String
    }
}

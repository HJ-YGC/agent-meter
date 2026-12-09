import Foundation

enum ClaudeUsageParser {
    private struct UsageResponsePayload: Decodable {
        let fiveHour: WindowPayload?
        let sevenDay: WindowPayload?
        let sevenDaySonnet: WindowPayload?
        let sevenDayOpus: WindowPayload?
        let extraUsage: ExtraUsagePayload?

        enum CodingKeys: String, CodingKey {
            case fiveHour = "five_hour"
            case sevenDay = "seven_day"
            case sevenDaySonnet = "seven_day_sonnet"
            case sevenDayOpus = "seven_day_opus"
            case extraUsage = "extra_usage"
        }
    }

    private struct WindowPayload: Decodable {
        let utilization: Double?
        let resetsAt: String?

        enum CodingKeys: String, CodingKey {
            case utilization
            case resetsAt = "resets_at"
        }
    }

    private struct ExtraUsagePayload: Decodable {
        let isEnabled: Bool?
        let monthlyLimit: Double?
        let usedCredits: Double?
        let utilization: Double?

        enum CodingKeys: String, CodingKey {
            case isEnabled = "is_enabled"
            case monthlyLimit = "monthly_limit"
            case usedCredits = "used_credits"
            case utilization
        }
    }

    private struct CredentialsPayload: Decodable {
        struct OAuthPayload: Decodable {
            let accessToken: String?
            let subscriptionType: String?
        }

        let claudeAiOauth: OAuthPayload?
        let accessToken: String?
        let subscriptionType: String?
    }

    struct Credentials: Equatable, Sendable {
        let accessToken: String
        let subscriptionType: String?
    }

    static func parseCredentials(data: Data) -> Credentials? {
        guard let payload = try? JSONDecoder().decode(CredentialsPayload.self, from: data) else {
            return nil
        }

        let token = nonEmpty(payload.claudeAiOauth?.accessToken) ?? nonEmpty(payload.accessToken)
        guard let accessToken = token else { return nil }

        let plan = nonEmpty(payload.claudeAiOauth?.subscriptionType) ?? nonEmpty(payload.subscriptionType)
        return Credentials(accessToken: accessToken, subscriptionType: plan)
    }

    static func parseUsage(data: Data, planType: String? = nil) throws -> ClaudeUsageSnapshot {
        let payload: UsageResponsePayload
        do {
            payload = try JSONDecoder().decode(UsageResponsePayload.self, from: data)
        } catch {
            throw ClaudeUsageError.invalidResponse
        }

        var primaryWindows: [ClaudeUsageSnapshot.QuotaWindow] = []
        if let window = makeWindow(id: "five_hour", label: "5시간 한도", payload: payload.fiveHour) {
            primaryWindows.append(window)
        }
        if let window = makeWindow(id: "seven_day", label: "주간 한도", payload: payload.sevenDay) {
            primaryWindows.append(window)
        }

        var modelWindows: [ClaudeUsageSnapshot.QuotaWindow] = []
        if let window = makeWindow(id: "seven_day_sonnet", label: "Sonnet 주간", payload: payload.sevenDaySonnet) {
            modelWindows.append(window)
        }
        if let window = makeWindow(id: "seven_day_opus", label: "Opus 주간", payload: payload.sevenDayOpus) {
            modelWindows.append(window)
        }

        guard !primaryWindows.isEmpty || !modelWindows.isEmpty else {
            throw ClaudeUsageError.invalidResponse
        }

        let extraUsage: ClaudeUsageSnapshot.ExtraUsage? = payload.extraUsage.map { raw in
            ClaudeUsageSnapshot.ExtraUsage(
                isEnabled: raw.isEnabled ?? false,
                monthlyLimit: raw.monthlyLimit,
                usedCredits: raw.usedCredits,
                utilization: raw.utilization
            )
        }

        return ClaudeUsageSnapshot(
            planType: nonEmpty(planType),
            primaryWindows: primaryWindows,
            modelWindows: modelWindows,
            extraUsage: extraUsage
        )
    }

    private static func makeWindow(
        id: String,
        label: String,
        payload: WindowPayload?
    ) -> ClaudeUsageSnapshot.QuotaWindow? {
        guard let payload, let utilization = payload.utilization else { return nil }
        return ClaudeUsageSnapshot.QuotaWindow(
            id: id,
            label: label,
            utilization: min(100, max(0, utilization)),
            resetsAt: parseDate(payload.resetsAt)
        )
    }

    private static func parseDate(_ raw: String?) -> Date? {
        guard let raw = nonEmpty(raw) else { return nil }

        let fractionalFormatter = ISO8601DateFormatter()
        fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let standardFormatter = ISO8601DateFormatter()
        standardFormatter.formatOptions = [.withInternetDateTime]

        let parsed = fractionalFormatter.date(from: raw) ?? standardFormatter.date(from: raw)
        guard let date = parsed, date.timeIntervalSince1970 > 1 else {
            return nil
        }
        return date
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}

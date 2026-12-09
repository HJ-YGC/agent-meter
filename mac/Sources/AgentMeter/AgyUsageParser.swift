import Foundation

enum AgyUsageParser {
    private struct RootPayload: Decodable {
        let status: String?
        let response: String?
        let error: String?
        let command: CommandPayload?
    }

    private struct CommandPayload: Decodable {
        let name: String?
        let data: UsageDataPayload?
    }

    private struct UsageDataPayload: Decodable {
        let description: String?
        let groups: [GroupPayload]?
    }

    private struct GroupPayload: Decodable {
        let name: String
        let description: String?
        let buckets: [BucketPayload]?
    }

    private struct BucketPayload: Decodable {
        let id: String?
        let name: String
        let description: String?
        let window: String?
        let remainingFraction: Double
        let resetTime: String?

        enum CodingKeys: String, CodingKey {
            case id
            case name
            case description
            case window
            case remainingFraction = "remaining_fraction"
            case resetTime = "reset_time"
        }
    }

    static func parse(data: Data) throws -> AgyUsageSnapshot {
        let payload = try decodeRoot(from: data)

        if let status = payload.status, status.uppercased() != "SUCCESS" {
            let message = payload.error ?? payload.response ?? status
            throw AgyUsageError.commandFailed(message)
        }

        guard let usageData = payload.command?.data, let rawGroups = usageData.groups, !rawGroups.isEmpty else {
            throw AgyUsageError.invalidResponse
        }

        let groups: [AgyUsageSnapshot.ModelGroup] = rawGroups.compactMap { rawGroup in
            let rawBuckets = rawGroup.buckets ?? []
            guard !rawBuckets.isEmpty else { return nil }

            let buckets = rawBuckets.enumerated().map { index, rawBucket in
                let window = rawBucket.window ?? rawBucket.name
                let bucketID = rawBucket.id ?? "\(rawGroup.name)-\(window)-\(index)"
                let fraction = min(1.0, max(0.0, rawBucket.remainingFraction))
                return AgyUsageSnapshot.QuotaBucket(
                    id: bucketID,
                    name: rawBucket.name,
                    description: nonEmpty(rawBucket.description),
                    window: window,
                    remainingFraction: fraction,
                    resetsAt: parseResetDate(rawBucket.resetTime)
                )
            }
            .sorted { lhs, rhs in
                windowSortOrder(lhs.window) < windowSortOrder(rhs.window)
            }

            return AgyUsageSnapshot.ModelGroup(
                id: rawGroup.name,
                name: rawGroup.name,
                description: nonEmpty(rawGroup.description),
                buckets: buckets
            )
        }

        guard !groups.isEmpty else {
            throw AgyUsageError.invalidResponse
        }

        return AgyUsageSnapshot(
            description: nonEmpty(usageData.description),
            groups: groups
        )
    }

    private static func decodeRoot(from data: Data) throws -> RootPayload {
        let decoder = JSONDecoder()
        if let direct = try? decoder.decode(RootPayload.self, from: data) {
            return direct
        }

        if let text = String(data: data, encoding: .utf8) {
            for line in text.split(whereSeparator: \.isNewline).reversed() {
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.hasPrefix("{"), let lineData = trimmed.data(using: .utf8) else { continue }
                if let decoded = try? decoder.decode(RootPayload.self, from: lineData) {
                    return decoded
                }
            }
        }

        throw AgyUsageError.invalidResponse
    }

    private static func parseResetDate(_ raw: String?) -> Date? {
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

    private static func windowSortOrder(_ window: String) -> Int {
        switch window.lowercased() {
        case "5h": return 0
        case "weekly": return 1
        default: return 2
        }
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}

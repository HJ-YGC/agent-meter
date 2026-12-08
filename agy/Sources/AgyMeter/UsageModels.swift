import Foundation

struct UsageSnapshot: Equatable, Sendable {
    struct QuotaBucket: Equatable, Identifiable, Sendable {
        let id: String
        let name: String
        let description: String?
        let window: String
        let remainingFraction: Double
        let resetsAt: Date?

        var remainingPercent: Int {
            let clamped = min(1.0, max(0.0, remainingFraction))
            return min(100, max(0, Int((clamped * 100).rounded())))
        }

        var usedPercent: Int {
            max(0, 100 - remainingPercent)
        }

        var windowLabel: String {
            switch window.lowercased() {
            case "5h":
                return "5시간 한도"
            case "weekly":
                return "주간 한도"
            default:
                return name
            }
        }
    }

    struct ModelGroup: Equatable, Identifiable, Sendable {
        let id: String
        let name: String
        let description: String?
        let buckets: [QuotaBucket]

        var highestUsedPercent: Int {
            buckets.map(\.usedPercent).max() ?? 0
        }
    }

    let description: String?
    let groups: [ModelGroup]

    var allBuckets: [QuotaBucket] {
        groups.flatMap(\.buckets)
    }

    var geminiGroup: ModelGroup? {
        groups.first { group in
            group.name.localizedCaseInsensitiveContains("gemini")
                || group.buckets.contains { $0.id.localizedCaseInsensitiveContains("gemini") }
        }
    }

    private var statusBuckets: [QuotaBucket] {
        geminiGroup?.buckets ?? allBuckets
    }

    var highestUsedBucket: QuotaBucket? {
        statusBuckets.max { lhs, rhs in
            if lhs.usedPercent != rhs.usedPercent {
                return lhs.usedPercent < rhs.usedPercent
            }
            return lhs.remainingFraction > rhs.remainingFraction
        }
    }

    var headlineUsedPercent: Int {
        highestUsedBucket?.usedPercent ?? 0
    }

    var headlineRemainingPercent: Int {
        max(0, 100 - headlineUsedPercent)
    }

    var fiveHourRemainingPercent: Int? {
        statusBuckets
            .filter { $0.window.lowercased() == "5h" }
            .map(\.remainingPercent)
            .min()
    }

    var weeklyRemainingPercent: Int? {
        statusBuckets
            .filter { $0.window.lowercased() == "weekly" }
            .map(\.remainingPercent)
            .min()
    }
}

enum AgyUsageError: LocalizedError, Equatable {
    case agyNotFound
    case launchFailed(String)
    case timedOut
    case commandFailed(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .agyNotFound:
            return "agy CLI를 찾지 못했습니다. Antigravity CLI 설치 또는 AGY_PATH 설정을 확인해 주세요."
        case .launchFailed(let message):
            return "Agy 사용량 조회를 시작하지 못했습니다: \(message)"
        case .timedOut:
            return "Agy 사용량 응답 시간이 초과되었습니다."
        case .commandFailed(let message):
            return "Agy가 오류를 반환했습니다: \(message)"
        case .invalidResponse:
            return "Agy 사용량 응답 형식을 해석하지 못했습니다."
        }
    }
}

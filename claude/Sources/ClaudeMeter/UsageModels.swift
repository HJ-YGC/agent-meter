import Foundation

struct UsageSnapshot: Equatable, Sendable {
    struct QuotaWindow: Equatable, Identifiable, Sendable {
        let id: String
        let label: String
        let utilization: Double
        let resetsAt: Date?

        var usedPercent: Int {
            min(100, max(0, Int(utilization.rounded())))
        }

        var remainingPercent: Int {
            max(0, 100 - usedPercent)
        }
    }

    struct ExtraUsage: Equatable, Sendable {
        let isEnabled: Bool
        let monthlyLimit: Double?
        let usedCredits: Double?
        let utilization: Double?

        var usedPercent: Int? {
            guard let utilization else { return nil }
            return min(100, max(0, Int(utilization.rounded())))
        }
    }

    let planType: String?
    let primaryWindows: [QuotaWindow]
    let modelWindows: [QuotaWindow]
    let extraUsage: ExtraUsage?

    var allWindows: [QuotaWindow] {
        primaryWindows + modelWindows
    }

    var mostConstrainedWindow: QuotaWindow? {
        allWindows.min { lhs, rhs in
            if lhs.remainingPercent != rhs.remainingPercent {
                return lhs.remainingPercent < rhs.remainingPercent
            }
            return lhs.utilization > rhs.utilization
        }
    }

    var headlineRemainingPercent: Int {
        mostConstrainedWindow?.remainingPercent ?? 100
    }

    var headlineUsedPercent: Int {
        max(0, 100 - headlineRemainingPercent)
    }
}

enum ClaudeUsageError: LocalizedError, Equatable {
    case credentialsNotFound
    case unauthorized
    case rateLimited
    case network(String)
    case server(Int, String?)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .credentialsNotFound:
            return "Claude Code 로그인 정보를 찾지 못했습니다. 터미널에서 claude 로그인을 확인해 주세요."
        case .unauthorized:
            return "Claude Code 인증이 만료되었습니다. 터미널에서 claude를 실행해 다시 로그인해 주세요."
        case .rateLimited:
            return "요청이 너무 많아 잠시 제한되었습니다. 잠시 후 자동으로 다시 조회합니다."
        case .network(let message):
            return "Claude 사용량 조회에 실패했습니다: \(message)"
        case .server(let code, let message):
            if let message, !message.isEmpty {
                return "Claude API 오류 (\(code)): \(message)"
            }
            return "Claude API가 오류(\(code))를 반환했습니다."
        case .invalidResponse:
            return "Claude 사용량 응답 형식을 해석하지 못했습니다."
        }
    }
}

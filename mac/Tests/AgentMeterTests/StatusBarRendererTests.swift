import AppKit
import XCTest
@testable import AgentMeter

@MainActor
final class StatusBarRendererTests: XCTestCase {
    func testCombinedStatusImageScalesWidthWithProviderCount() {
        let states = makeSampleStates()

        let one = StatusBarRenderer.makeCombinedStatusImage(
            providers: [.codex],
            states: states
        )
        let two = StatusBarRenderer.makeCombinedStatusImage(
            providers: [.codex, .claude],
            states: states
        )
        let three = StatusBarRenderer.makeCombinedStatusImage(
            providers: [.codex, .claude, .agy],
            states: states
        )

        for image in [one, two, three] {
            XCTAssertTrue(image.isTemplate)
            XCTAssertEqual(image.size.height, 22.0)
            XCTAssertGreaterThan(image.size.width, 0)
            XCTAssertNotNil(image.tiffRepresentation)
        }

        XCTAssertLessThan(one.size.width, two.size.width)
        XCTAssertLessThan(two.size.width, three.size.width)
        XCTAssertEqual(
            three.accessibilityDescription,
            "Codex 94%, Claude 80%, Agy 5h 74% 7d 13%"
        )
    }

    func testCombinedStatusImageHandlesLoadingErrorAndEmptyStates() {
        let states: [AgentProvider: ProviderState] = [
            .codex: ProviderState(snapshot: nil, isLoading: true, errorMessage: nil, lastUpdated: nil),
            .claude: ProviderState(snapshot: nil, isLoading: false, errorMessage: "network error", lastUpdated: nil),
            .agy: ProviderState(snapshot: nil, isLoading: false, errorMessage: nil, lastUpdated: nil),
        ]

        let image = StatusBarRenderer.makeCombinedStatusImage(
            providers: [.codex, .claude, .agy],
            states: states
        )

        XCTAssertTrue(image.isTemplate)
        XCTAssertEqual(image.size.height, 22.0)
        XCTAssertGreaterThan(image.size.width, 0)
        XCTAssertNotNil(image.tiffRepresentation)
        XCTAssertEqual(
            image.accessibilityDescription,
            "Codex 불러오는 중, Claude 오류, Agy"
        )
    }

    private func makeSampleStates() -> [AgentProvider: ProviderState] {
        let codex = CodexUsageSnapshot(
            usedPercent: 6,
            windowDurationMinutes: 300,
            resetsAt: nil,
            planType: "plus",
            todayTokens: 12_345,
            lifetimeTokens: 98_765,
            currentStreakDays: 4,
            dailyUsage: []
        )
        let claude = ClaudeUsageSnapshot(
            planType: "max",
            primaryWindows: [
                .init(id: "5h", label: "5시간 한도", utilization: 20, resetsAt: nil),
            ],
            modelWindows: [],
            extraUsage: nil
        )
        let agy = AgyUsageSnapshot(
            description: nil,
            groups: [
                .init(
                    id: "gemini",
                    name: "Gemini",
                    description: nil,
                    buckets: [
                        .init(id: "gemini-5h", name: "5h", description: nil, window: "5h", remainingFraction: 0.74, resetsAt: nil),
                        .init(id: "gemini-weekly", name: "weekly", description: nil, window: "weekly", remainingFraction: 0.13, resetsAt: nil),
                    ]
                ),
            ]
        )

        return [
            .codex: ProviderState(snapshot: .codex(codex), isLoading: false, errorMessage: nil, lastUpdated: Date()),
            .claude: ProviderState(snapshot: .claude(claude), isLoading: false, errorMessage: nil, lastUpdated: Date()),
            .agy: ProviderState(snapshot: .agy(agy), isLoading: false, errorMessage: nil, lastUpdated: Date()),
        ]
    }
}

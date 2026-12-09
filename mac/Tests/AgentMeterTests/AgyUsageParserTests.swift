import XCTest
@testable import AgentMeter

final class AgyUsageParserTests: XCTestCase {
    func testParsesGroupsAndSortsWindows() throws {
        let json = """
        {
          "conversation_id": "",
          "status": "SUCCESS",
          "response": "Gemini Models\\tWeekly Limit Remaining\\t98%\\t2026-12-12T05:43:43Z",
          "command": {
            "name": "usage",
            "data": {
              "description": "Within each group, models share a weekly limit and a 5-hour limit.",
              "groups": [
                {
                  "name": "Gemini Models",
                  "description": "Models within this group: Gemini 4 Neon, Gemini 4 Carbon",
                  "buckets": [
                    {
                      "id": "gemini-weekly",
                      "name": "Weekly Limit Remaining",
                      "description": "Refreshes in 6 days",
                      "window": "weekly",
                      "remaining_fraction": 0.9783710837364197,
                      "reset_time": "2026-12-12T05:43:43Z"
                    },
                    {
                      "id": "gemini-5h",
                      "name": "Five Hour Limit Remaining",
                      "description": "Refreshes in 3 hours",
                      "window": "5h",
                      "remaining_fraction": 0.62,
                      "reset_time": "2026-12-05T15:43:43Z"
                    }
                  ]
                },
                {
                  "name": "Claude and GPT models",
                  "description": "Models within this group: Claude Opus 5.5",
                  "buckets": [
                    {
                      "id": "3p-weekly",
                      "name": "Weekly Limit Remaining",
                      "window": "weekly",
                      "remaining_fraction": 1,
                      "reset_time": "1970-01-01T00:00:00Z"
                    },
                    {
                      "id": "3p-5h",
                      "name": "Five Hour Limit Remaining",
                      "window": "5h",
                      "remaining_fraction": 1,
                      "reset_time": "1970-01-01T00:00:00Z"
                    }
                  ]
                }
              ]
            }
          }
        }
        """

        let snapshot = try AgyUsageParser.parse(data: Data(json.utf8))

        XCTAssertEqual(snapshot.groups.count, 2)
        XCTAssertEqual(snapshot.headlineUsedPercent, 38)
        XCTAssertEqual(snapshot.headlineRemainingPercent, 62)
        XCTAssertEqual(snapshot.fiveHourRemainingPercent, 62)
        XCTAssertEqual(snapshot.weeklyRemainingPercent, 98)

        let gemini = try XCTUnwrap(snapshot.groups.first)
        XCTAssertEqual(gemini.name, "Gemini Models")
        XCTAssertEqual(gemini.buckets.map(\.window), ["5h", "weekly"])
        XCTAssertEqual(gemini.buckets[0].windowLabel, "5시간 한도")
        XCTAssertEqual(gemini.buckets[0].usedPercent, 38)
        XCTAssertEqual(gemini.buckets[0].remainingPercent, 62)
        XCTAssertNotNil(gemini.buckets[0].resetsAt)
        XCTAssertEqual(gemini.buckets[1].windowLabel, "주간 한도")
        XCTAssertEqual(gemini.buckets[1].usedPercent, 2)
        XCTAssertEqual(gemini.buckets[1].remainingPercent, 98)

        let thirdParty = snapshot.groups[1]
        XCTAssertEqual(thirdParty.buckets[0].remainingPercent, 100)
        XCTAssertEqual(thirdParty.buckets[0].usedPercent, 0)
        XCTAssertNil(thirdParty.buckets[0].resetsAt)
        XCTAssertNil(thirdParty.buckets[1].resetsAt)
    }

    func testParsesJSONPrecededByLogLines() throws {
        let output = """
        I1205 21:00:00.000000 1 server.go:100] Starting language server
        {"status":"SUCCESS","command":{"name":"usage","data":{"groups":[{"name":"Gemini Models","buckets":[{"id":"g-5h","name":"Five Hour Limit Remaining","window":"5h","remaining_fraction":0.85,"reset_time":"2026-12-05T15:43:43.123Z"}]}]}}}
        """

        let snapshot = try AgyUsageParser.parse(data: Data(output.utf8))
        XCTAssertEqual(snapshot.headlineUsedPercent, 15)
        XCTAssertNotNil(snapshot.groups.first?.buckets.first?.resetsAt)
    }

    func testThrowsCommandFailedWhenStatusIsNotSuccess() {
        let json = """
        {"status":"ERROR","error":"Not logged in"}
        """

        XCTAssertThrowsError(try AgyUsageParser.parse(data: Data(json.utf8))) { error in
            XCTAssertEqual(error as? AgyUsageError, .commandFailed("Not logged in"))
        }
    }

    func testStatusPercentsAlwaysUseGeminiGroupOverThirdParty() throws {
        let json = """
        {
          "status": "SUCCESS",
          "command": {
            "name": "usage",
            "data": {
              "groups": [
                {
                  "name": "Claude and GPT models",
                  "buckets": [
                    {
                      "id": "3p-5h",
                      "name": "Five Hour Limit Remaining",
                      "window": "5h",
                      "remaining_fraction": 0.12
                    },
                    {
                      "id": "3p-weekly",
                      "name": "Weekly Limit Remaining",
                      "window": "weekly",
                      "remaining_fraction": 0.25
                    }
                  ]
                },
                {
                  "name": "Gemini Models",
                  "buckets": [
                    {
                      "id": "gemini-5h",
                      "name": "Five Hour Limit Remaining",
                      "window": "5h",
                      "remaining_fraction": 0.84
                    },
                    {
                      "id": "gemini-weekly",
                      "name": "Weekly Limit Remaining",
                      "window": "weekly",
                      "remaining_fraction": 0.91
                    }
                  ]
                }
              ]
            }
          }
        }
        """

        let snapshot = try AgyUsageParser.parse(data: Data(json.utf8))
        XCTAssertEqual(snapshot.fiveHourRemainingPercent, 84)
        XCTAssertEqual(snapshot.weeklyRemainingPercent, 91)
        XCTAssertEqual(snapshot.headlineRemainingPercent, 84)
        XCTAssertEqual(snapshot.headlineUsedPercent, 16)
    }

    func testThrowsInvalidResponseWhenGroupsMissing() {
        let json = """
        {"status":"SUCCESS","command":{"name":"usage","data":{"groups":[]}}}
        """

        XCTAssertThrowsError(try AgyUsageParser.parse(data: Data(json.utf8))) { error in
            XCTAssertEqual(error as? AgyUsageError, .invalidResponse)
        }
    }
}

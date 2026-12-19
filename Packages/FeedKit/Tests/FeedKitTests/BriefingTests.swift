import Foundation
import Testing
@testable import FeedKit

@Suite struct BriefingTests {
    let now = Date(timeIntervalSince1970: 1_797_640_000)

    func sampleInput() throws -> BriefingInput {
        let quotes = [
            Quote(instrument: .sp500, price: 7301.33, previousClose: 7196.6, currency: "USD", asOf: now, state: .closed, points: []),
            Quote(instrument: .gold, price: 3677.9, previousClose: 3734.6, currency: "USD", asOf: now, state: .closed, points: []),
        ]
        let stories = NewsService.rank(try fixtureArticles(), now: now, maxAge: 72 * 3600, perCategory: 15)
        let quakeNear = quake(4.8, at: nearTustin, now: now, id: "near")
        var withDistance = quakeNear
        withDistance.distanceMiles = 31
        return BriefingInput(date: now, placeName: "Tustin, CA", quotes: quotes,
                             nearbyAlerts: [withDistance], globalAlerts: [quake(7.1, at: japan, now: now, id: "jp")],
                             stories: stories)
    }

    @Test func userMessageContainsTheData() throws {
        let msg = BriefingPrompt.userMessage(for: try sampleInput())
        #expect(msg.contains("User's location: Tustin, CA"))
        #expect(msg.contains("S&P 500: 7,301.33 (+1.46% today, market closed)"))
        #expect(msg.contains("Gold: 3,677.90 (-1.52% today"))
        #expect(msg.contains("31 miles away"))
        #expect(msg.contains("## World news"))
        #expect(msg.contains("Luigi Mangione"))
        #expect(msg.contains("also AP, BBC"))
    }

    @Test func digestIgnoresTinyMarketWiggles() throws {
        var a = try sampleInput()
        let b = a
        a.quotes[0] = Quote(instrument: .sp500, price: 7302.0, previousClose: 7196.6, currency: "USD",
                            asOf: now, state: .closed, points: [])
        #expect(a.digest == b.digest)
        a.nearbyAlerts = []
        #expect(a.digest != b.digest)
    }

    @Test func requestFollowsTheAPIContract() throws {
        let request = try ClaudeBriefingClient.makeRequest(apiKey: "test-key", model: .opus, input: try sampleInput())
        #expect(request.url?.absoluteString == "https://api.anthropic.com/v1/messages")
        #expect(request.value(forHTTPHeaderField: "x-api-key") == "test-key")
        #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2026-10-21")
        #expect(request.value(forHTTPHeaderField: "anthropic-beta") == "server-side-fallback-2026-07-01")
        let body = try #require(JSONSerialization.jsonObject(with: request.httpBody!) as? [String: Any])
        #expect(body["model"] as? String == "claude-opus-5-5")
        #expect(body["fallbacks"] as? String == "default")
        #expect(body["thinking"] == nil)          // Opus 5.5 always thinks; disabling it is a 400.
        #expect(body["temperature"] == nil)       // Sampling params are rejected on current models.
        let output = try #require(body["output_config"] as? [String: Any])
        #expect(output["effort"] as? String == "medium")
        #expect((output["format"] as? [String: Any])?["type"] as? String == "json_schema")
    }

    @Test func haikuGetsNoServerFallback() throws {
        let request = try ClaudeBriefingClient.makeRequest(apiKey: "k", model: .haiku, input: try sampleInput())
        let body = try #require(JSONSerialization.jsonObject(with: request.httpBody!) as? [String: Any])
        #expect(body["fallbacks"] == nil)
        #expect(request.value(forHTTPHeaderField: "anthropic-beta") == nil)
    }

    @Test func parsesStructuredResponse() throws {
        let json = #"""
        {"id":"msg_1","type":"message","role":"assistant","model":"claude-opus-5-5",
         "content":[{"type":"thinking","thinking":"","signature":"x"},
                    {"type":"text","text":"{\"headline\":\"Quiet day locally; stocks rally.\",\"points\":[{\"topic\":\"markets\",\"text\":\"S&P 500 rose 1.5%.\"}]}"}],
         "stop_reason":"end_turn","usage":{"input_tokens":5120,"output_tokens":310}}
        """#
        let b = try ClaudeBriefingClient.parse(Data(json.utf8), status: 200, digest: "d", now: now)
        #expect(b.headline == "Quiet day locally; stocks rally.")
        #expect(b.points == [.init(topic: "markets", text: "S&P 500 rose 1.5%.")])
        #expect(b.model == "claude-opus-5-5")
        #expect(b.inputTokens == 5120)
    }

    @Test func refusalIsAnError() {
        let json = #"{"model":"claude-opus-5-5","content":[],"stop_reason":"refusal","usage":{}}"#
        #expect(throws: BriefingError.refused) {
            try ClaudeBriefingClient.parse(Data(json.utf8), status: 200, digest: "d", now: now)
        }
    }

    @Test func httpErrorsCarryTheMessage() {
        let json = #"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#
        do {
            _ = try ClaudeBriefingClient.parse(Data(json.utf8), status: 401, digest: "d", now: now)
            Issue.record("expected an error")
        } catch let error as BriefingError {
            #expect(error == .http(status: 401, message: "invalid x-api-key"))
            #expect(error.errorDescription?.contains("rejected") == true)
            #expect(!error.isTransient)
        } catch { Issue.record("wrong error \(error)") }
    }
}

import Foundation
import Testing
@testable import FeedKit

@Suite struct SnapshotTests {
    let now = Date(timeIntervalSince1970: 1_797_640_000)

    func sample() throws -> FeedSnapshot {
        var s = FeedSnapshot()
        let url = try #require(Bundle.module.url(forResource: "chart-GSPC", withExtension: "json", subdirectory: "Fixtures"))
        let data = try Data(contentsOf: url)
        s.quotes = [try YahooMarketProvider.parse(data, instrument: .sp500, now: now)]
        s.marketsUpdated = now
        s.stories = NewsService.rank(try fixtureArticles(), now: now, maxAge: 72 * 3600, perCategory: 15)
        s.newsUpdated = now
        s.alertPlace = UserPlace(name: "Tustin, CA", point: nearTustin, isUS: true)
        s.globalAlerts = [quake(7.1, at: japan, now: now, id: "jp")]
        s.alertsUpdated = now.addingTimeInterval(-60)
        s.briefingHeadline = "Markets rally."
        return s
    }

    @Test func roundTripsThroughAFile() throws {
        let file = SnapshotFile(url: FileManager.default.temporaryDirectory.appending(path: "snap-\(UUID()).json"))
        defer { try? FileManager.default.removeItem(at: file.url) }
        let s = try sample()
        try file.save(s)
        let loaded = try #require(file.load())
        #expect(loaded == s.trimmed())
        #expect(loaded.quote(.sp500)?.points.count == s.quotes[0].points.count)
        #expect(loaded.stories[.world]?.first?.alsoReportedBy == s.stories[.world]?.first?.alsoReportedBy)
        #expect(loaded.updated == now)
    }

    @Test func ignoresOtherFormatVersionsAndGarbage() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "snap-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        var s = FeedSnapshot()
        s.formatVersion = 999
        try JSONEncoder().encode(s).write(to: url)
        #expect(SnapshotFile(url: url).load() == nil)
        try Data("not json".utf8).write(to: url)
        #expect(SnapshotFile(url: url).load() == nil)
    }

    @Test func topStoriesMixesCategoriesBestFirst() throws {
        let s = try sample()
        let top = s.topStories(5, now: now)
        #expect(top.count == 5)
        let scores = top.map { $0.score(now: now) }
        #expect(scores == scores.sorted(by: >))
    }

    @Test func headlineAlertPrefersSeriousNearby() throws {
        var s = try sample()
        #expect(s.headlineAlert?.id == "jp")
        let minor = HazardAlert(id: "minor", kind: .earthquake, severity: .minor, title: "M3.1", detail: "",
                                point: nearTustin, time: now, url: nil, source: "USGS")
        s.nearbyAlerts = [minor]
        #expect(s.headlineAlert?.id == "jp")
        #expect(!s.hasSeriousNearby)
        let storm = HazardAlert(id: "storm", kind: .weather, severity: .severe, title: "Wind Warning", detail: "",
                                point: nearTustin, time: now, url: nil, source: "NWS")
        s.nearbyAlerts = [minor, storm]
        #expect(s.headlineAlert?.id == "storm")
        #expect(s.hasSeriousNearby)
    }
}

@Suite struct DeepLinkTests {
    @Test func roundTrips() throws {
        let target = URL(string: "https://www.bbc.co.uk/news/articles/abc?x=1&y=2#frag")!
        #expect(DeepLink(DeepLink.article(target).url) == .article(target))
        #expect(DeepLink(DeepLink.dashboard.url) == .dashboard)
    }

    @Test func rejectsOtherLinks() {
        #expect(DeepLink(URL(string: "https://example.com")!) == nil)
        #expect(DeepLink(URL(string: "myfeed://article?url=file:///etc/passwd")!) == nil)
        #expect(DeepLink(URL(string: "myfeed://unknown")!) == nil)
    }
}

import Foundation
import Testing
@testable import FeedKit

/// Regression tests against real headlines from 2026-12-18.
@Suite struct DedupeTests {
    let stories: [Story]

    init() throws {
        stories = StoryDeduplicator.stories(from: try fixtureArticles())
    }

    func story(containing text: String) throws -> Story {
        try #require(stories.first { $0.allArticles.contains { $0.title.contains(text) } }, "no story for \(text)")
    }

    // MARK: Must merge

    @Test(arguments: [
        ("Luigi Mangione sentenced to 35 years", 3),
        ("US soldier convicted of wire fraud over Polymarket", 3),
        ("FTC seeks $1 billion Google settlement", 2),
        ("Keenadu", 2),
        ("SonicWall warns of critical SMA1000", 2),
        ("1Password links November security breach", 2),
        ("Rubio lays groundwork to deport Somali", 2),
        ("Anthropic wants to solve biology", 2),
    ])
    func mergesSameEvent(headline: String, outlets: Int) throws {
        let s = try story(containing: headline)
        #expect(1 + s.alsoReportedBy.count == outlets, "\(s.primary.title) ← \(s.duplicates.map(\.title))")
    }

    @Test func primaryIsHighestPrioritySource() throws {
        // Reuters (priority 1) beats AP and BBC.
        #expect(try story(containing: "Mangione sentenced to 35 years").primary.sourceName == "Reuters")
        #expect(try story(containing: "Keenadu").primary.sourceName == "BleepingComputer")
    }

    // MARK: Must not merge

    @Test(arguments: [
        ("Booking.com warns of third-party breach", "AMP says third-party breach"),
        ("Deloitte data breach exposed info", "AMP says third-party breach"),
        ("Lutnick stands by embattled Nvidia CEO", "Nvidia shares some details"),
        ("Inside Luigi Mangione’s sentencing", "Luigi Mangione sentenced to 35 years"),
        ("Congress overrides Trump's Epstein bill veto", "Moment Trump's last-minute veto"),
    ])
    func keepsDifferentEventsApart(a: String, b: String) throws {
        #expect(try story(containing: a).id != story(containing: b).id)
    }

    @Test func sameOutletNeverMerged() {
        for s in stories {
            #expect(!s.duplicates.contains { $0.sourceName == s.primary.sourceName })
        }
    }

    @Test func noPromotionsOrEmptyHeadlines() {
        for s in stories {
            #expect(!Promotion.isPromotional(s.primary.title), "\(s.primary.title)")
            #expect(s.primary.title.count >= 10)
            #expect(!s.primary.title.hasSuffix("- Reuters"))
        }
    }

    // MARK: Units

    @Test func canonicalURLIgnoresTrackingAndWWW() {
        let a = URL(string: "https://www.bbc.co.uk/news/articles/abc?at_medium=RSS&at_campaign=rss")!
        let b = URL(string: "http://bbc.co.uk/news/articles/abc/#comments")!
        #expect(URLCanonicalizer.key(for: a) == URLCanonicalizer.key(for: b))
    }

    @Test func exactURLDuplicatesCollapse() {
        let link = URL(string: "https://www.bbc.co.uk/news/articles/abc")!
        let a = Article(title: "Alpha headline about one thing", link: link, sourceName: "BBC", sourcePriority: 3,
                        category: .world, published: .now, summary: "")
        let b = Article(title: "Alpha headline about one thing", link: link, sourceName: "BBC", sourcePriority: 4,
                        category: .world, published: .now, summary: "")
        #expect(StoryDeduplicator.stories(from: [a, b]).count == 1)
    }

    @Test func tokensDropPublisherSuffixAndStem() {
        let t = TitleSimilarity.tokens(for: "Hackers breach servers in attacks - BBC News", publisher: "BBC")
        #expect(t == ["hacker", "breach", "server", "attack"])
    }

    @Test func rankingPrefersCoverageAndFreshness() {
        let now = Date(timeIntervalSince1970: 1_797_640_000)
        func article(_ title: String, _ source: String, hoursAgo: Double) -> Article {
            Article(title: title, link: URL(string: "https://example.com/\(source)/\(title.hashValue)")!,
                    sourceName: source, sourcePriority: 1, category: .world,
                    published: now.addingTimeInterval(-hoursAgo * 3600), summary: "")
        }
        let articles = [
            article("Volcano erupts near Reykjavik forcing evacuations", "A", hoursAgo: 3),
            article("Volcano erupts near Reykjavik, evacuations ordered", "B", hoursAgo: 3),
            article("Local bakery wins regional pastry award", "C", hoursAgo: 1),
            article("Ancient story from two days ago about nothing", "D", hoursAgo: 48),
        ]
        let ranked = NewsService.rank(articles, now: now, maxAge: 36 * 3600, perCategory: 10)[.world] ?? []
        #expect(ranked.count == 2)
        #expect(ranked.first?.alsoReportedBy == ["B"])
    }
}

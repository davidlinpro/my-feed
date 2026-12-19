import Foundation
import Testing
@testable import FeedKit

func fixtureData(_ name: String, ext: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: ext, subdirectory: "Fixtures"))
    return try Data(contentsOf: url)
}

@Suite struct FeedParserTests {
    @Test(arguments: ["bleeping", "thehackernews", "cybernews", "verge", "verge-ai", "ars",
                      "techcrunch-ai", "mittr-ai", "bbc-world", "bbc-top", "reuters", "ap", "npr"])
    func parsesRealFeeds(name: String) throws {
        let items = try FeedParser.parse(fixtureData("feed-\(name)", ext: "xml"))
        #expect(items.count >= 5)
        for item in items {
            #expect(!item.title.isEmpty)
            #expect(item.link != nil, "missing link: \(item.title)")
            #expect(item.published != nil, "missing date: \(item.title)")
            #expect(!item.title.contains("<"))
        }
    }

    @Test func atomUsesAlternateLink() throws {
        let items = try FeedParser.parse(fixtureData("feed-verge", ext: "xml"))
        #expect(items.first?.link?.host() == "www.theverge.com")
    }

    @Test func googleNewsHasPublisher() throws {
        let items = try FeedParser.parse(fixtureData("feed-reuters", ext: "xml"))
        #expect(items.allSatisfy { $0.publisher != nil })
        #expect(items.contains { $0.publisher == "Reuters" })
    }

    @Test func parsesDateFormats() {
        #expect(FeedDate.parse("Sat, 19 Dec 2026 02:34:43 GMT") != nil)
        #expect(FeedDate.parse("Fri, 18 Dec 2026 21:10:00 +0000") != nil)
        #expect(FeedDate.parse("2026-12-18T18:47:42-05:00") != nil)
        #expect(FeedDate.parse("2026-12-18T18:47:42.123Z") != nil)
        #expect(FeedDate.parse("not a date") == nil)
    }

    @Test func stripsHTML() {
        #expect(HTMLText.plain("<p>Hello &amp; <b>world</b></p>") == "Hello & world")
        #expect(HTMLText.plain("abcdefghij", limit: 5) == "abcde…")
    }
}

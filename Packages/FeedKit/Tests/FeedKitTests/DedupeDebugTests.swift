import Foundation
import Testing
@testable import FeedKit

/// Loads every saved feed (captured 2026-12-18) as articles.
/// Run `DEDUPE_DEBUG=1 swift test --filter Debug` to print merges and near misses when tuning.
func fixtureArticles() throws -> [Article] {
    let map: [String: String] = [
        "bleeping": "bleepingcomputer", "thehackernews": "thehackernews", "cybernews": "cybernews",
        "verge": "verge", "verge-ai": "verge-ai", "ars": "ars", "techcrunch-ai": "techcrunch-ai",
        "mittr-ai": "mittr-ai", "bbc-world": "bbc-world", "bbc-top": "bbc-top", "reuters": "reuters",
        "ap": "ap", "npr": "npr",
    ]
    var all: [Article] = []
    for (file, id) in map {
        let source = try #require(NewsSource.defaults.first { $0.id == id })
        let items = try FeedParser.parse(fixtureData("feed-\(file)", ext: "xml"))
        all += NewsService.articles(from: items, source: source)
    }
    return all
}

@Suite struct DedupeClusterDebugTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["DEDUPE_DEBUG"] != nil))
    func printClusters() throws {
        let stories = StoryDeduplicator.stories(from: try fixtureArticles())
        for s in stories where !s.duplicates.isEmpty {
            print("■ [\(s.primary.sourceName)] \(s.primary.title)")
            for d in s.duplicates { print("    [\(d.sourceName)] \(d.title)") }
        }
        print("articles → stories:", try fixtureArticles().count, "→", stories.count)
    }
}

@Suite struct DedupeNearMissDebugTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["DEDUPE_DEBUG"] != nil))
    func printNearMisses() throws {
        let a = try fixtureArticles()
        let t = a.map { TitleSimilarity.tokens(for: $0.title, publisher: $0.sourceName) }
        let w = TitleSimilarity.Weights(documents: t)
        for i in a.indices { for j in a.indices where j > i && a[i].sourceName != a[j].sourceName {
            let sim = w.similarity(t[i], t[j])
            if sim >= 0.18 {
                print(String(format: "%.2f %@", sim, w.isSameStory(t[i], t[j]) ? "MERGE" : "-----"), "|", a[i].title, "||", a[j].title)
            }
        } }
    }
}

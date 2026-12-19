import Foundation

/// Fetches all sources in parallel, then deduplicates and ranks the stories per category.
public struct NewsService: Sendable {
    public struct Result: Sendable {
        public var stories: [NewsCategory: [Story]]
        public var failedSources: [NewsSource]
    }

    private let sources: [NewsSource]
    private let session: URLSession
    private let maxAge: TimeInterval
    private let perCategory: Int

    public init(sources: [NewsSource] = NewsSource.defaults,
                session: URLSession = .shared,
                maxAge: TimeInterval = 36 * 3600,
                perCategory: Int = 15) {
        self.sources = sources
        self.session = session
        self.maxAge = maxAge
        self.perCategory = perCategory
    }

    public func fetch(now: Date = .now) async -> Result {
        let (articles, failed) = await withTaskGroup(of: (NewsSource, [Article]?).self) { group in
            for source in sources {
                group.addTask { (source, try? await fetch(source)) }
            }
            var all: [Article] = []
            var failed: [NewsSource] = []
            for await (source, articles) in group {
                if let articles { all += articles } else { failed.append(source) }
            }
            return (all, failed)
        }
        return Result(stories: Self.rank(articles, now: now, maxAge: maxAge, perCategory: perCategory),
                      failedSources: sources.filter { failed.contains($0) })
    }

    /// Filters out old articles, merges duplicates (across all categories), and keeps the top stories.
    static func rank(_ articles: [Article], now: Date, maxAge: TimeInterval, perCategory: Int) -> [NewsCategory: [Story]] {
        let fresh = articles.filter { article in
            guard let date = article.published else { return true }
            return now.timeIntervalSince(date) <= maxAge
        }
        let stories = StoryDeduplicator.stories(from: fresh)
        var byCategory: [NewsCategory: [Story]] = [:]
        for category in NewsCategory.allCases {
            byCategory[category] = stories
                .filter { $0.category == category }
                .sorted { $0.score(now: now) > $1.score(now: now) }
                .prefix(perCategory)
                .map { $0 }
        }
        return byCategory
    }

    private func fetch(_ source: NewsSource) async throws -> [Article] {
        var request = URLRequest(url: source.url)
        request.setValue(FeedHTTP.userAgent, forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw FeedError.badResponse(status: http.statusCode)
        }
        return Self.articles(from: try FeedParser.parse(data), source: source)
    }

    static func articles(from items: [FeedItem], source: NewsSource) -> [Article] {
        items
            .sorted { ($0.published ?? .distantPast) > ($1.published ?? .distantPast) }
            .prefix(source.maxItems)
            .compactMap { item in
                guard let link = item.link else { return nil }
                // Aggregator titles end in " - Publisher"; strip it for display.
                var title = item.title
                if let publisher = item.publisher, title.hasSuffix("- \(publisher)") {
                    title = String(title.dropLast(publisher.count + 2))
                        .trimmingCharacters(in: .whitespaces)
                }
                // Aggregators sometimes send items with no real headline.
                guard title.count >= 10, !Promotion.isPromotional(title), !Promotion.isAdLink(link) else { return nil }
                return Article(title: title, link: link, sourceName: source.name,
                               sourcePriority: source.priority, category: source.category,
                               published: item.published, summary: item.summary)
            }
    }
}

/// Detects shopping/deal posts, which aren't news.
enum Promotion {
    private static let pattern = #"(?i)\b(deals?|sale|coupons?|promo codes?|discount|black friday|cyber monday|\d+% off|buy one|bogo)\b"#

    static func isPromotional(_ title: String) -> Bool {
        title.range(of: pattern, options: .regularExpression) != nil
    }

    /// Feed items that are really ads for the publisher's own shows (e.g. BBC iPlayer in BBC Top Stories).
    static func isAdLink(_ link: URL) -> Bool {
        link.path().hasPrefix("/iplayer/") || link.query()?.contains("at_medium=display_ad") == true
    }
}

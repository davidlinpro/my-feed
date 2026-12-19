import Foundation

public enum NewsCategory: String, CaseIterable, Identifiable, Sendable, Codable, CodingKeyRepresentable {
    case techCyber
    case ai
    case world

    public var id: String { rawValue }
}

/// A feed the app reads from.
public struct NewsSource: Hashable, Identifiable, Sendable {
    public let id: String
    /// Display name, e.g. "BBC".
    public let name: String
    public let url: URL
    public let category: NewsCategory
    /// Lower wins when several outlets report the same story (decides whose headline is shown).
    public let priority: Int
    /// Keep at most this many of the newest items (aggregator searches return up to 100).
    public let maxItems: Int

    public init(id: String, name: String, url: URL, category: NewsCategory, priority: Int, maxItems: Int = 30) {
        self.id = id
        self.name = name
        self.url = url
        self.category = category
        self.priority = priority
        self.maxItems = maxItems
    }
}

/// A single article from one source.
public struct Article: Hashable, Identifiable, Sendable, Codable {
    public let title: String
    public let link: URL
    public let sourceName: String
    public let sourcePriority: Int
    public let category: NewsCategory
    public let published: Date?
    public let summary: String

    public var id: String { URLCanonicalizer.key(for: link) }

    public init(title: String, link: URL, sourceName: String, sourcePriority: Int,
                category: NewsCategory, published: Date?, summary: String) {
        self.title = title
        self.link = link
        self.sourceName = sourceName
        self.sourcePriority = sourcePriority
        self.category = category
        self.published = published
        self.summary = summary
    }
}

/// One news event, possibly reported by several outlets.
public struct Story: Identifiable, Sendable, Equatable, Codable {
    /// The article whose headline is shown (from the highest-priority source).
    public let primary: Article
    /// The same story from other outlets.
    public let duplicates: [Article]

    public var id: String { primary.id }
    public var category: NewsCategory { primary.category }
    public var allArticles: [Article] { [primary] + duplicates }

    /// Distinct outlet names other than the primary's, for "Also: BBC, Reuters".
    public var alsoReportedBy: [String] {
        var seen: Set<String> = [primary.sourceName]
        return duplicates.compactMap { seen.insert($0.sourceName).inserted ? $0.sourceName : nil }
    }

    /// Newest publish time among all reports.
    public var latest: Date? { allArticles.compactMap(\.published).max() }

    /// Coverage-weighted freshness: more outlets = more important; decays over ~6 h.
    public func score(now: Date) -> Double {
        let outlets = Double(1 + alsoReportedBy.count)
        let hours = latest.map { max(0, now.timeIntervalSince($0)) / 3600 } ?? 24
        return outlets / (1 + hours / 6)
    }
}

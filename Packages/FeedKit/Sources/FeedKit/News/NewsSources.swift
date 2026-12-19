import Foundation

/// Which source list a build uses.
public enum SourceEdition: Sendable {
    /// Includes Reuters, AP and Cybernews, read through Google News (meant for personal use).
    case personal
    /// Only outlets with their own public feeds, for the App Store.
    case appStore
}

extension NewsSource {
    private static func googleNews(site: String) -> URL {
        var c = URLComponents(string: "https://news.google.com/rss/search")!
        c.queryItems = [
            URLQueryItem(name: "q", value: "when:1d site:\(site)"),
            URLQueryItem(name: "hl", value: "en-US"),
            URLQueryItem(name: "gl", value: "US"),
            URLQueryItem(name: "ceid", value: "US:en"),
        ]
        return c.url!
    }

    /// The source list for a build.
    public static func catalog(_ edition: SourceEdition) -> [NewsSource] {
        switch edition {
        case .personal: personal
        case .appStore: personal.filter { !$0.viaGoogleNews } + appStoreWorld
        }
    }

    /// The personal list, used when no edition is given.
    public static let defaults = catalog(.personal)

    /// True for sources read through a Google News search rather than the outlet's own feed.
    public var viaGoogleNews: Bool { url.host == "news.google.com" }

    /// World outlets that replace Reuters and AP in the App Store build.
    private static let appStoreWorld: [NewsSource] = [
        NewsSource(id: "guardian-world", name: "The Guardian",
                   url: URL(string: "https://www.theguardian.com/world/rss")!, category: .world, priority: 1),
        NewsSource(id: "aljazeera", name: "Al Jazeera",
                   url: URL(string: "https://www.aljazeera.com/xml/rss/all.xml")!, category: .world, priority: 2),
    ]

    /// The full list. Priority: lower number wins the headline when stories merge.
    private static let personal: [NewsSource] = [
        // Tech & Cyber
        NewsSource(id: "bleepingcomputer", name: "BleepingComputer",
                   url: URL(string: "https://www.bleepingcomputer.com/feed/")!, category: .techCyber, priority: 10),
        NewsSource(id: "thehackernews", name: "The Hacker News",
                   url: URL(string: "https://feeds.feedburner.com/TheHackersNews")!, category: .techCyber, priority: 12),
        // Cybernews blocks direct feed access, so read it through a Google News search.
        NewsSource(id: "cybernews", name: "Cybernews",
                   url: googleNews(site: "cybernews.com"), category: .techCyber, priority: 14, maxItems: 20),
        NewsSource(id: "verge", name: "The Verge",
                   url: URL(string: "https://www.theverge.com/rss/index.xml")!, category: .techCyber, priority: 20),
        NewsSource(id: "ars", name: "Ars Technica",
                   url: URL(string: "https://feeds.arstechnica.com/arstechnica/index")!, category: .techCyber, priority: 22),

        // AI
        NewsSource(id: "techcrunch-ai", name: "TechCrunch",
                   url: URL(string: "https://techcrunch.com/category/artificial-intelligence/feed/")!, category: .ai, priority: 30),
        NewsSource(id: "verge-ai", name: "The Verge",
                   url: URL(string: "https://www.theverge.com/rss/ai-artificial-intelligence/index.xml")!, category: .ai, priority: 31),
        NewsSource(id: "mittr-ai", name: "MIT Technology Review",
                   url: URL(string: "https://www.technologyreview.com/topic/artificial-intelligence/feed")!, category: .ai, priority: 32),

        // World
        NewsSource(id: "reuters", name: "Reuters",
                   url: googleNews(site: "reuters.com"), category: .world, priority: 1, maxItems: 30),
        NewsSource(id: "ap", name: "AP",
                   url: googleNews(site: "apnews.com"), category: .world, priority: 2, maxItems: 30),
        NewsSource(id: "bbc-world", name: "BBC",
                   url: URL(string: "https://feeds.bbci.co.uk/news/world/rss.xml")!, category: .world, priority: 3),
        NewsSource(id: "bbc-top", name: "BBC",
                   url: URL(string: "https://feeds.bbci.co.uk/news/rss.xml")!, category: .world, priority: 4),
        NewsSource(id: "npr", name: "NPR",
                   url: URL(string: "https://feeds.npr.org/1001/rss.xml")!, category: .world, priority: 5),
    ]
}

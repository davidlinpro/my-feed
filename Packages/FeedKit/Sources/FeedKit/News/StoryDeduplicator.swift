import Foundation

/// Merges articles about the same event into `Story` values.
///
/// Two articles are the same story when their canonical URLs match, or when their
/// headlines are similar enough after normalization (see `TitleSimilarity`).
public enum StoryDeduplicator {
    /// Articles further apart than this are never merged.
    public static let window: TimeInterval = 36 * 3600

    public static func stories(from articles: [Article]) -> [Story] {
        // Exact URL duplicates first (e.g. the same BBC link in "World" and "Top").
        var unique: [Article] = []
        var seen: Set<String> = []
        for article in articles.sorted(by: Self.preferred) where seen.insert(article.id).inserted {
            unique.append(article)
        }

        let tokens = unique.map { TitleSimilarity.tokens(for: $0.title, publisher: $0.sourceName) }
        let weights = TitleSimilarity.Weights(documents: tokens)
        var groups = UnionFind(count: unique.count)
        for i in unique.indices {
            for j in unique.indices where j > i {
                // An outlet doesn't run the same story twice; its separate articles stay separate.
                guard unique[i].sourceName != unique[j].sourceName,
                      withinWindow(unique[i], unique[j]),
                      weights.isSameStory(tokens[i], tokens[j]) else { continue }
                groups.union(i, j)
            }
        }

        var clusters: [Int: [Article]] = [:]
        for i in unique.indices { clusters[groups.find(i), default: []].append(unique[i]) }
        return clusters.values.map { members in
            // `unique` is already in preferred order, so the first member wins.
            Story(primary: members[0], duplicates: Array(members.dropFirst()))
        }
    }

    /// Highest-priority source first; ties go to the earlier report.
    static func preferred(_ a: Article, _ b: Article) -> Bool {
        if a.sourcePriority != b.sourcePriority { return a.sourcePriority < b.sourcePriority }
        return (a.published ?? .distantFuture) < (b.published ?? .distantFuture)
    }

    private static func withinWindow(_ a: Article, _ b: Article) -> Bool {
        guard let da = a.published, let db = b.published else { return true }
        return abs(da.timeIntervalSince(db)) <= window
    }
}

/// Headline normalization and comparison.
public enum TitleSimilarity {
    private static let stopwords: Set<String> = [
        "a", "an", "the", "and", "or", "but", "of", "to", "in", "on", "at", "for", "from", "by",
        "with", "as", "is", "are", "was", "were", "be", "been", "it", "its", "this", "that",
        "after", "over", "into", "about", "says", "say", "said", "new", "will", "has", "have",
        "had", "not", "no", "up", "out", "amid", "than", "how", "what", "why", "who", "can",
        "could", "would", "should", "his", "her", "their", "they", "he", "she", "we", "you",
        "more", "most", "just", "now", "report", "reports", "live", "update", "updates", "video",
        "watch", "breaking", "exclusive",
    ]

    /// Normalized, stemmed word set for a headline.
    public static func tokens(for title: String, publisher: String? = nil) -> Set<String> {
        var t = title
        // Drop a trailing " - Reuters" / " | BBC News" publisher suffix.
        if let range = t.range(of: #"\s+[-–—|]\s+[^-–—|]{2,40}$"#, options: .regularExpression) {
            let suffix = t[range].lowercased()
            if publisher.map({ suffix.contains($0.lowercased()) }) ?? true || suffix.contains("news") {
                t.removeSubrange(range)
            }
        }
        let folded = t.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .init(identifier: "en_US"))
            .replacingOccurrences(of: "['’]s\\b", with: "", options: .regularExpression)
        var words = folded.components(separatedBy: CharacterSet.alphanumerics.inverted)
        // "SMA1000" should also match "SMA 1000": add the letter and digit parts.
        for word in words where word.contains(where: \.isLetter) && word.contains(where: \.isNumber) {
            words +=
                word.replacingOccurrences(of: #"(?<=[a-z])(?=\d)|(?<=\d)(?=[a-z])"#, with: " ", options: .regularExpression)
                    .split(separator: " ").map(String.init)
        }
        return Set(words.compactMap { word -> String? in
            guard word.count > 1, !stopwords.contains(word) else { return nil }
            return stem(word)
        })
    }

    /// Very light stemming so "attacks"/"attack" and "hackers"/"hacker" match.
    static func stem(_ word: String) -> String {
        guard word.count > 4, word.allSatisfy(\.isLetter) else { return word }
        for suffix in ["ing", "ed", "es", "s"] where word.hasSuffix(suffix) && word.count - suffix.count >= 4 {
            return String(word.dropLast(suffix.count))
        }
        return word
    }

    /// Word weights for one batch of headlines: words that appear in many headlines
    /// ("breach", "attack", "trump") count less than distinctive ones ("sonicwall", "mangione").
    public struct Weights: Sendable {
        private let idf: [String: Double]
        private let defaultWeight: Double

        public init(documents: [Set<String>]) {
            var df: [String: Int] = [:]
            for doc in documents { for word in doc { df[word, default: 0] += 1 } }
            let n = Double(max(documents.count, 1))
            idf = df.mapValues { log(1 + n / Double($0)) }
            defaultWeight = log(1 + n)
        }

        public func weight(_ word: String) -> Double { idf[word] ?? defaultWeight }

        /// Weighted Jaccard similarity in 0...1.
        public func similarity(_ a: Set<String>, _ b: Set<String>) -> Double {
            let union = a.union(b).reduce(0) { $0 + weight($1) }
            guard union > 0 else { return 0 }
            return a.intersection(b).reduce(0) { $0 + weight($1) } / union
        }

        /// Same story when the weighted overlap is high and at least three words are shared.
        public func isSameStory(_ a: Set<String>, _ b: Set<String>) -> Bool {
            guard a.intersection(b).count >= 3 else { return false }
            return similarity(a, b) >= TitleSimilarity.threshold
        }
    }

    /// Tuned against real headlines in the test fixtures (see DedupeTests).
    public static let threshold = 0.3
}

/// URL normalization so the same article with different tracking parameters matches.
public enum URLCanonicalizer {
    private static let trackingPrefixes = ["utm_", "at_", "ref", "fbclid", "gclid", "mc_", "cmp", "ocid", "oc"]

    public static func key(for url: URL) -> String {
        guard var c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url.absoluteString }
        c.scheme = "https"
        c.host = c.host?.lowercased().replacingOccurrences(of: #"^(www|m|amp)\."#, with: "", options: .regularExpression)
        c.fragment = nil
        c.queryItems = c.queryItems?.filter { item in
            !trackingPrefixes.contains { item.name.lowercased().hasPrefix($0) }
        }
        if c.queryItems?.isEmpty == true { c.queryItems = nil }
        if c.path.count > 1, c.path.hasSuffix("/") { c.path.removeLast() }
        return c.string ?? url.absoluteString
    }
}

struct UnionFind {
    private var parent: [Int]
    init(count: Int) { parent = Array(0..<count) }
    mutating func find(_ x: Int) -> Int {
        var root = x
        while parent[root] != root { root = parent[root] }
        var node = x
        while parent[node] != root { (parent[node], node) = (root, parent[node]) }
        return root
    }
    mutating func union(_ a: Int, _ b: Int) { parent[find(a)] = find(b) }
}

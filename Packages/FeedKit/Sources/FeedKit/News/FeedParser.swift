import Foundation

/// One entry from an RSS 2.0 or Atom feed, before it is attached to a source.
public struct FeedItem: Sendable, Equatable {
    public var title: String
    public var link: URL?
    public var published: Date?
    /// Plain-text summary (HTML stripped, trimmed).
    public var summary: String
    /// Original publisher when the feed is an aggregator (Google News `<source>`).
    public var publisher: String?
}

/// Parses RSS 2.0 and Atom feeds with Foundation's `XMLParser` (no third-party dependencies).
public enum FeedParser {
    public static func parse(_ data: Data) throws -> [FeedItem] {
        let delegate = Delegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() else {
            throw parser.parserError ?? FeedError.unreadable
        }
        return delegate.items
    }

    private final class Delegate: NSObject, XMLParserDelegate {
        var items: [FeedItem] = []
        private var current: FeedItem?
        private var text = ""
        private var publishedRaw: String?
        private var updatedRaw: String?

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                    qualifiedName qName: String?, attributes: [String: String] = [:]) {
            text = ""
            switch name {
            case "item", "entry":
                current = FeedItem(title: "", link: nil, published: nil, summary: "", publisher: nil)
                publishedRaw = nil
                updatedRaw = nil
            case "link" where current != nil:
                // Atom: <link rel="alternate" href="..."/>. RSS links are element text.
                if let href = attributes["href"], ["alternate", nil].contains(attributes["rel"]),
                   current?.link == nil {
                    current?.link = URL(string: href)
                }
            default:
                break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            text += string
        }

        func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
            text += String(decoding: CDATABlock, as: UTF8.self)
        }

        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?,
                    qualifiedName qName: String?) {
            guard current != nil else { return }
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            switch name {
            case "title":
                current?.title = HTMLText.plain(value)
            case "link":
                if current?.link == nil, !value.isEmpty { current?.link = URL(string: value) }
            case "pubDate", "published", "dc:date":
                publishedRaw = value
            case "updated":
                updatedRaw = value
            case "description", "summary":
                if current?.summary.isEmpty == true { current?.summary = HTMLText.plain(value, limit: 400) }
            case "content:encoded", "content":
                if current?.summary.isEmpty == true { current?.summary = HTMLText.plain(value, limit: 400) }
            case "source":
                if !value.isEmpty { current?.publisher = value }
            case "item", "entry":
                if var item = current {
                    item.published = FeedDate.parse(publishedRaw ?? updatedRaw)
                    if !item.title.isEmpty { items.append(item) }
                }
                current = nil
            default:
                break
            }
            text = ""
        }
    }
}

public enum FeedError: Error, LocalizedError, Equatable {
    case unreadable
    case badResponse(status: Int)

    public var errorDescription: String? {
        switch self {
        case .unreadable: "The feed couldn't be read."
        case .badResponse(let status): "The feed request failed (HTTP \(status))."
        }
    }
}

/// Parses the date formats feeds use in practice (RFC 822 variants and ISO 8601).
enum FeedDate {
    private static let rfc822: [DateFormatter] = [
        "EEE, dd MMM yyyy HH:mm:ss zzz",
        "EEE, dd MMM yyyy HH:mm:ss Z",
        "EEE, d MMM yyyy HH:mm:ss zzz",
        "EEE, dd MMM yyyy HH:mm zzz",
        "dd MMM yyyy HH:mm:ss Z",
    ].map { format in
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = format
        return f
    }

    static func parse(_ raw: String?) -> Date? {
        guard let raw = raw?.trimmingCharacters(in: .whitespaces), !raw.isEmpty else { return nil }
        if let date = try? Date(raw, strategy: .iso8601) { return date }
        if let date = try? Date(raw, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return date }
        for formatter in rfc822 {
            if let date = formatter.date(from: raw) { return date }
        }
        return nil
    }
}

/// Turns HTML snippets into short plain text.
enum HTMLText {
    static func plain(_ html: String, limit: Int? = nil) -> String {
        var s = html.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        let entities = ["&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&#39;": "'",
                        "&apos;": "'", "&nbsp;": " ", "&#8217;": "’", "&#8216;": "‘",
                        "&#8220;": "“", "&#8221;": "”", "&#8211;": "–", "&#8212;": "—", "&#038;": "&"]
        for (entity, char) in entities { s = s.replacingOccurrences(of: entity, with: char) }
        s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        if let limit, s.count > limit {
            s = String(s.prefix(limit)).trimmingCharacters(in: .whitespaces) + "…"
        }
        return s
    }
}

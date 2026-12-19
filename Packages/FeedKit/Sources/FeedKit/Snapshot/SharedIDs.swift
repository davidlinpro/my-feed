import Foundation

/// Identifiers shared by the app and its widgets.
public enum SharedIDs {
    /// The App Group both the app and the widget extension can read and write.
    /// macOS uses a team-prefixed group (works without a provisioning-profile entry); iOS needs `group.`.
    #if os(macOS)
    public static let appGroup = "6D4Z65GR98.com.davidlinpro.MyFeed"
    #else
    public static let appGroup = "group.com.davidlinpro.MyFeed"
    #endif
    /// Widget kind for the main dashboard widget.
    public static let overviewWidget = "Overview"
}

/// `myfeed://` links used by widgets to open the app.
public enum DeepLink: Equatable, Sendable {
    case dashboard
    case article(URL)

    public static let scheme = "myfeed"

    public var url: URL {
        switch self {
        case .dashboard:
            return URL(string: "\(Self.scheme)://dashboard")!
        case .article(let target):
            var c = URLComponents()
            c.scheme = Self.scheme
            c.host = "article"
            c.queryItems = [URLQueryItem(name: "url", value: target.absoluteString)]
            return c.url!
        }
    }

    public init?(_ url: URL) {
        guard url.scheme == Self.scheme else { return nil }
        switch url.host {
        case "dashboard":
            self = .dashboard
        case "article":
            guard let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                    .queryItems?.first(where: { $0.name == "url" })?.value,
                  let target = URL(string: value),
                  target.scheme == "https" || target.scheme == "http"
            else { return nil }
            self = .article(target)
        default:
            return nil
        }
    }
}

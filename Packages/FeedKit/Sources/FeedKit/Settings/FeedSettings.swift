import Foundation

/// Everything the user can change in Settings. Saved as JSON; unknown or missing keys fall back
/// to defaults, so adding a setting later never wipes the others.
public struct FeedSettings: Codable, Equatable, Sendable {
    public var thresholds = AlertThresholds()
    public var hiddenSections: Set<FeedSection> = []
    /// Outlet names (as shown in the app, e.g. "BBC") whose feeds are not fetched.
    public var disabledSources: Set<String> = []
    /// Hide sports and entertainment stories from World news (AP and BBC Top Stories include them).
    public var hideSportsAndEntertainment = true
    public var refresh: RefreshInterval = .normal

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = FeedSettings()
        thresholds = (try? c.decodeIfPresent(AlertThresholds.self, forKey: .thresholds)) ?? d.thresholds
        hiddenSections = (try? c.decodeIfPresent(Set<FeedSection>.self, forKey: .hiddenSections)) ?? d.hiddenSections
        disabledSources = (try? c.decodeIfPresent(Set<String>.self, forKey: .disabledSources)) ?? d.disabledSources
        hideSportsAndEntertainment = (try? c.decodeIfPresent(Bool.self, forKey: .hideSportsAndEntertainment)) ?? d.hideSportsAndEntertainment
        refresh = (try? c.decodeIfPresent(RefreshInterval.self, forKey: .refresh)) ?? d.refresh
    }

    /// The feeds to fetch, given the disabled outlets.
    public func enabledSources(from all: [NewsSource] = NewsSource.defaults) -> [NewsSource] {
        all.filter { !disabledSources.contains($0.name) }
    }
}

/// How often news is refreshed. Markets and alerts follow, within sensible limits.
public enum RefreshInterval: Int, Codable, CaseIterable, Identifiable, Sendable {
    case frequent = 5
    case normal = 15
    case relaxed = 30
    case hourly = 60

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .frequent: "Every 5 minutes"
        case .normal: "Every 15 minutes"
        case .relaxed: "Every 30 minutes"
        case .hourly: "Every hour"
        }
    }

    public var news: Duration { .seconds(rawValue * 60) }
    /// Prices move faster than headlines: a third of the news interval, at least 5 minutes.
    public var markets: Duration { .seconds(max(5, rawValue / 3) * 60) }
    /// Safety alerts never wait more than 10 minutes.
    public var alerts: Duration { .seconds(min(10, rawValue) * 60) }
}

extension AlertThresholds {
    /// Custom decoding so a missing field (from an older version) keeps its default.
    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func value<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        nearbyRadiusMiles = value(.nearbyRadiusMiles, nearbyRadiusMiles)
        nearbyShowMagnitude = value(.nearbyShowMagnitude, nearbyShowMagnitude)
        nearbyNotifyMagnitude = value(.nearbyNotifyMagnitude, nearbyNotifyMagnitude)
        globalShowMagnitude = value(.globalShowMagnitude, globalShowMagnitude)
        globalNotifyMagnitude = value(.globalNotifyMagnitude, globalNotifyMagnitude)
        weatherNotifySeverity = value(.weatherNotifySeverity, weatherNotifySeverity)
    }

    enum CodingKeys: String, CodingKey {
        case nearbyRadiusMiles, nearbyShowMagnitude, nearbyNotifyMagnitude
        case globalShowMagnitude, globalNotifyMagnitude, weatherNotifySeverity
    }
}

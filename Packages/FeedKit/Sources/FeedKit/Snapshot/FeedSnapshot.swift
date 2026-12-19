import Foundation

/// Everything on the dashboard, saved to disk after each refresh. The app reads it at launch
/// (so it shows something instantly) and the widgets read it to draw themselves.
public struct FeedSnapshot: Codable, Sendable, Equatable {
    /// Bump when the format changes incompatibly; older files are then ignored.
    public static let formatVersion = 1

    public var formatVersion = Self.formatVersion
    public var quotes: [Quote] = []
    public var marketsUpdated: Date?
    public var stories: [NewsCategory: [Story]] = [:]
    public var newsUpdated: Date?
    public var alertPlace: UserPlace?
    public var nearbyAlerts: [HazardAlert] = []
    public var globalAlerts: [HazardAlert] = []
    public var alertsUpdated: Date?
    /// The AI briefing's one-line headline, when there is a key and a briefing.
    public var briefingHeadline: String?

    public init() {}

    /// The newest of the section update times.
    public var updated: Date? { [marketsUpdated, newsUpdated, alertsUpdated].compactMap { $0 }.max() }

    public func quote(_ instrument: MarketInstrument) -> Quote? {
        quotes.first { $0.instrument == instrument }
    }

    /// The most important stories across all categories, best first (for widgets).
    public func topStories(_ limit: Int, now: Date = .now) -> [Story] {
        let all = stories.values.flatMap { $0 }
        return Array(all.sorted { $0.score(now: now) > $1.score(now: now) }.prefix(limit))
    }

    /// The single alert most worth showing: something serious nearby, else the worst global one.
    public var headlineAlert: HazardAlert? {
        if let near = nearbyAlerts.max(by: { $0.severity < $1.severity }), near.severity >= .severe { return near }
        return globalAlerts.first ?? nearbyAlerts.first
    }

    public var hasSeriousNearby: Bool { nearbyAlerts.contains { $0.severity >= .severe } }

    /// A copy trimmed to what's worth keeping (smaller file, faster widget loads).
    public func trimmed(storiesPerCategory: Int = 20, alerts: Int = 20) -> FeedSnapshot {
        var copy = self
        copy.stories = stories.mapValues { Array($0.prefix(storiesPerCategory)) }
        copy.nearbyAlerts = Array(nearbyAlerts.prefix(alerts))
        copy.globalAlerts = Array(globalAlerts.prefix(alerts))
        return copy
    }
}

/// Reads and writes the snapshot file atomically.
public struct SnapshotFile: Sendable {
    public let url: URL

    public init(url: URL) { self.url = url }

    /// The shared App Group file, or the app's own Application Support folder if the
    /// App Group isn't available (e.g. an unsigned build).
    public static func shared(appGroup: String) -> SnapshotFile {
        let fm = FileManager.default
        let dir = fm.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            ?? fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return SnapshotFile(url: dir.appending(path: "snapshot.json"))
    }

    public func load() -> FeedSnapshot? {
        guard let data = try? Data(contentsOf: url),
              let snapshot = try? Self.decoder.decode(FeedSnapshot.self, from: data),
              snapshot.formatVersion == FeedSnapshot.formatVersion
        else { return nil }
        return snapshot
    }

    public func save(_ snapshot: FeedSnapshot) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encoder.encode(snapshot.trimmed()).write(to: url, options: .atomic)
    }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }()
}

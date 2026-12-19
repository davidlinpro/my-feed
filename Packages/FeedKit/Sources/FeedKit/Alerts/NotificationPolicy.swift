import Foundation

/// Decides which alerts deserve a push notification, and never repeats one.
public struct NotificationPolicy: Sendable {
    public var thresholds: AlertThresholds

    public init(thresholds: AlertThresholds = AlertThresholds()) {
        self.thresholds = thresholds
    }

    /// Alerts worth notifying about, ignoring ones already notified and ones older than `maxAge`.
    public func alertsToNotify(_ result: AlertService.Result, alreadyNotified: Set<String>,
                               now: Date = .now, maxAge: TimeInterval = 6 * 3600) -> [HazardAlert] {
        let nearby = result.nearby.filter { alert in
            switch alert.kind {
            case .earthquake: (alert.magnitude ?? 0) >= thresholds.nearbyNotifyMagnitude
            default: alert.severity >= thresholds.weatherNotifySeverity
            }
        }
        let global = result.global.filter { alert in
            switch alert.kind {
            case .earthquake: (alert.magnitude ?? 0) >= thresholds.globalNotifyMagnitude
            default: alert.severity >= .extreme // GDACS Red only.
            }
        }
        return (nearby + global).filter { alert in
            !alreadyNotified.contains(alert.id)
                && (alert.expires.map { $0 > now } ?? (now.timeIntervalSince(alert.time) <= maxAge))
        }
    }
}

/// Remembers which alert IDs were already notified (persisted by the caller).
public struct NotifiedLedger: Codable, Sendable, Equatable {
    public private(set) var entries: [String: Date] = [:]

    public init() {}

    public var ids: Set<String> { Set(entries.keys) }

    public mutating func record(_ ids: [String], at date: Date = .now) {
        for id in ids { entries[id] = date }
    }

    /// Drops entries older than a week so the ledger stays small.
    public mutating func prune(now: Date = .now, keep: TimeInterval = 7 * 24 * 3600) {
        entries = entries.filter { now.timeIntervalSince($0.value) <= keep }
    }
}

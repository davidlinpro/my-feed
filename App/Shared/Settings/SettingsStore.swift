import Foundation
import Observation
import FeedKit

/// The user's settings, saved to UserDefaults whenever they change.
@MainActor
@Observable
final class SettingsStore {
    var value: FeedSettings {
        didSet {
            guard value != oldValue else { return }
            if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: Self.key) }
            onChange?(oldValue, value)
        }
    }

    /// Called after every change with the old and new settings.
    @ObservationIgnored var onChange: ((FeedSettings, FeedSettings) -> Void)?

    private let defaults: UserDefaults
    private static let key = "settings.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        value = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(FeedSettings.self, from: $0) }
            ?? FeedSettings()
    }

    /// Outlet names in the order the app lists them (one entry per outlet, e.g. one "BBC").
    static var outletNames: [(name: String, category: NewsCategory)] {
        var seen = Set<String>()
        return NewsSource.defaults.compactMap { seen.insert($0.name).inserted ? ($0.name, $0.category) : nil }
    }
}

import Foundation
import Observation
import FeedKit

/// Holds the latest hazard alerts for the UI and triggers notifications.
@MainActor
@Observable
final class AlertStore {
    private(set) var result: AlertService.Result?
    private(set) var isLoading = false
    private(set) var lastUpdated: Date?

    var thresholds = AlertThresholds()

    private let service: AlertService
    private let notifier: AlertNotifier

    init(service: AlertService = AlertService(), notifier: AlertNotifier = AlertNotifier()) {
        self.service = service
        self.notifier = notifier
    }

    var nearby: [HazardAlert] { result?.nearby ?? [] }
    /// The location the current results were computed for.
    var resultPlace: UserPlace? { result?.place }
    var global: [HazardAlert] { result?.global ?? [] }
    var failedSources: [String] { result?.failedSources ?? [] }
    /// True when something serious is happening near the user (drives the menu bar icon).
    var hasSeriousNearby: Bool { nearby.contains { $0.severity >= .severe } }

    @ObservationIgnored private var requestedPlace: UserPlace?
    @ObservationIgnored private var needsRefresh = false

    /// Shows saved data from the last run until the first refresh finishes. Never notifies.
    func restore(_ saved: AlertService.Result, updated: Date?) {
        guard result == nil else { return }
        result = saved
        lastUpdated = updated
    }

    /// Fetches alerts for `place`. If a refresh is already running, the newest request
    /// runs right after it, so a location change is never lost.
    func refresh(place: UserPlace?) async {
        requestedPlace = place
        needsRefresh = true
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        while needsRefresh {
            needsRefresh = false
            let place = requestedPlace
            let new = await service.fetch(place: place, thresholds: thresholds)
            // Keep the previous result if the global sources both failed and nothing came back.
            let allFailed = new.failedSources.contains("USGS") && new.failedSources.contains("GDACS")
                && new.nearby.isEmpty && new.global.isEmpty
            if allFailed, result?.place == place { continue }
            result = new
            lastUpdated = .now
            await notifier.notify(about: new, policy: NotificationPolicy(thresholds: thresholds))
        }
    }
}

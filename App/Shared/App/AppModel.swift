import Foundation
import Observation
import FeedKit

/// Owns every store and runs the refresh loops for the whole app lifetime
/// (so the Mac menu bar app keeps checking for alerts even when the panel is closed).
@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    let markets = MarketStore()
    let news = NewsStore()
    let alerts = AlertStore()
    let location = LocationService()
    let connectivity = ConnectivityMonitor()
    let notifications = NotificationRouter()

    /// True while any section is fetching.
    var isRefreshing: Bool { markets.isLoading || news.isLoading || alerts.isLoading }

    /// The most recent successful update of any section (shown in the header).
    var lastUpdated: Date? {
        [markets.lastUpdated, news.lastUpdated, alerts.lastUpdated].compactMap { $0 }.max()
    }

    private var started = false

    private init() {
        location.onChange = { [weak self] place in
            guard let self else { return }
            Task { await self.alerts.refresh(place: place) }
        }
    }

    /// Starts the refresh loops once. Safe to call repeatedly.
    func start() {
        guard !started else { return }
        started = true
        notifications.activate()
        Task { await markets.refreshPeriodically() }
        Task { await news.refreshPeriodically() }
        Task { await alertsLoop() }
        Task { await location.refreshIfAutomatic() }
    }

    func refreshAll() async {
        async let m: Void = markets.refresh()
        async let n: Void = news.refresh()
        async let a: Void = alerts.refresh(place: location.place)
        _ = await (m, n, a)
    }

    /// Used by iOS background refresh: alerts matter most when the app isn't open.
    func backgroundRefresh() async {
        await alerts.refresh(place: location.place)
    }

    private func alertsLoop(every interval: Duration = .seconds(600)) async {
        while !Task.isCancelled {
            await alerts.refresh(place: location.place)
            try? await Task.sleep(for: interval)
        }
    }
}

import Foundation
import Observation
import FeedKit
#if os(macOS)
import WidgetKit
#endif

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
    let briefing = BriefingStore()
    let settings = SettingsStore()
    let connectivity = ConnectivityMonitor()
    let notifications = NotificationRouter()

    /// True while any section is fetching.
    var isRefreshing: Bool { markets.isLoading || news.isLoading || alerts.isLoading }

    /// The most recent successful update of any section (shown in the header).
    var lastUpdated: Date? {
        [markets.lastUpdated, news.lastUpdated, alerts.lastUpdated].compactMap { $0 }.max()
    }

    private var started = false

    @ObservationIgnored private let snapshotFile = SnapshotFile.shared(appGroup: SharedIDs.appGroup)
    @ObservationIgnored private var savedSnapshot: FeedSnapshot?
    @ObservationIgnored private var lastWidgetReload = Date.distantPast

    private init() {
        apply(settings.value)
        settings.onChange = { [weak self] old, new in self?.settingsChanged(from: old, to: new) }
        restoreSnapshot()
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
        Task { await repeating(every: { [unowned self] in settings.value.refresh.markets }) { [unowned self] in await markets.refresh() } }
        Task { await repeating(every: { [unowned self] in settings.value.refresh.news }) { [unowned self] in await news.refresh() } }
        Task { await repeating(every: { [unowned self] in settings.value.refresh.alerts }) { [unowned self] in await alerts.refresh(place: location.place) } }
        Task { await location.refreshIfAutomatic() }
        Task { await briefingLoop() }
        Task { await snapshotLoop() }
    }

    // MARK: Snapshot (instant launch + widgets)

    /// What's on screen right now, in the shared on-disk format.
    var currentSnapshot: FeedSnapshot {
        var s = FeedSnapshot()
        s.quotes = markets.quotes
        s.marketsUpdated = markets.lastUpdated
        s.stories = news.stories
        s.newsUpdated = news.lastUpdated
        s.alertPlace = alerts.resultPlace
        s.nearbyAlerts = alerts.nearby
        s.globalAlerts = alerts.global
        s.alertsUpdated = alerts.lastUpdated
        s.briefingHeadline = briefing.hasKey ? briefing.briefing?.headline : nil
        return s
    }

    /// Fills the stores from the last saved snapshot so the dashboard isn't empty at launch.
    private func restoreSnapshot() {
        guard let s = snapshotFile.load() else { return }
        savedSnapshot = s
        markets.restore(quotes: s.quotes, updated: s.marketsUpdated)
        news.restore(stories: s.stories, updated: s.newsUpdated)
        // Saved alerts are only valid for the place they were computed for.
        if s.alertPlace == location.place {
            alerts.restore(.init(place: s.alertPlace, nearby: s.nearbyAlerts, global: s.globalAlerts),
                           updated: s.alertsUpdated)
        }
    }

    /// Saves the snapshot if anything changed, and tells the widgets.
    func saveSnapshot() {
        let s = currentSnapshot
        guard s != savedSnapshot, s.updated != nil else { return }
        do {
            try snapshotFile.save(s)
            let alertsChanged = s.nearbyAlerts != savedSnapshot?.nearbyAlerts || s.globalAlerts != savedSnapshot?.globalAlerts
            savedSnapshot = s
            #if DEBUG
            print("SNAPSHOT saved \(snapshotFile.url.path)"); fflush(stdout)
            #endif
            #if os(macOS)
            // Desktop widgets (Mac only): markets at most every 5 minutes, alerts right away.
            if alertsChanged || Date.now.timeIntervalSince(lastWidgetReload) >= 300 {
                WidgetCenter.shared.reloadAllTimelines()
                lastWidgetReload = .now
            }
            #else
            _ = alertsChanged
            #endif
        } catch {
            print("Couldn't save snapshot: \(error)")
        }
    }

    private func snapshotLoop() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(20))
            saveSnapshot()
        }
    }

    /// The briefing's inputs, from what the other stores already fetched.
    var briefingInput: BriefingInput {
        let alertsCurrent = alerts.resultPlace == location.place
        return BriefingInput(date: .now, placeName: location.place?.name, quotes: markets.quotes,
                             nearbyAlerts: alertsCurrent ? alerts.nearby : [],
                             globalAlerts: alerts.global, stories: news.stories)
    }

    /// Regenerate on request (ignores the 2-hour limit), or only when there's none yet.
    func regenerateBriefing(onlyIfMissing: Bool = false) async {
        if onlyIfMissing, briefing.briefing != nil { return }
        await briefing.generate(briefingInput)
    }

    /// Checks every 10 minutes whether the briefing needs rewriting. Waits for the first data first.
    private func briefingLoop() async {
        while !Task.isCancelled {
            if news.hasLoaded, markets.lastUpdated != nil, alerts.lastUpdated != nil {
                await briefing.refreshIfNeeded(briefingInput)
                try? await Task.sleep(for: .seconds(600))
            } else {
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    func refreshAll() async {
        async let m: Void = markets.refresh()
        async let n: Void = news.refresh()
        async let a: Void = alerts.refresh(place: location.place)
        _ = await (m, n, a)
        await briefing.refreshIfNeeded(briefingInput)
        saveSnapshot()
    }

    /// Used by iOS background refresh: alerts matter most when the app isn't open.
    func backgroundRefresh() async {
        async let m: Void = markets.refresh()
        async let a: Void = alerts.refresh(place: location.place)
        _ = await (m, a)
        saveSnapshot()
    }

    /// Runs `work`, then waits `every()` before running it again. The interval is re-read while
    /// waiting, so changing it in Settings takes effect without a restart.
    private func repeating(every interval: @escaping @MainActor () -> Duration,
                           _ work: @escaping @MainActor () async -> Void) async {
        while !Task.isCancelled {
            await work()
            let started = ContinuousClock.now
            while !Task.isCancelled, ContinuousClock.now - started < interval() {
                try? await Task.sleep(for: .seconds(15))
            }
        }
    }

    // MARK: Settings

    private func apply(_ s: FeedSettings) {
        news.settings = s
        news.setSources(s.enabledSources(from: AppEdition.sources))
        alerts.thresholds = s.thresholds
    }

    private func settingsChanged(from old: FeedSettings, to new: FeedSettings) {
        apply(new)
        if old.disabledSources != new.disabledSources { Task { await news.refresh() } }
        if old.thresholds != new.thresholds { Task { await alerts.refresh(place: location.place) } }
        saveSnapshot()
    }
}

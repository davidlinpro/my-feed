import SwiftUI
import WidgetKit
import FeedKit

@main
struct MyFeedWidgets: WidgetBundle {
    var body: some Widget {
        OverviewWidget()
    }
}

struct FeedEntry: TimelineEntry {
    let date: Date
    let snapshot: FeedSnapshot?
}

struct OverviewWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: SharedIDs.overviewWidget, provider: FeedProvider()) { entry in
            FamilyReader(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("My Feed")
        .description("Markets, alerts near you and the top headlines.")
        .supportedFamilies(Self.families)
    }

    static var families: [WidgetFamily] {
        #if os(iOS)
        [.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline, .accessoryCircular]
        #else
        [.systemSmall, .systemMedium, .systemLarge]
        #endif
    }
}

private struct FamilyReader: View {
    @Environment(\.widgetFamily) private var family
    let entry: FeedEntry
    var body: some View {
        FeedWidgetView(snapshot: entry.snapshot, family: family, now: entry.date)
    }
}

/// Reads the snapshot the app saved. If market prices are stale (the app hasn't run lately),
/// fetches fresh quotes so the numbers stay current; everything else comes from the app.
struct FeedProvider: TimelineProvider {
    private let file = SnapshotFile.shared(appGroup: SharedIDs.appGroup)

    func placeholder(in context: Context) -> FeedEntry {
        FeedEntry(date: .now, snapshot: Self.placeholderSnapshot)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (FeedEntry) -> Void) {
        let saved = file.load()
        completion(FeedEntry(date: .now, snapshot: context.isPreview && saved == nil ? Self.placeholderSnapshot : saved))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<FeedEntry>) -> Void) {
        let file = self.file
        Task {
            var snapshot = file.load()
            let marketsAge = snapshot?.marketsUpdated.map { Date.now.timeIntervalSince($0) } ?? .infinity
            if marketsAge > 20 * 60 {
                let result = await YahooMarketProvider().quotes(for: MarketInstrument.defaults)
                if !result.quotes.isEmpty {
                    if snapshot == nil { snapshot = FeedSnapshot() }
                    snapshot?.quotes = result.quotes
                    snapshot?.marketsUpdated = .now
                }
            }
            let entry = FeedEntry(date: .now, snapshot: snapshot)
            completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(15 * 60))))
        }
    }

    /// Shown in the widget gallery before any real data exists.
    static var placeholderSnapshot: FeedSnapshot {
        var s = FeedSnapshot()
        let now = Date.now
        s.quotes = [(MarketInstrument.sp500, 7301.33, 7196.60), (.nasdaq, 24888.18, 24420.18),
                    (.gold, 3677.90, 3734.60), (.silver, 43.14, 43.72)].map {
            Quote(instrument: $0.0, price: $0.1, previousClose: $0.2, currency: "USD", asOf: now, state: .closed, points: [])
        }
        s.marketsUpdated = now
        return s
    }
}

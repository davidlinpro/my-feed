import SwiftUI
import WidgetKit
import FeedKit

/// Draws the My Top Feed desktop widget (macOS) for any size.
struct FeedWidgetView: View {
    let snapshot: FeedSnapshot?
    let family: WidgetFamily
    let now: Date

    var body: some View {
        Group {
            if let snapshot, snapshot.updated != nil {
                content(snapshot)
            } else {
                emptyState
            }
        }
        .widgetURL(DeepLink.dashboard.url)
    }

    @ViewBuilder
    private func content(_ s: FeedSnapshot) -> some View {
        switch family {
        case .systemSmall: SmallView(s: s, now: now)
        case .systemMedium: MediumView(s: s, now: now)
        case .systemLarge, .systemExtraLarge: LargeView(s: s, now: now)
        default: SmallView(s: s, now: now)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "newspaper").font(.title2)
            Text("Open My Top Feed to load today's news").font(.caption).multilineTextAlignment(.center)
        }
        .foregroundStyle(.secondary)
    }
}

// MARK: - Pieces

/// "S&P 500  ▲ 1.46%"
private struct QuoteRow: View {
    let quote: Quote
    var showPrice = false

    var body: some View {
        HStack(spacing: 4) {
            Text(quote.instrument.name).font(.caption).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 2)
            if showPrice {
                Text(quote.price.formatted(.number.precision(.fractionLength(quote.instrument.isIndex ? 0 : 2))))
                    .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            ChangeText(quote: quote).font(.caption.weight(.semibold))
                .lineLimit(1).fixedSize()
        }
    }
}

private struct ChangeText: View {
    let quote: Quote
    var body: some View {
        Text("\(quote.isUp ? "▲" : "▼") \(abs(quote.changePercent).formatted(.number.precision(.fractionLength(2))))%")
            .monospacedDigit()
            .foregroundStyle(quote.isUp ? .green : .red)
    }
}

private struct AlertLine: View {
    let alert: HazardAlert
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: alert.kind.symbol)
                .foregroundStyle(alert.severity >= .severe ? .red : .orange)
            VStack(alignment: .leading, spacing: 0) {
                Text(alert.title).font(.caption.weight(.semibold)).lineLimit(1)
                Text(subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }

    private var subtitle: String {
        var parts = [alert.detail]
        if let miles = alert.distanceMiles { parts.append("\(Int(miles.rounded()).formatted()) mi") }
        parts.append(alert.time.formatted(.relative(presentation: .named, unitsStyle: .abbreviated)))
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

private struct StoryLine: View {
    let story: Story
    var lines = 2
    var body: some View {
        Link(destination: link) {
            VStack(alignment: .leading, spacing: 1) {
                Text(story.primary.title).font(.caption).lineLimit(lines)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                Text(source).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .tint(.primary)
    }

    private var source: String {
        let extra = story.alsoReportedBy.count
        return story.primary.sourceName + (extra > 0 ? " +\(extra)" : "")
    }

    /// macOS opens web links from widgets directly in the browser.
    private var link: URL { story.primary.link }
}

private struct Header: View {
    let s: FeedSnapshot
    let now: Date
    var showTime = true
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: s.hasSeriousNearby ? "exclamationmark.triangle.fill" : "newspaper")
                .foregroundStyle(s.hasSeriousNearby ? .red : .accentColor)
            Text("My Top Feed").font(.caption.weight(.bold))
            Spacer()
            if showTime, let updated = s.updated {
                Text(updated, style: .time).font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Sizes

private struct SmallView: View {
    let s: FeedSnapshot
    let now: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Header(s: s, now: now, showTime: false)
            ForEach(s.quotes) { QuoteRow(quote: $0) }
            Spacer(minLength: 0)
            if let alert = s.headlineAlert {
                HStack(spacing: 3) {
                    Image(systemName: alert.kind.symbol).foregroundStyle(alert.severity >= .severe ? .red : .orange)
                    Text(alert.title).lineLimit(1)
                }
                .font(.caption2)
            }
        }
    }
}

private struct MediumView: View {
    let s: FeedSnapshot
    let now: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Header(s: s, now: now)
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(s.quotes) { QuoteRow(quote: $0) }
                }
                .frame(width: 118)
                VStack(alignment: .leading, spacing: 5) {
                    if let alert = s.headlineAlert { AlertLine(alert: alert) }
                    ForEach(s.topStories(s.headlineAlert == nil ? 3 : 2, now: now)) { StoryLine(story: $0, lines: 1) }
                }
            }
            Spacer(minLength: 0)
        }
    }
}

private struct LargeView: View {
    let s: FeedSnapshot
    let now: Date
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Header(s: s, now: now)
            if let headline = s.briefingHeadline {
                Label { Text(headline).font(.subheadline.weight(.semibold)).lineLimit(3) }
                    icon: { Image(systemName: "sparkles").foregroundStyle(.purple) }
            }
            if let alert = s.headlineAlert { AlertLine(alert: alert) }
            Grid(horizontalSpacing: 14, verticalSpacing: 4) {
                ForEach(Array(stride(from: 0, to: s.quotes.count, by: 2)), id: \.self) { i in
                    GridRow {
                        QuoteRow(quote: s.quotes[i], showPrice: true)
                        if i + 1 < s.quotes.count { QuoteRow(quote: s.quotes[i + 1], showPrice: true) }
                    }
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                ForEach(s.topStories(s.briefingHeadline == nil ? 5 : 4, now: now)) { StoryLine(story: $0) }
            }
            Spacer(minLength: 0)
        }
    }
}

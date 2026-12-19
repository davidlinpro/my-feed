import SwiftUI
import Charts
import FeedKit

/// One instrument: name, price, change and an intraday sparkline.
struct MarketCard: View {
    let quote: Quote

    private var trendColor: Color { quote.isUp ? .green : .red }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(quote.instrument.name)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if quote.state == .open {
                    Circle().fill(.green).frame(width: 6, height: 6)
                } else {
                    Text("Closed")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Text(formattedPrice)
                .font(.title3.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(formattedChange)
                .font(.caption.weight(.medium).monospacedDigit())
                .foregroundStyle(trendColor)

            Sparkline(points: quote.points, baseline: quote.previousClose, color: trendColor)
                .frame(height: 32)
        }
        .padding(10)
        .background(.quaternary, in: .rect(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(quote.instrument.name)
        .accessibilityValue(spokenValue)
    }

    /// "6,123.45, up 0.52 percent, 31.20 points. Market closed."
    private var spokenValue: String {
        let direction = quote.isUp ? "up" : "down"
        let pct = abs(quote.changePercent).formatted(.number.precision(.fractionLength(2)))
        let change = Swift.abs(quote.change).formatted(.number.precision(.fractionLength(2)))
        let unit = quote.instrument.isIndex ? "points" : quote.currency
        let state = quote.state == .open ? "Market open" : "Market closed"
        return "\(formattedPrice), \(direction) \(pct) percent, \(change) \(unit). \(state)."
    }

    private var formattedPrice: String {
        if quote.instrument.isIndex {
            quote.price.formatted(.number.precision(.fractionLength(2)))
        } else {
            quote.price.formatted(.currency(code: quote.currency))
        }
    }

    private var formattedChange: String {
        let arrow = quote.isUp ? "▲" : "▼"
        let pct = abs(quote.changePercent).formatted(.number.precision(.fractionLength(2)))
        let abs = Swift.abs(quote.change).formatted(.number.precision(.fractionLength(2)))
        return "\(arrow) \(pct)%  (\(abs))"
    }
}

/// A minimal line chart with a dashed line at the previous close.
struct Sparkline: View {
    let points: [Quote.Point]
    let baseline: Double
    let color: Color

    var body: some View {
        if points.count < 2 {
            Color.clear
        } else {
            let prices = points.map(\.price) + [baseline]
            let lo = prices.min()!, hi = prices.max()!
            let pad = max((hi - lo) * 0.1, 0.0001)
            Chart {
                RuleMark(y: .value("Previous close", baseline))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .foregroundStyle(.secondary.opacity(0.6))
                ForEach(points, id: \.date) { point in
                    LineMark(x: .value("Time", point.date), y: .value("Price", point.price))
                        .interpolationMethod(.monotone)
                        .foregroundStyle(color)
                }
            }
            .chartYScale(domain: (lo - pad)...(hi + pad))
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .accessibilityHidden(true)
        }
    }
}

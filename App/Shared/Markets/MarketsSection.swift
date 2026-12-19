import SwiftUI
import FeedKit

/// The Markets grid, including loading, error and partial-failure states.
struct MarketsSection: View {
    let store: MarketStore
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Two cards per row, or one when the user picks a very large text size.
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        if store.quotes.isEmpty {
            if let message = store.errorMessage {
                VStack(alignment: .leading, spacing: 6) {
                    Label(message, systemImage: "wifi.exclamationmark")
                        .foregroundStyle(.secondary)
                    Button("Try Again") { Task { await store.refresh() } }
                }
            } else {
                HStack { Spacer(); ProgressView(); Spacer() }
                    .padding(.vertical, 20)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(store.quotes) { MarketCard(quote: $0) }
                }
                if !store.failedInstruments.isEmpty {
                    Text("Couldn't load: \(store.failedInstruments.map(\.name).joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                if let updated = store.lastUpdated {
                    Text("Updated \(updated.formatted(date: .omitted, time: .shortened)) · Prices may be delayed. Not financial advice.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

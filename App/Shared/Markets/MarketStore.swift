import Foundation
import Observation
import FeedKit

/// Holds the latest market quotes for the UI and refreshes them.
@MainActor
@Observable
final class MarketStore {
    private(set) var quotes: [Quote] = []
    private(set) var failedInstruments: [MarketInstrument] = []
    private(set) var isLoading = false
    private(set) var lastUpdated: Date?
    /// Set when nothing could be loaded at all.
    private(set) var errorMessage: String?

    private let provider: any MarketProvider
    private let instruments: [MarketInstrument]

    init(provider: any MarketProvider = YahooMarketProvider(),
         instruments: [MarketInstrument] = MarketInstrument.defaults) {
        self.provider = provider
        self.instruments = instruments
    }

    /// Shows saved data from the last run until the first refresh finishes.
    func restore(quotes: [Quote], updated: Date?) {
        guard self.quotes.isEmpty else { return }
        self.quotes = quotes
        lastUpdated = updated
    }

    func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let result = await provider.quotes(for: instruments)
        if result.quotes.isEmpty, let firstError = result.failures.values.first {
            // Keep showing the last good data if we have it.
            errorMessage = quotes.isEmpty ? firstError.localizedDescription : nil
            return
        }
        quotes = result.quotes
        failedInstruments = instruments.filter { result.failures[$0] != nil }
        errorMessage = nil
        lastUpdated = .now
    }

    /// Refreshes now, then every `interval` until the calling task is cancelled.
    func refreshPeriodically(every interval: Duration = .seconds(300)) async {
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: interval)
        }
    }
}

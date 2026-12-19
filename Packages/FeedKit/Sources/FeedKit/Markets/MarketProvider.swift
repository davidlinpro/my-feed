import Foundation

/// A source of market quotes. Implementations can be swapped (e.g. for a licensed
/// provider before App Store release) without touching the UI.
public protocol MarketProvider: Sendable {
    func quote(for instrument: MarketInstrument) async throws -> Quote
}

extension MarketProvider {
    /// Fetches all instruments in parallel. Instruments that fail are returned in `failures`
    /// so one bad symbol doesn't blank the whole section.
    public func quotes(for instruments: [MarketInstrument]) async -> (quotes: [Quote], failures: [MarketInstrument: Error]) {
        await withTaskGroup(of: (MarketInstrument, Result<Quote, Error>).self) { group in
            for instrument in instruments {
                group.addTask {
                    do { return (instrument, .success(try await quote(for: instrument))) }
                    catch { return (instrument, .failure(error)) }
                }
            }
            var byID: [String: Quote] = [:]
            var failures: [MarketInstrument: Error] = [:]
            for await (instrument, result) in group {
                switch result {
                case .success(let q): byID[instrument.id] = q
                case .failure(let e): failures[instrument] = e
                }
            }
            // Keep the caller's order.
            return (instruments.compactMap { byID[$0.id] }, failures)
        }
    }
}

public enum MarketError: Error, LocalizedError, Equatable {
    case badResponse(status: Int)
    case providerError(String)
    case missingData

    public var errorDescription: String? {
        switch self {
        case .badResponse(let status): "Market data request failed (HTTP \(status))."
        case .providerError(let message): message
        case .missingData: "Market data was incomplete."
        }
    }
}

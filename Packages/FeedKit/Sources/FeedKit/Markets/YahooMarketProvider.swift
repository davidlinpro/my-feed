import Foundation

/// Market quotes from Yahoo Finance's chart endpoint.
///
/// - Important: This is an unofficial API. Fine for development and personal use;
///   replace with a licensed provider before App Store release (see Plan.md → Risks).
public struct YahooMarketProvider: MarketProvider {
    private let session: URLSession
    private let now: @Sendable () -> Date

    public init(session: URLSession = .shared, now: @escaping @Sendable () -> Date = Date.init) {
        self.session = session
        self.now = now
    }

    public func quote(for instrument: MarketInstrument) async throws -> Quote {
        var components = URLComponents(string: "https://query1.finance.yahoo.com/v8/finance/chart/")!
        components.path += instrument.symbol
        components.queryItems = [
            URLQueryItem(name: "range", value: "1d"),
            URLQueryItem(name: "interval", value: "5m"),
        ]
        var request = URLRequest(url: components.url!)
        request.setValue(FeedHTTP.userAgent, forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode),
           // Yahoo returns 404 with a JSON error body for unknown symbols; let the parser report it.
           http.statusCode != 404 {
            throw MarketError.badResponse(status: http.statusCode)
        }
        return try Self.parse(data, instrument: instrument, now: now())
    }

    /// Parses a chart response. `now` decides whether the market is open.
    static func parse(_ data: Data, instrument: MarketInstrument, now: Date) throws -> Quote {
        let envelope = try JSONDecoder().decode(ChartEnvelope.self, from: data)
        if let error = envelope.chart.error {
            throw MarketError.providerError(error.description ?? error.code ?? "Unknown market data error.")
        }
        guard let result = envelope.chart.result?.first,
              let price = result.meta.regularMarketPrice,
              let previousClose = result.meta.chartPreviousClose ?? result.meta.previousClose
        else { throw MarketError.missingData }

        let closes = result.indicators?.quote?.first?.close ?? []
        let timestamps = result.timestamp ?? []
        let points = zip(timestamps, closes).compactMap { ts, close -> Quote.Point? in
            guard let close else { return nil }
            return Quote.Point(date: Date(timeIntervalSince1970: TimeInterval(ts)), price: close)
        }

        let asOf = result.meta.regularMarketTime.map { Date(timeIntervalSince1970: TimeInterval($0)) }
            ?? points.last?.date ?? now

        var state = Quote.MarketState.closed
        if let regular = result.meta.currentTradingPeriod?.regular {
            let start = Date(timeIntervalSince1970: TimeInterval(regular.start))
            let end = Date(timeIntervalSince1970: TimeInterval(regular.end))
            // Open only inside the session AND with a fresh price (guards against holidays).
            if now >= start, now < end, now.timeIntervalSince(asOf) < 30 * 60 {
                state = .open
            }
        }

        return Quote(
            instrument: instrument,
            price: price,
            previousClose: previousClose,
            currency: result.meta.currency ?? "USD",
            asOf: asOf,
            state: state,
            points: points
        )
    }
}

// MARK: - Response shape (only the fields we use)

private struct ChartEnvelope: Decodable {
    struct Chart: Decodable {
        let result: [Result]?
        let error: ChartError?
    }
    struct ChartError: Decodable {
        let code: String?
        let description: String?
    }
    struct Result: Decodable {
        let meta: Meta
        let timestamp: [Int]?
        let indicators: Indicators?
    }
    struct Meta: Decodable {
        let currency: String?
        let regularMarketPrice: Double?
        let chartPreviousClose: Double?
        let previousClose: Double?
        let regularMarketTime: Int?
        let currentTradingPeriod: TradingPeriods?
    }
    struct TradingPeriods: Decodable {
        let regular: Period?
    }
    struct Period: Decodable {
        let start: Int
        let end: Int
    }
    struct Indicators: Decodable {
        let quote: [QuoteSeries]?
    }
    struct QuoteSeries: Decodable {
        let close: [Double?]?
    }
    let chart: Chart
}

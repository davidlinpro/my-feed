import Foundation

/// A price snapshot for one instrument, with today's intraday history.
public struct Quote: Identifiable, Sendable, Equatable, Codable {
    public struct Point: Sendable, Equatable, Codable {
        public let date: Date
        public let price: Double
        public init(date: Date, price: Double) {
            self.date = date
            self.price = price
        }
    }

    public enum MarketState: String, Sendable, Equatable, Codable {
        case open
        case closed
    }

    public let instrument: MarketInstrument
    public let price: Double
    public let previousClose: Double
    public let currency: String
    /// Time of the latest price.
    public let asOf: Date
    public let state: MarketState
    /// Intraday prices, oldest first, gaps removed.
    public let points: [Point]

    public var id: String { instrument.id }
    public var change: Double { price - previousClose }
    public var changePercent: Double {
        previousClose == 0 ? 0 : change / previousClose * 100
    }
    public var isUp: Bool { change >= 0 }

    public init(
        instrument: MarketInstrument,
        price: Double,
        previousClose: Double,
        currency: String,
        asOf: Date,
        state: MarketState,
        points: [Point]
    ) {
        self.instrument = instrument
        self.price = price
        self.previousClose = previousClose
        self.currency = currency
        self.asOf = asOf
        self.state = state
        self.points = points
    }
}

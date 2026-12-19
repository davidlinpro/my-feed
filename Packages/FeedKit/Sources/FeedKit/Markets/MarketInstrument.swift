import Foundation

/// Something the dashboard tracks a price for (an index, a commodity, a stock).
public struct MarketInstrument: Hashable, Identifiable, Sendable, Codable {
    /// Provider symbol, e.g. `^GSPC`.
    public let symbol: String
    /// Short display name, e.g. "S&P 500".
    public let name: String

    public var id: String { symbol }

    /// Indexes are quoted in points, not currency (Yahoo prefixes them with `^`).
    public var isIndex: Bool { symbol.hasPrefix("^") }

    public init(symbol: String, name: String) {
        self.symbol = symbol
        self.name = name
    }

    public static let sp500 = MarketInstrument(symbol: "^GSPC", name: "S&P 500")
    public static let nasdaq = MarketInstrument(symbol: "^IXIC", name: "Nasdaq")
    public static let gold = MarketInstrument(symbol: "GC=F", name: "Gold")
    public static let silver = MarketInstrument(symbol: "SI=F", name: "Silver")

    /// The default set shown on the dashboard.
    public static let defaults: [MarketInstrument] = [.sp500, .nasdaq, .gold, .silver]
}

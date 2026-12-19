import Foundation
import Testing
@testable import FeedKit

@Suite struct YahooMarketProviderTests {
    func fixture(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: "chart-\(name)", withExtension: "json", subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    // The fixtures were captured on Fri 2026-12-18 after the close.
    let afterClose = Date(timeIntervalSince1970: 1_797_640_000)
    let duringSession = Date(timeIntervalSince1970: 1_797_620_000)

    @Test func parsesIndex() throws {
        let q = try YahooMarketProvider.parse(fixture("GSPC"), instrument: .sp500, now: afterClose)
        #expect(q.price == 7301.33)
        #expect(q.previousClose == 7196.6)
        #expect(abs(q.change - 104.73) < 0.001)
        #expect(abs(q.changePercent - 1.455) < 0.01)
        #expect(q.isUp)
        #expect(q.currency == "USD")
        #expect(q.points.count == 79)
        #expect(q.state == .closed)
    }

    @Test func futuresDropMissingPoints() throws {
        let q = try YahooMarketProvider.parse(fixture("GC"), instrument: .gold, now: afterClose)
        #expect(q.points.count == 288 - 84)
        #expect(!q.isUp)
        #expect(q.points == q.points.sorted { $0.date < $1.date })
    }

    @Test func openDuringSessionWithFreshPrice() throws {
        let data = try fixture("GSPC")
        let q = try YahooMarketProvider.parse(data, instrument: .sp500, now: duringSession)
        // regularMarketTime is after `duringSession`, so the price counts as fresh.
        #expect(q.state == .open)
    }

    @Test func reportsProviderError() {
        let body = #"{"chart":{"result":null,"error":{"code":"Not Found","description":"No data found, symbol may be delisted"}}}"#
        #expect(throws: MarketError.providerError("No data found, symbol may be delisted")) {
            try YahooMarketProvider.parse(Data(body.utf8), instrument: .sp500, now: afterClose)
        }
    }

    @Test func missingPriceIsMissingData() {
        let body = #"{"chart":{"result":[{"meta":{"currency":"USD"}}],"error":null}}"#
        #expect(throws: MarketError.missingData) {
            try YahooMarketProvider.parse(Data(body.utf8), instrument: .sp500, now: afterClose)
        }
    }

    @Test func quotesKeepOrderAndCollectFailures() async {
        struct Fake: MarketProvider {
            func quote(for instrument: MarketInstrument) async throws -> Quote {
                if instrument == .silver { throw MarketError.missingData }
                return Quote(instrument: instrument, price: 1, previousClose: 1, currency: "USD",
                             asOf: .now, state: .closed, points: [])
            }
        }
        let result = await Fake().quotes(for: MarketInstrument.defaults)
        #expect(result.quotes.map(\.instrument) == [.sp500, .nasdaq, .gold])
        #expect(result.failures.keys.contains(.silver))
    }
}

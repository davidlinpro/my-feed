import Testing
@testable import FeedKit

@Suite struct FeedSectionTests {
    @Test func sectionsHaveUniqueTitles() {
        let titles = FeedSection.allCases.map(\.title)
        #expect(Set(titles).count == titles.count)
    }

    @Test func briefingComesFirst() {
        #expect(FeedSection.allCases.first == .briefing)
    }

    @Test func alertsComeBeforeMarkets() {
        let all = FeedSection.allCases
        #expect(all.firstIndex(of: .alerts)! < all.firstIndex(of: .markets)!)
    }
}

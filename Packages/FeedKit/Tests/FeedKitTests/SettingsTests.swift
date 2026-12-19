import Foundation
import Testing
@testable import FeedKit

@Suite struct SettingsTests {
    let now = Date(timeIntervalSince1970: 1_797_640_000)

    func article(_ title: String, _ link: String = "https://apnews.com/article/x", source: String = "AP") -> Article {
        Article(title: title, link: URL(string: link)!, sourceName: source, sourcePriority: 2,
                category: .world, published: now, summary: "")
    }

    @Test(arguments: [
        "Bachmeier leads No. 10 BYU to 31-21 CFP win over defending champion Indiana",
        "Jaguars rule out QB Trevor Lawrence with concussion, turn to Quinn Ewers against Texans",
        "MLB Commissioner Rob Manfred sends memo to clubs that special Pride Night uniforms no longer allowed",
        "For Major League Baseball fans, a cold winter arrives with no end in sight",
        "Roberto Martinez in negotiations to take over as US men's national team coach, AP source says",
        "A little boy's thank you letter takes this Indian film to Oscars",
        "Geneviève Bujold, Oscar-nominated star of ‘Anne of the Thousand Days,’ dies at 84",
        "The best albums and songs of 2026",
        "Chinese premiere of Dune: Part Three cancelled",
    ])
    func catchesSportsAndEntertainment(_ title: String) {
        #expect(TopicFilter.isSportsOrEntertainment(article(title)))
    }

    @Test func catchesBBCSportLinks() {
        #expect(TopicFilter.isSportsOrEntertainment(article("Russell leads Bath to record away win at Newcastle",
            "https://www.bbc.co.uk/sport/rugby-union/articles/cv36gly600e8o", source: "BBC")))
    }

    @Test(arguments: [
        "Japan warns of possible major earthquake after magnitude 7.4 quake off Hokkaido",
        "As tribes fight prediction markets in court, a handful see a business opportunity",
        "Senate passes 5-year farm bill to shore up food and agriculture support",
        "Taiwan receives 3 more delayed US fighter jets",
        "Paris luxury hotels offer discounts as unrest deters tourists",
        "Stocks close higher for third day but Micron weighs on chip rally",
        "Luigi Mangione sentenced to 35 years in prison for killing health insurance CEO",
        "Premier says the budget will pass next week",
    ])
    func leavesNewsAlone(_ title: String) {
        #expect(!TopicFilter.isSportsOrEntertainment(article(title)))
    }

    @Test func dropsBBCiPlayerAds() throws {
        let ad = URL(string: "https://www.bbc.co.uk/iplayer/episode/m00359jb?at_medium=display_ad")!
        #expect(Promotion.isAdLink(ad))
        #expect(!Promotion.isAdLink(URL(string: "https://www.bbc.co.uk/news/articles/abc?at_medium=RSS")!))
        let stories = NewsService.rank(try fixtureArticles(), now: now, maxAge: 72 * 3600, perCategory: 100)
        let titles = stories.values.flatMap { $0 }.flatMap(\.allArticles).map(\.title)
        #expect(!titles.contains { $0.contains("Paul Mescal fights for survival") })
    }

    @Test func filterHidesSportsOnlyInWorldAndPromotesEnabledOutlet() {
        let sports = Story(primary: article("Jaguars rule out QB Trevor Lawrence"), duplicates: [])
        let news = Story(primary: article("Rubio lays groundwork to deport Somali refugees", source: "Reuters"),
                         duplicates: [article("Rubio determines Somali refugees can be deported", source: "AP")])
        var settings = FeedSettings()
        var out = StoryFilter.apply([.world: [sports, news], .ai: [sports]], settings: settings)
        #expect(out[.world]?.map(\.primary.sourceName) == ["Reuters"])
        #expect(out[.ai]?.count == 1)                       // only World is filtered for sports

        settings.hideSportsAndEntertainment = false
        settings.disabledSources = ["Reuters"]
        out = StoryFilter.apply([.world: [sports, news]], settings: settings)
        #expect(out[.world]?.count == 2)
        #expect(out[.world]?.last?.primary.sourceName == "AP")   // AP's report promoted
        #expect(out[.world]?.last?.duplicates.isEmpty == true)
    }

    @Test func settingsDecodeWithMissingKeysKeepsDefaults() throws {
        let json = #"{"disabledSources":["BBC"],"thresholds":{"nearbyRadiusMiles":150}}"#
        let s = try JSONDecoder().decode(FeedSettings.self, from: Data(json.utf8))
        #expect(s.disabledSources == ["BBC"])
        #expect(s.thresholds.nearbyRadiusMiles == 150)
        #expect(s.thresholds.nearbyNotifyMagnitude == 4.5)
        #expect(s.hideSportsAndEntertainment)
        #expect(s.refresh == .normal)
        var changed = s
        changed.hiddenSections = [.ai]
        changed.refresh = .hourly
        let back = try JSONDecoder().decode(FeedSettings.self, from: JSONEncoder().encode(changed))
        #expect(back == changed)
        #expect(back.enabledSources().allSatisfy { $0.name != "BBC" })
    }

    @Test func refreshIntervalsStayWithinLimits() {
        #expect(RefreshInterval.frequent.markets == .seconds(300))
        #expect(RefreshInterval.hourly.markets == .seconds(1200))
        #expect(RefreshInterval.hourly.alerts == .seconds(600))
        #expect(RefreshInterval.frequent.alerts == .seconds(300))
    }

    @Test func appStoreEditionHasNoGoogleNews() {
        let store = NewsSource.catalog(.appStore)
        #expect(!store.contains { $0.viaGoogleNews })
        #expect(store.contains { $0.name == "The Guardian" })
        #expect(store.contains { $0.name == "Al Jazeera" })
        #expect(store.contains { $0.name == "BBC" })
        #expect(NewsSource.catalog(.personal).contains { $0.name == "Reuters" })
        #expect(Set(store.map(\.id)).count == store.count)
    }
}

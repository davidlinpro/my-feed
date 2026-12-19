import Foundation
import Testing
@testable import FeedKit

let tustin = UserPlace(name: "Tustin, CA", point: GeoPoint(latitude: 33.7458, longitude: -117.8262), isUS: true)

func quake(_ mag: Double, at point: GeoPoint, hoursAgo: Double = 1, now: Date = .now, id: String? = nil) -> HazardAlert {
    HazardAlert(id: id ?? "q\(mag)-\(point.latitude)", kind: .earthquake,
                severity: mag >= 6 ? .severe : (mag >= 4.5 ? .moderate : .minor),
                title: "M\(mag)", detail: "", point: point, time: now.addingTimeInterval(-hoursAgo * 3600),
                url: nil, source: "USGS", magnitude: mag)
}

let nearTustin = GeoPoint(latitude: 34.05, longitude: -118.25)   // Los Angeles, ~30 mi
let japan = GeoPoint(latitude: 35.68, longitude: 139.69)

@Suite struct AlertParsingTests {
    @Test func parsesUSGS() throws {
        let alerts = try USGSEarthquakes.parse(fixtureData("usgs-2.5_day", ext: "geojson"))
        #expect(alerts.count == 46)
        let first = try #require(alerts.first)
        #expect(first.magnitude == 5.7)
        #expect(first.title == "M5.7 earthquake")
        #expect(first.detail.contains("Indonesia"))
        #expect(first.point?.latitude == -5.059)
        #expect(first.url?.host() == "earthquake.usgs.gov")
    }

    @Test func parsesNWS() throws {
        let alerts = try NWSAlerts.parse(fixtureData("nws-active", ext: "json"))
        #expect(alerts.count == 6)
        #expect(alerts.allSatisfy { $0.severity == .severe && $0.source == "NWS" })
        #expect(alerts.contains { $0.title == "Winter Storm Warning" })
        #expect(alerts.allSatisfy { $0.expires != nil })
    }

    @Test func emptyNWSIsFine() throws {
        #expect(try NWSAlerts.parse(fixtureData("nws-tustin", ext: "json")).isEmpty)
    }

    @Test func parsesGDACSSkippingQuakesAndPastEvents() throws {
        let alerts = try GDACSAlerts.parse(fixtureData("gdacs", ext: "xml"))
        #expect(!alerts.isEmpty)
        #expect(!alerts.contains { $0.kind == .earthquake })
        #expect(alerts.allSatisfy { $0.point != nil })
        // The fixture has one current Orange drought.
        #expect(alerts.contains { $0.kind == .drought && $0.severity == .severe })
    }

    @Test func distanceIsRoughlyRight() {
        let miles = tustin.point.miles(to: nearTustin)
        #expect(miles > 25 && miles < 40)
    }
}

@Suite struct AlertClassificationTests {
    let t = AlertThresholds()

    @Test func splitsNearbyAndGlobal() {
        let r = AlertService.classify(
            earthquakes: [quake(3.4, at: nearTustin), quake(2.6, at: nearTustin), quake(6.8, at: japan), quake(5.2, at: japan)],
            disasters: [], weather: [], place: tustin, thresholds: t)
        #expect(r.nearby.map(\.magnitude) == [3.4])          // 2.6 is below the nearby display threshold
        #expect(r.global.map(\.magnitude) == [6.8])          // 5.2 is below the global threshold
        #expect(r.nearby.first?.distanceMiles != nil)
    }

    @Test func withoutLocationEverythingIsGlobal() {
        let r = AlertService.classify(earthquakes: [quake(6.1, at: nearTustin)], disasters: [], weather: [],
                                      place: nil, thresholds: t)
        #expect(r.nearby.isEmpty)
        #expect(r.global.count == 1)
    }

    @Test func nearbyWildfireShownEvenIfGreen() {
        let fire = HazardAlert(id: "wf", kind: .wildfire, severity: .minor, title: "Wildfire", detail: "",
                               point: nearTustin, time: .now, url: nil, source: "GDACS")
        let farFire = HazardAlert(id: "wf2", kind: .wildfire, severity: .minor, title: "Wildfire", detail: "",
                                  point: japan, time: .now, url: nil, source: "GDACS")
        let r = AlertService.classify(earthquakes: [], disasters: [fire, farFire], weather: [], place: tustin, thresholds: t)
        #expect(r.nearby.map(\.id) == ["wf"])
        #expect(r.global.isEmpty)   // far-away Green events are noise
    }

    @Test func distantDroughtsAreNotWorldwideNews() {
        let drought = HazardAlert(id: "dr", kind: .drought, severity: .severe, title: "Drought", detail: "",
                                  point: japan, time: .now, url: nil, source: "GDACS")
        let cyclone = HazardAlert(id: "tc", kind: .cyclone, severity: .severe, title: "Cyclone", detail: "",
                                  point: japan, time: .now, url: nil, source: "GDACS")
        let r = AlertService.classify(earthquakes: [], disasters: [drought, cyclone], weather: [], place: tustin, thresholds: t)
        #expect(r.global.map(\.id) == ["tc"])
    }

    @Test func tsunamiNoteOnlyForLargeQuakes() throws {
        let alerts = try USGSEarthquakes.parse(fixtureData("usgs-2.5_day", ext: "geojson"))
        for a in alerts where a.detail.contains("Tsunami") { #expect((a.magnitude ?? 0) >= 6.5) }
    }

    @Test func sortsBySeverityThenTime() {
        let r = AlertService.classify(
            earthquakes: [quake(3.1, at: nearTustin, hoursAgo: 1), quake(4.9, at: nearTustin, hoursAgo: 5)],
            disasters: [], weather: [], place: tustin, thresholds: t)
        #expect(r.nearby.map(\.magnitude) == [4.9, 3.1])
    }
}

@Suite struct NotificationPolicyTests {
    let now = Date(timeIntervalSince1970: 1_797_640_000)
    let policy = NotificationPolicy()

    func result(nearby: [HazardAlert] = [], global: [HazardAlert] = []) -> AlertService.Result {
        .init(place: tustin, nearby: nearby, global: global, failedSources: [])
    }

    @Test func notifiesOnDefaultThresholds() {
        let r = result(
            nearby: [quake(4.6, at: nearTustin, now: now, id: "big-near"), quake(3.5, at: nearTustin, now: now, id: "small-near")],
            global: [quake(6.6, at: japan, now: now, id: "big-far"), quake(6.2, at: japan, now: now, id: "mid-far")])
        #expect(policy.alertsToNotify(r, alreadyNotified: [], now: now).map(\.id) == ["big-near", "big-far"])
    }

    @Test func neverNotifiesTwice() {
        let r = result(nearby: [quake(5.0, at: nearTustin, now: now, id: "a")])
        #expect(policy.alertsToNotify(r, alreadyNotified: ["a"], now: now).isEmpty)
    }

    @Test func skipsStaleEvents() {
        let r = result(nearby: [quake(5.0, at: nearTustin, hoursAgo: 10, now: now, id: "old")])
        #expect(policy.alertsToNotify(r, alreadyNotified: [], now: now).isEmpty)
    }

    @Test func severeWeatherNotifiesUntilItExpires() {
        let warning = HazardAlert(id: "w", kind: .weather, severity: .severe, title: "Red Flag Warning", detail: "",
                                  point: nil, time: now.addingTimeInterval(-12 * 3600),
                                  expires: now.addingTimeInterval(3600), url: nil, source: "NWS")
        let advisory = HazardAlert(id: "adv", kind: .weather, severity: .moderate, title: "Wind Advisory", detail: "",
                                   point: nil, time: now, url: nil, source: "NWS")
        #expect(policy.alertsToNotify(result(nearby: [warning, advisory]), alreadyNotified: [], now: now).map(\.id) == ["w"])
    }

    @Test func ledgerPrunesOldEntries() {
        var ledger = NotifiedLedger()
        ledger.record(["old"], at: now.addingTimeInterval(-8 * 24 * 3600))
        ledger.record(["new"], at: now)
        ledger.prune(now: now)
        #expect(ledger.ids == ["new"])
    }
}

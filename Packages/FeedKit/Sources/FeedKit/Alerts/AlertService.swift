import Foundation

/// Fetches all alert sources and splits them into "near you" and "worldwide".
public struct AlertService: Sendable {
    public struct Result: Sendable, Equatable {
        /// The location these results were computed for (nil = none known yet).
        public var place: UserPlace?
        /// Sorted most severe first, then newest.
        public var nearby: [HazardAlert]
        public var global: [HazardAlert]
        public var failedSources: [String]

        public init(place: UserPlace?, nearby: [HazardAlert], global: [HazardAlert], failedSources: [String] = []) {
            self.place = place
            self.nearby = nearby
            self.global = global
            self.failedSources = failedSources
        }
    }

    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func fetch(place: UserPlace?, thresholds: AlertThresholds) async -> Result {
        async let quakes = try? USGSEarthquakes.fetch(session: session)
        async let disasters = try? GDACSAlerts.fetch(session: session)
        async let weather = fetchWeather(place: place)

        let (q, d, w) = await (quakes, disasters, weather)
        var failed: [String] = []
        if q == nil { failed.append("USGS") }
        if d == nil { failed.append("GDACS") }
        if w == nil { failed.append("NWS") }

        var result = Self.classify(earthquakes: q ?? [], disasters: d ?? [], weather: w ?? [],
                                   place: place, thresholds: thresholds)
        result.failedSources = failed
        result.place = place
        return result
    }

    /// `[]` when there's nothing to fetch (no place, or outside the US); `nil` on failure.
    private func fetchWeather(place: UserPlace?) async -> [HazardAlert]? {
        guard let place, place.isUS else { return [] }
        return try? await NWSAlerts.fetch(at: place.point, session: session)
    }

    /// Pure filtering/sorting logic, separated for tests.
    static func classify(earthquakes: [HazardAlert], disasters: [HazardAlert], weather: [HazardAlert],
                         place: UserPlace?, thresholds t: AlertThresholds) -> Result {
        var nearby: [HazardAlert] = []
        var global: [HazardAlert] = []

        func withDistance(_ alert: HazardAlert) -> HazardAlert {
            var a = alert
            if let place, let p = alert.point { a.distanceMiles = place.point.miles(to: p) }
            return a
        }

        for quake in earthquakes.map(withDistance) {
            let mag = quake.magnitude ?? 0
            if let d = quake.distanceMiles, d <= t.nearbyRadiusMiles, mag >= t.nearbyShowMagnitude {
                nearby.append(quake)
            } else if mag >= t.globalShowMagnitude {
                global.append(quake)
            }
        }
        for disaster in disasters.map(withDistance) {
            if let d = disaster.distanceMiles, d <= t.nearbyRadiusMiles {
                nearby.append(disaster)
            } else if disaster.severity >= .severe, disaster.kind != .drought {
                // Droughts last months; they aren't "what's happening today" unless they're local.
                global.append(disaster)
            }
        }
        nearby += weather

        let order: (HazardAlert, HazardAlert) -> Bool = { a, b in
            a.severity != b.severity ? a.severity > b.severity : a.time > b.time
        }
        return Result(place: place, nearby: nearby.sorted(by: order), global: global.sorted(by: order), failedSources: [])
    }
}

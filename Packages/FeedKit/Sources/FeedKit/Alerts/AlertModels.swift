import Foundation

/// A point on Earth. Kept free of CoreLocation so FeedKit logic is easy to test.
public struct GeoPoint: Hashable, Sendable, Codable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    /// Great-circle distance in miles (haversine).
    public func miles(to other: GeoPoint) -> Double {
        let r = 3958.8
        let dLat = (other.latitude - latitude) * .pi / 180
        let dLon = (other.longitude - longitude) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(latitude * .pi / 180) * cos(other.latitude * .pi / 180) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * asin(min(1, sqrt(a)))
    }
}

/// Where the user is, as shown in the UI ("Tustin, CA").
public struct UserPlace: Hashable, Sendable, Codable {
    public let name: String
    public let point: GeoPoint
    /// NWS alerts only exist for US locations.
    public let isUS: Bool

    public init(name: String, point: GeoPoint, isUS: Bool) {
        self.name = name
        self.point = point
        self.isUS = isUS
    }
}

public enum HazardKind: String, Sendable, Codable, CaseIterable {
    case earthquake, weather, cyclone, flood, volcano, wildfire, drought, tsunami, other

    /// SF Symbol for the row icon.
    public var symbol: String {
        switch self {
        case .earthquake: "waveform.path.ecg"
        case .weather: "cloud.bolt.rain"
        case .cyclone: "hurricane"
        case .flood: "water.waves"
        case .volcano: "mountain.2"
        case .wildfire: "flame"
        case .drought: "sun.max"
        case .tsunami: "water.waves.and.arrow.trianglehead.up"
        case .other: "exclamationmark.triangle"
        }
    }
}

public enum HazardSeverity: Int, Sendable, Codable, Comparable {
    case minor = 0, moderate, severe, extreme

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}

/// One disaster or hazard alert from any source.
public struct HazardAlert: Identifiable, Hashable, Sendable, Codable {
    public let id: String
    public let kind: HazardKind
    public let severity: HazardSeverity
    public let title: String
    public let detail: String
    public let point: GeoPoint?
    public let time: Date
    public let expires: Date?
    public let url: URL?
    public let source: String
    /// Earthquake magnitude, when known.
    public let magnitude: Double?
    /// Miles from the user; filled in by `AlertService`.
    public var distanceMiles: Double?

    public init(id: String, kind: HazardKind, severity: HazardSeverity, title: String, detail: String,
                point: GeoPoint?, time: Date, expires: Date? = nil, url: URL?, source: String,
                magnitude: Double? = nil, distanceMiles: Double? = nil) {
        self.id = id
        self.kind = kind
        self.severity = severity
        self.title = title
        self.detail = detail
        self.point = point
        self.time = time
        self.expires = expires
        self.url = url
        self.source = source
        self.magnitude = magnitude
        self.distanceMiles = distanceMiles
    }
}

/// What to show and what to notify about. Defaults agreed in Plan.md.
public struct AlertThresholds: Sendable, Equatable, Codable {
    /// "Near me" radius in miles.
    public var nearbyRadiusMiles: Double = 300
    /// Smallest nearby quake to list.
    public var nearbyShowMagnitude: Double = 3.0
    /// Smallest nearby quake to notify about.
    public var nearbyNotifyMagnitude: Double = 4.5
    /// Smallest quake anywhere to list under Worldwide.
    public var globalShowMagnitude: Double = 6.0
    /// Smallest quake anywhere to notify about.
    public var globalNotifyMagnitude: Double = 6.5
    /// Weather alerts at or above this severity trigger a notification.
    public var weatherNotifySeverity: HazardSeverity = .severe

    public init() {}
}

import Foundation

private func get(_ url: URL, session: URLSession, accept: String? = nil) async throws -> (Data, Int) {
    var request = URLRequest(url: url)
    request.setValue(FeedHTTP.userAgent, forHTTPHeaderField: "User-Agent")
    if let accept { request.setValue(accept, forHTTPHeaderField: "Accept") }
    request.timeoutInterval = 15
    let (data, response) = try await session.data(for: request)
    return (data, (response as? HTTPURLResponse)?.statusCode ?? 200)
}

// MARK: - USGS earthquakes

/// Earthquakes of M2.5+ in the past day from the USGS GeoJSON feed.
public enum USGSEarthquakes {
    public static let url = URL(string: "https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/2.5_day.geojson")!

    public static func fetch(session: URLSession = .shared) async throws -> [HazardAlert] {
        let (data, status) = try await get(url, session: session)
        guard (200..<300).contains(status) else { throw FeedError.badResponse(status: status) }
        return try parse(data)
    }

    static func parse(_ data: Data) throws -> [HazardAlert] {
        struct Collection: Decodable { let features: [Feature] }
        struct Feature: Decodable {
            let id: String
            let properties: Properties
            let geometry: Geometry?
        }
        struct Properties: Decodable {
            let mag: Double?
            let place: String?
            let time: Double
            let url: String?
            let title: String?
            let tsunami: Int?
            let alert: String?
            let type: String?
        }
        struct Geometry: Decodable { let coordinates: [Double] }

        return try JSONDecoder().decode(Collection.self, from: data).features.compactMap { f in
            guard let mag = f.properties.mag, f.properties.type == nil || f.properties.type == "earthquake" else { return nil }
            let coords = f.geometry?.coordinates ?? []
            let point = coords.count >= 2 ? GeoPoint(latitude: coords[1], longitude: coords[0]) : nil
            let severity: HazardSeverity = switch mag {
            case 7...: .extreme
            case 6..<7: .severe
            case 4.5..<6: .moderate
            default: .minor
            }
            var detail = f.properties.place ?? ""
            // USGS flags many small coastal quakes; only mention tsunamis for big ones.
            if f.properties.tsunami == 1, mag >= 6.5 { detail += detail.isEmpty ? "Tsunami possible" : " · Tsunami possible" }
            return HazardAlert(
                id: "usgs:\(f.id)",
                kind: .earthquake,
                severity: severity,
                title: "M\(mag.formatted(.number.precision(.fractionLength(1)))) earthquake",
                detail: detail,
                point: point,
                time: Date(timeIntervalSince1970: f.properties.time / 1000),
                url: f.properties.url.flatMap(URL.init(string:)),
                source: "USGS",
                magnitude: mag
            )
        }
    }
}

// MARK: - National Weather Service (US only)

/// Active NWS alerts for a point. Returns `[]` outside the US.
public enum NWSAlerts {
    public static func fetch(at point: GeoPoint, session: URLSession = .shared) async throws -> [HazardAlert] {
        var c = URLComponents(string: "https://api.weather.gov/alerts/active")!
        // Two decimals (about 1 km) is enough to find the alert zone without sharing an exact position.
        c.queryItems = [URLQueryItem(name: "point", value: String(format: "%.2f,%.2f", point.latitude, point.longitude))]
        let (data, status) = try await get(c.url!, session: session, accept: "application/geo+json")
        if status == 400 || status == 404 { return [] } // Not a US location.
        guard (200..<300).contains(status) else { throw FeedError.badResponse(status: status) }
        return try parse(data)
    }

    static func parse(_ data: Data) throws -> [HazardAlert] {
        struct Collection: Decodable { let features: [Feature] }
        struct Feature: Decodable { let properties: Properties }
        struct Properties: Decodable {
            let id: String
            let event: String
            let severity: String?
            let headline: String?
            let areaDesc: String?
            let effective: String?
            let onset: String?
            let ends: String?
            let expires: String?
            let status: String?
            let messageType: String?
        }

        return try JSONDecoder().decode(Collection.self, from: data).features.compactMap { f in
            let p = f.properties
            guard p.status == nil || p.status == "Actual", p.messageType != "Cancel" else { return nil }
            let severity: HazardSeverity = switch p.severity {
            case "Extreme": .extreme
            case "Severe": .severe
            case "Moderate": .moderate
            default: .minor
            }
            let kind: HazardKind = {
                let e = p.event.lowercased()
                if e.contains("tsunami") { return .tsunami }
                if e.contains("hurricane") || e.contains("tropical") { return .cyclone }
                if e.contains("flood") { return .flood }
                if e.contains("fire") { return .wildfire }
                if e.contains("earthquake") { return .earthquake }
                return .weather
            }()
            return HazardAlert(
                id: "nws:\(p.id)",
                kind: kind,
                severity: severity,
                title: p.event,
                detail: p.areaDesc ?? p.headline ?? "",
                point: nil, // Applies to the user's own location.
                time: FeedDate.parse(p.onset ?? p.effective) ?? .now,
                expires: FeedDate.parse(p.ends ?? p.expires),
                url: URL(string: "https://alerts.weather.gov"),
                source: "NWS"
            )
        }
    }
}

// MARK: - GDACS (global disasters)

/// Current events from the Global Disaster Alert and Coordination System.
/// Earthquakes are skipped because USGS covers them in more detail.
public enum GDACSAlerts {
    public static let url = URL(string: "https://www.gdacs.org/xml/rss.xml")!

    /// The feed is ~850 KB and changes every few minutes at most, so keep the last parsed result
    /// and ask the server whether it changed (ETag / Last-Modified); a 304 costs almost nothing.
    public static func fetch(session: URLSession = .shared) async throws -> [HazardAlert] {
        let cached = await cache.entry
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue(FeedHTTP.userAgent, forHTTPHeaderField: "User-Agent")
        if let cached {
            if let etag = cached.etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
            if let modified = cached.lastModified { request.setValue(modified, forHTTPHeaderField: "If-Modified-Since") }
        }
        let (data, response) = try await session.data(for: request)
        let http = response as? HTTPURLResponse
        let status = http?.statusCode ?? 200
        if status == 304, let cached { return cached.alerts }
        guard (200..<300).contains(status) else { throw FeedError.badResponse(status: status) }
        let alerts = try parse(data)
        await cache.store(.init(etag: http?.value(forHTTPHeaderField: "ETag"),
                                lastModified: http?.value(forHTTPHeaderField: "Last-Modified"),
                                alerts: alerts))
        return alerts
    }

    actor Cache {
        struct Entry: Sendable {
            let etag: String?
            let lastModified: String?
            let alerts: [HazardAlert]
        }
        private(set) var entry: Entry?
        func store(_ e: Entry) { entry = e }
    }

    static let cache = Cache()

    static func parse(_ data: Data) throws -> [HazardAlert] {
        let delegate = Delegate()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        guard parser.parse() else { throw parser.parserError ?? FeedError.unreadable }
        return delegate.items.compactMap(makeAlert)
    }

    private static func makeAlert(_ f: [String: String]) -> HazardAlert? {
        guard f["gdacs:iscurrent"] == "true", let type = f["gdacs:eventtype"], type != "EQ" else { return nil }
        let kind: HazardKind = switch type {
        case "TC": .cyclone
        case "FL": .flood
        case "VO": .volcano
        case "WF": .wildfire
        case "DR": .drought
        default: .other
        }
        let severity: HazardSeverity = switch f["gdacs:alertlevel"] {
        case "Red": .extreme
        case "Orange": .severe
        default: .minor
        }
        let point: GeoPoint? = {
            guard let lat = f["geo:lat"].flatMap(Double.init), let lon = f["geo:long"].flatMap(Double.init) else { return nil }
            return GeoPoint(latitude: lat, longitude: lon)
        }()
        let name = f["gdacs:eventname"].flatMap { $0.isEmpty ? nil : $0 }
        let country = f["gdacs:country"] ?? ""
        let label = switch kind {
        case .cyclone: "Tropical cyclone"
        case .flood: "Flood"
        case .volcano: "Volcano"
        case .wildfire: "Wildfire"
        case .drought: "Drought"
        default: "Disaster"
        }
        return HazardAlert(
            id: "gdacs:\(f["guid"] ?? UUID().uuidString)",
            kind: kind,
            severity: severity,
            title: name.map { "\(label) \($0)" } ?? label,
            detail: [country, f["gdacs:severity"]].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "),
            point: point,
            // Long-running events (droughts, floods) are dated by their latest update.
            time: FeedDate.parse(f["gdacs:datemodified"] ?? f["gdacs:fromdate"] ?? f["pubDate"]) ?? .now,
            expires: nil,
            url: f["link"].flatMap(URL.init(string:)),
            source: "GDACS"
        )
    }

    /// Collects each <item>'s child elements by qualified name.
    private final class Delegate: NSObject, XMLParserDelegate {
        var items: [[String: String]] = []
        private var current: [String: String]?
        private var text = ""

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String] = [:]) {
            text = ""
            if name == "item" { current = [:] }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            if name == "item" {
                if let current { items.append(current) }
                current = nil
            } else if current != nil {
                let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if current?[name] == nil { current?[name] = value }
            }
            text = ""
        }
    }
}

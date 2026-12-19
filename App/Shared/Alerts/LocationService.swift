import Foundation
import CoreLocation
import Observation
import FeedKit

/// Finds where the user is: automatically via Location Services, or from a typed city/ZIP.
/// The chosen place is saved so alerts work immediately on the next launch.
@MainActor
@Observable
final class LocationService {
    enum Mode: String { case automatic, manual }

    enum Status: Equatable {
        case idle
        case locating
        case denied
        case failed(String)
    }

    private(set) var place: UserPlace?
    private(set) var status: Status = .idle
    private(set) var mode: Mode

    /// Called whenever `place` changes.
    var onChange: (@MainActor (UserPlace?) -> Void)?

    private let defaults: UserDefaults
    #if os(iOS)
    @ObservationIgnored private var session: CLServiceSession?
    #else
    @ObservationIgnored private let manager = CLLocationManager()
    #endif
    private static let placeKey = "location.place"
    private static let modeKey = "location.mode"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        mode = defaults.string(forKey: Self.modeKey).flatMap(Mode.init) ?? .automatic
        if let data = defaults.data(forKey: Self.placeKey) {
            place = try? JSONDecoder().decode(UserPlace.self, from: data)
        }
    }

    /// Asks for permission if needed, then gets one location fix.
    func locate() async {
        mode = .automatic
        defaults.set(Mode.automatic.rawValue, forKey: Self.modeKey)
        status = .locating
        #if os(iOS)
        // Keeps the "When In Use" authorization request alive while we wait for a fix.
        session = CLServiceSession(authorization: .whenInUse)
        defer { session = nil }
        #else
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        #endif

        do {
            for try await update in CLLocationUpdate.liveUpdates(.default) {
                if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted {
                    status = .denied
                    return
                }
                guard let location = update.location else { continue }
                let point = GeoPoint(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
                let (name, isUS) = await Self.describe(location)
                setPlace(UserPlace(name: name, point: point, isUS: isUS))
                status = .idle
                return
            }
        } catch {
            status = .failed("Couldn't get your location.")
        }
    }

    /// Uses a typed city, address or ZIP code instead of Location Services.
    func setManual(_ query: String) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        status = .locating
        do {
            let placemarks = try await CLGeocoder().geocodeAddressString(trimmed)
            guard let mark = placemarks.first, let location = mark.location else {
                status = .failed("No place found for “\(trimmed)”.")
                return
            }
            mode = .manual
            defaults.set(Mode.manual.rawValue, forKey: Self.modeKey)
            setPlace(UserPlace(
                name: Self.name(for: mark) ?? trimmed,
                point: GeoPoint(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude),
                isUS: mark.isoCountryCode == "US"))
            status = .idle
        } catch {
            status = .failed("No place found for “\(trimmed)”.")
        }
    }

    /// Re-locates on launch when in automatic mode (the user may have moved).
    func refreshIfAutomatic() async {
        if mode == .automatic, CLLocationManager().authorizationStatus != .notDetermined || place == nil {
            await locate()
        }
    }

    private func setPlace(_ newPlace: UserPlace) {
        guard newPlace != place else { return }
        place = newPlace
        if let data = try? JSONEncoder().encode(newPlace) { defaults.set(data, forKey: Self.placeKey) }
        onChange?(newPlace)
    }

    private static func describe(_ location: CLLocation) async -> (String, Bool) {
        let mark = try? await CLGeocoder().reverseGeocodeLocation(location).first
        let fallback = String(format: "%.2f, %.2f", location.coordinate.latitude, location.coordinate.longitude)
        return (mark.flatMap(name(for:)) ?? fallback, mark?.isoCountryCode == "US")
    }

    /// "Tustin, CA" in the US, "Lyon, France" elsewhere.
    private static func name(for mark: CLPlacemark) -> String? {
        guard let city = mark.locality ?? mark.subAdministrativeArea ?? mark.administrativeArea else { return mark.country }
        if mark.isoCountryCode == "US", let state = mark.administrativeArea { return "\(city), \(state)" }
        return [city, mark.country].compactMap { $0 }.joined(separator: ", ")
    }
}

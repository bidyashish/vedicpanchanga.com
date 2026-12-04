import CoreLocation
import MapKit
import Observation

/// The place every calculation is made for, shared by all tabs and saved
/// between launches. Starts at New Delhi (the website's default), then
/// improves to a rough IP-based guess until the user picks a place.
@Observable
final class LocationStore {
    private static let storageKey = "vp_location"

    private(set) var choice: LocationChoice
    private(set) var isLocating = false
    /// Set when "use current location" fails (denied, no fix).
    var locateFailed = false

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let saved = try? JSONDecoder().decode(LocationChoice.self, from: data) {
            choice = saved
        } else {
            choice = .newDelhi
            Task { await guessFromIP() }
        }
    }

    func set(_ new: LocationChoice) {
        choice = new
        if let data = try? JSONEncoder().encode(new) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    private func guessFromIP() async {
        guard let geo = await APIClient.shared.geoIP() else { return }
        // Only while the user has not chosen a place in the meantime.
        guard choice == .newDelhi, UserDefaults.standard.data(forKey: Self.storageKey) == nil else { return }
        // The time zone decides what "today" is there, so resolve it up front.
        let described = await Self.describe(CLLocation(latitude: geo.latitude, longitude: geo.longitude))
        guard choice == .newDelhi, UserDefaults.standard.data(forKey: Self.storageKey) == nil else { return }
        choice = LocationChoice(placeName: geo.placeName, latitude: geo.latitude, longitude: geo.longitude,
                                timezone: described.timezone)
    }

    /// One-shot device location, reverse-geocoded to a place name and time zone.
    func useCurrentLocation() async {
        isLocating = true
        defer { isLocating = false }
        do {
            let session = CLServiceSession(authorization: .whenInUse)
            defer { session.invalidate() }
            var fix: CLLocation?
            for try await update in CLLocationUpdate.liveUpdates() {
                if let location = update.location { fix = location; break }
                if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted { break }
            }
            guard let fix else { locateFailed = true; return }
            set(await Self.describe(fix))
        } catch {
            locateFailed = true
        }
    }

    private static func describe(_ location: CLLocation) async -> LocationChoice {
        var name = String(format: "%.3f, %.3f", location.coordinate.latitude, location.coordinate.longitude)
        var zone: String?
        if let request = MKReverseGeocodingRequest(location: location),
           let item = try? await request.mapItems.first {
            name = item.addressRepresentations?.cityWithContext ?? item.name ?? name
            zone = item.timeZone?.identifier
        }
        return LocationChoice(placeName: name, latitude: location.coordinate.latitude,
                              longitude: location.coordinate.longitude, timezone: zone)
    }
}

/// City search-as-you-type backed by MapKit.
@Observable
final class PlaceSearch: NSObject, MKLocalSearchCompleterDelegate {
    private let completer = MKLocalSearchCompleter()
    private(set) var results: [MKLocalSearchCompletion] = []

    var query = "" {
        didSet {
            if query.trimmingCharacters(in: .whitespaces).count < 2 { results = [] }
            else { completer.queryFragment = query }
        }
    }

    override init() {
        super.init()
        completer.resultTypes = .address
        completer.delegate = self
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        results = completer.results
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        results = []
    }

    /// Resolves a suggestion to coordinates and a time zone.
    func resolve(_ completion: MKLocalSearchCompletion) async -> LocationChoice? {
        let request = MKLocalSearch.Request(completion: completion)
        guard let item = try? await MKLocalSearch(request: request).start().mapItems.first else { return nil }
        let coordinate = item.location.coordinate
        let name = [completion.title, completion.subtitle].filter { !$0.isEmpty }.joined(separator: ", ")
        return LocationChoice(placeName: name, latitude: coordinate.latitude, longitude: coordinate.longitude,
                              timezone: item.timeZone?.identifier)
    }
}

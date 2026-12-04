import Foundation

// Response models mirror frontend/src/types/api.ts. They are decoded with
// `.convertFromSnakeCase`, so `sign_id` arrives as `signId`. Timestamps stay
// as the backend's ISO strings and are parsed at display time (VPDate), the
// same way the web client treats them.

/// A JSON value the backend sends as either a number or a string.
struct FlexString: Decodable, Hashable, CustomStringConvertible {
    let description: String

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) { description = s }
        else if let i = try? c.decode(Int.self) { description = String(i) }
        else if let d = try? c.decode(Double.self) { description = String(d) }
        else { description = "" }
    }
}

struct TimeWindow: Decodable, Hashable, Identifiable {
    var start: String
    var end: String
    // Optional labels attached by individual endpoints.
    var nakshatra: String?
    var tithi: String?
    var sign: String?
    var position: String?
    var yogam: String?
    var karana: String?
    var name: String?
    var period: String?
    var dosha: String?
    var kind: String?
    var kala: String?
    var planet: String?
    var muhurtaNumber: Int?

    var id: String { start + end + (name ?? "") + (sign ?? "") }
}

struct LabelledSegment: Decodable, Hashable, Identifiable {
    var name: String
    var start: String
    var end: String
    var auspicious: Bool
    var id: String { start }
}

struct GeoLocation: Decodable, Hashable {
    var latitude: Double
    var longitude: Double
    var timezone: String
}

/// The place calculations are made for. Shared by every tab.
struct LocationChoice: Codable, Hashable {
    var placeName: String
    var latitude: Double
    var longitude: Double
    /// IANA zone; nil lets the backend derive it from the coordinates.
    var timezone: String?

    static let newDelhi = LocationChoice(
        placeName: "New Delhi, India", latitude: 28.6139, longitude: 77.209, timezone: "Asia/Kolkata"
    )

    var timeZone: TimeZone { timezone.flatMap(TimeZone.init(identifier:)) ?? .current }
}

struct IDLabel: Decodable, Hashable, Identifiable {
    var id: String
    var label: String
}

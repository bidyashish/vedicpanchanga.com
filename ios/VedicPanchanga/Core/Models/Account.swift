import Foundation

struct AuthUser: Decodable, Equatable {
    var id: String
    var email: String
    var name: String?
    var picture: String?
    var provider: String
    var hasPassword: Bool
    var createdAt: String
    var plan: String
    var isPremium: Bool
    var premiumUntil: String?
    var subscriptionStatus: String?
    var cancelAtPeriodEnd: Bool
    var hasBilling: Bool
    var chartLimit: Int
    /// "stripe" or "apple" once the user has subscribed; older servers omit it.
    var billingProvider: String?
}

struct AuthConfig: Decodable {
    var enabled: Bool
    var googleClientId: String?
    var emailPassword: Bool
    var passwordReset: Bool
    var billing: Bool
    var freeChartLimit: Int
    var premiumChartLimit: Int
    /// Sign in with Apple accepted by this server; older servers omit it.
    var apple: Bool?
    /// App Store purchases accepted by this server; older servers omit it.
    var appleBilling: Bool?
}

struct UserEnvelope: Decodable { var user: AuthUser? }
struct OKEnvelope: Decodable { var ok: Bool? }

struct SavedChartInput: Codable, Hashable {
    var name: String
    var sex: String?
    var birthDate: String
    var birthTime: String
    var latitude: Double
    var longitude: Double
    var timezone: String?
    var placeName: String
    var ayanamsa: String
    var notes: String?
}

struct SavedChart: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var sex: String?
    var birthDate: String
    var birthTime: String
    var latitude: Double
    var longitude: Double
    var timezone: String?
    var placeName: String
    var ayanamsa: String
    var notes: String?
    var createdAt: String?
    var updatedAt: String?

    var input: SavedChartInput {
        .init(name: name, sex: sex, birthDate: birthDate, birthTime: birthTime, latitude: latitude,
              longitude: longitude, timezone: timezone, placeName: placeName, ayanamsa: ayanamsa, notes: notes)
    }
}

struct ChartsEnvelope: Decodable { var charts: [SavedChart]; var limit: Int }
struct ChartEnvelope: Decodable { var chart: SavedChart }

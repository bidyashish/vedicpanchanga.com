import Foundation

/// House number ("1".."12") -> planet abbreviations in that house.
typealias HouseMap = [String: [String]]

struct Planet: Decodable, Hashable, Identifiable {
    var name: String
    var abbr: String
    var longitude: Double
    var signId: Int
    var sign: String
    var signLord: String
    var degreeInSign: Double
    var dms: String
    var nakshatra: String
    var nakshatraPada: Int
    var nakshatraLord: String
    var retrograde: Bool
    var combust: Bool?
    var house: Int?
    var exalted: Bool?
    var debilitated: Bool?
    var ownSign: Bool?
    var moolatrikona: Bool?
    var vargottama: Bool?
    var digbala: Bool?
    var pushkaraBhaga: Bool?
    var pushkaraNavamsa: Bool?
    var neechaBhanga: Bool?
    var parivartana: Bool?
    var parivartanaWith: String?
    var mrityuBhaga: Bool?
    var gandanta: Bool?
    var grahaYuddha: Bool?
    var grahaYuddhaWith: String?

    var id: String { abbr }
}

struct BirthSummary: Decodable {
    var localTime: String
    var utcTime: String
    var timezone: String
    var latitude: Double
    var longitude: Double
    var julianDay: Double
    var ayanamsa: Double
    var ayanamsaId: String
    var ayanamsaLabel: String
}

struct VargaChart: Decodable {
    var chart: HouseMap
    var ascSign: Int
    var name: String
    var subtitle: String?
    var division: Int
    var planetDegrees: [String: Double]?
}

struct DashaPeriod: Decodable, Hashable, Identifiable {
    var lord: String
    var start: String
    var end: String
    var years: Double
    var id: String { lord + start }
}

struct Mahadasha: Decodable, Identifiable {
    var lord: String
    var start: String
    var end: String
    var years: Double
    var antardashas: [DashaPeriod]
    var id: String { lord + start }
}

struct Ashtakavarga: Decodable {
    var bav: [String: [Int]]
    var sav: [Int]
}

struct Karaka: Decodable, Identifiable {
    var rank: Int
    var abbr: String
    var title: String
    var planet: String
    var planetAbbr: String
    var sign: String
    var signId: Int
    var degreeInSign: Double
    var dms: String
    var id: Int { rank }
}

struct JaiminiChart: Decodable {
    var lagnaSign: Int
    var chart: HouseMap
}

struct AspectDetail: Decodable, Hashable {
    var planet: String
    var planetAbbr: String
    var fromSign: Int
    var fromHouse: Int
    var toSign: Int
    var toHouse: Int
    var offset: Int
    var aspectType: String
    var strength: Double
    var benefic: Bool
}

struct PlanetAspects: Decodable {
    var name: String
    var abbr: String
    var house: Int
    var benefic: Bool
    var retrograde: Bool
    var combust: Bool
    var aspectedHouses: [Int]
    var details: [AspectDetail]
}

struct MutualAspect: Decodable, Hashable {
    var planet1: String
    var planet2: String
}

struct DrishtiData: Decodable {
    var aspects: [AspectDetail]
    var byPlanet: [String: PlanetAspects]
    var mutual: [MutualAspect]
}

struct Friendships: Decodable {
    var planets: [String]
    var natural: [String: [String: String]]
    var temporal: [String: [String: String]]
    var composite: [String: [String: String]]
    var labels: [String: String]
}

struct Kalsarpa: Decodable {
    var present: Bool
    var verdict: String
    var rahuHouse: Int?
    var ketuHouse: Int?
    var kind: String?
    var direction: String?
}

struct ChartData: Decodable {
    var birth: BirthSummary
    var ascendant: Planet
    var planetsData: [Planet]
    var d1Chart: HouseMap
    var d1AscSign: Int
    var vargas: [String: VargaChart]
    var vargaOrder: [Int]
    var dasha: [DashaPeriod]
    var dashaAntar: [Mahadasha]?
    var dashaBenefitHouses: [String: [Int]]?
    var ashtakavarga: Ashtakavarga
    var karakas: [Karaka]?
    var karakamsa: JaiminiChart?
    var swamsa: JaiminiChart?
    var friendships: Friendships?
    var kalsarpa: Kalsarpa?
    var drishti: DrishtiData?

    func varga(_ division: Int) -> VargaChart? { vargas["d\(division)"] }
}

struct CalculateRequest: Encodable {
    var birthDate: String
    var birthTime: String
    var latitude: Double
    var longitude: Double
    var timezone: String?
    var placeName: String?
    var ayanamsa: String
}

struct PrintPdfRequest: Encodable {
    var name: String?
    var sex: String?
    var birthDate: String
    var birthTime: String
    var latitude: Double
    var longitude: Double
    var timezone: String?
    var placeName: String?
    var ayanamsa: String
    var chartStyle: String
    var lang: String
}

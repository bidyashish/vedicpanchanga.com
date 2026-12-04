import Foundation

// MARK: Transits

struct TransitEvent: Decodable, Identifiable {
    var planet: String
    var abbr: String
    var eventType: String
    var dateUtc: String
    var dateLocal: String
    var fromSign: String?
    var toSign: String?
    var toSignId: Int?
    var fromNakshatra: String?
    var toNakshatra: String?
    var inSign: String?
    var inNakshatra: String?

    var id: String { planet + eventType + dateUtc }
}

struct TransitsResponse: Decodable {
    var startDate: String
    var endDate: String
    var timezone: String
    var count: Int
    var events: [TransitEvent]
}

// MARK: Festivals

struct FestivalRule: Decodable, Hashable {
    var type: String
    var month: String?
    var adhika: Bool?
    var paksha: String?
    var tithi: String?
    var nakshatra: String?
    var fromSign: String?
    var toSign: String?
    var eclipse: String?
    var after: String?
}

struct FestivalEvent: Decodable, Identifiable, Hashable {
    var date: String
    var id: String
    var name: String
    var kind: String
    var major: Bool
    var series: String?
    var rule: FestivalRule
    var sunrise: String
    var sunset: String
    var starts: String?
    var ends: String?
    var muhurta: TimeWindow?
    var parana: TimeWindow?
    var instant: String?

    /// The same festival id can occur twice in a year (monthly vratas).
    var key: String { id + date }
}

struct FestivalPeriod: Decodable, Identifiable, Hashable {
    var id: String
    var start: String
    var end: String
    var days: Int
    var month: String?
    var key: String { id + start }
}

struct FestivalsResponse: Decodable {
    var year: Int
    var location: GeoLocation
    var festivals: [FestivalEvent]
    var periods: [FestivalPeriod]
}

// MARK: Month calendar

struct MonthCalendarDay: Decodable, Identifiable, Hashable {
    struct Tithi: Decodable, Hashable { var index: Int; var name: String; var paksha: String; var endsAt: String }
    struct Nakshatra: Decodable, Hashable { var index: Int; var name: String; var endsAt: String }
    struct TamilMonth: Decodable, Hashable { var id: Int; var en: String; var ta: String }
    struct Tamil: Decodable, Hashable { var date: Int; var month: TamilMonth }
    struct Festival: Decodable, Hashable { var id: String; var name: String; var major: Bool }

    var date: String
    var day: Int
    var inMonth: Bool
    /// 0 = Sunday .. 6 = Saturday
    var weekday: Int
    var sunrise: String
    var sunset: String
    var tithi: Tithi
    var nakshatra: Nakshatra
    var tamil: Tamil
    var markers: [String]
    var festivals: [Festival]

    var id: String { date }
}

struct MonthCalendarResponse: Decodable {
    var year: Int
    var month: Int
    var location: GeoLocation
    var markers: [String]
    var days: [MonthCalendarDay]
}

// MARK: Muhurta

struct MuhurtaRequest: Encodable {
    var purpose: String
    var startDate: String
    var endDate: String
    var latitude: Double
    var longitude: Double
    var timezone: String?
    var birthRashiId: Int?
    var birthNakshatraId: Int?
    var minScore: Int
    var limit: Int
}

struct MuhurtaResult: Decodable, Identifiable {
    var date: String
    var weekday: String?
    var vara: String?
    var score: Int
    var tithi: String
    var paksha: String
    var nakshatra: String
    var moonRashi: String
    var sunrise: String
    var sunset: String
    var muhurtaWindow: TimeWindow?
    var abhijit: TimeWindow?
    var brahmaMuhurta: TimeWindow?
    var vijayMuhurta: TimeWindow?
    var godhuliMuhurta: TimeWindow?
    var nishitaMuhurta: TimeWindow?
    var amritKalam: [TimeWindow]?
    var sarvarthaSiddhiYoga: [TimeWindow]?
    var amritaSiddhiYoga: [TimeWindow]?
    var rahuKalam: TimeWindow?
    var reasons: [String]
    var cautions: [String]

    var id: String { date + (muhurtaWindow?.start ?? "") }
}

struct MuhurtaResponse: Decodable {
    struct DateRange: Decodable { var daysScanned: Int }
    struct Filter: Decodable { var nativeRashi: String?; var nativeNakshatra: String? }
    struct Location: Decodable { var timezone: String? }
    var purposeLabel: String
    var dateRange: DateRange
    var totalMatches: Int
    var location: Location?
    var filter: Filter
    var muhurtas: [MuhurtaResult]
}

struct GeoIPResponse: Decodable {
    var latitude: Double
    var longitude: Double
    var placeName: String
}

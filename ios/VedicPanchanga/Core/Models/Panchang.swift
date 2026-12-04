import Foundation

struct TransitItem: Decodable, Hashable, Identifiable {
    var name: String?
    var rashi: String?
    var startsAt: String?
    var endsAt: String?
    var end: String?
    var isBhadra: Bool?
    var nakshatra: String?
    var pada: Int?
    var index: Int?

    var id: String { (name ?? nakshatra ?? rashi ?? "") + (endsAt ?? end ?? "") + String(pada ?? 0) }
}

struct PanchangData: Decodable {
    struct SunMoon: Decodable {
        var sunrise: String
        var sunset: String
        var nextSunrise: String?
        var moonrise: String?
        var moonset: String?
        var dinamanHours: Double?
        var ratrimanHours: Double?
        var madhyahna: String?
    }

    struct Limbs: Decodable {
        var tithiSequence: [TransitItem]
        var nakshatraSequence: [TransitItem]
        var yogaSequence: [TransitItem]
        var karanaSequence: [TransitItem]
        var paksha: String
    }

    struct Vara: Decodable {
        var sanskrit: String
        var english: String
    }

    struct LunarMonth: Decodable {
        var vikramSamvat: FlexString?
        var samvatsaraVikram: String?
        var shakaSamvat: FlexString?
        var samvatsaraShaka: String?
        var gujaratiSamvat: FlexString?
        var chandramasaPurnimanta: String?
        var chandramasaAmanta: String?
        var chandramasaAdhika: Bool?
        var nirayanaSolarMonth: String?
        var pravishteDay: FlexString?
        var paksha: String?
    }

    struct RashiNakshatra: Decodable {
        struct SunSign: Decodable { var rashi: String; var sign: String? }
        struct SuryaNakshatra: Decodable { var name: String; var pada: Int; var endsAt: String }
        var moonsignSequence: [TransitItem]
        var moonNakshatraPadas: [TransitItem]
        var sunsign: SunSign
        var suryaNakshatra: SuryaNakshatra
    }

    struct RituAyana: Decodable {
        var drikRitu: String
        var vedicRitu: String
        var drikAyana: String
        var vedicAyana: String
    }

    struct Auspicious: Decodable {
        var brahmaMuhurta: TimeWindow?
        var pratahSandhya: TimeWindow?
        var abhijit: TimeWindow?
        var vijayMuhurta: TimeWindow?
        var godhuliMuhurta: TimeWindow?
        var sayahnaSandhya: TimeWindow?
        var nishitaMuhurta: TimeWindow?
        var amritKalam: [TimeWindow]?
        var sarvarthaSiddhiYoga: [TimeWindow]?
        var amritaSiddhiYoga: [TimeWindow]?
    }

    struct Inauspicious: Decodable {
        var rahuKalam: TimeWindow?
        var yamaganda: TimeWindow?
        var gulikaKalam: TimeWindow?
        var durMuhurtam: [TimeWindow]?
        var bhadra: [TimeWindow]?
        var varjyam: [TimeWindow]?
    }

    struct UdayaLagna: Decodable, Identifiable {
        var rashi: String
        var sign: String?
        var start: String
        var end: String
        var id: String { start }
    }

    struct IndexedName: Decodable, Hashable, Identifiable {
        var rashi: String?
        var nakshatra: String?
        var index: Int
        var id: Int { index }
    }

    struct BalamSegment: Decodable, Identifiable {
        var rashi: String?
        var nakshatra: String?
        var index: Int
        var endsAt: String
        var goodRashis: [IndexedName]?
        var goodNakshatras: [IndexedName]?
        var id: String { endsAt + String(index) }
    }

    struct Balam: Decodable {
        var segments: [BalamSegment]
    }

    struct ShoolVasa: Decodable {
        var dishaShool: String
        var rahuVasa: String
        var chandraVasa: String
    }

    struct Kharmas: Decodable {
        var sunSign: String
        var start: String
        var end: String
        var partial: Bool
    }

    struct YogasExtra: Decodable {
        struct GandaMula: Decodable { var nakshatra: String; var start: String; var endsAt: String }
        var gandaMula: GandaMula?
        var raviYoga: TimeWindow?
    }

    struct Tyajyam: Decodable {
        struct TamilAvoidables: Decodable {
            var avoidTithis: [String]
            var avoidNakshatras: [String]
            var avoidLagnas: [String]
            var windows: [TimeWindow]
        }
        var nakshatraTyajyam: [TimeWindow]?
        var tithiTyajyam: [TimeWindow]?
        var varaTyajyam: TimeWindow?
        var lagnaTyajyam: [TimeWindow]?
        var amritadiYogam: [TimeWindow]?
        var karanaTyajyam: [TimeWindow]?
        var gowriTyajyam: [TimeWindow]?
        var doshaTyajyam: [TimeWindow]?
        var tamilMonthAvoidables: TamilAvoidables?
        var tithiLagnaTyajyam: [TimeWindow]?
    }

    struct DayNight: Decodable {
        var day: [LabelledSegment]
        var night: [LabelledSegment]
    }

    struct TamilCalendar: Decodable {
        struct Bilingual: Decodable { var en: String; var ta: String }
        struct Month: Decodable { var id: Int; var en: String; var ta: String; var rashi: String? }
        struct Year: Decodable { var id: Int; var nameEn: String; var nameTa: String; var gregorianStartYear: Int }
        struct NokkuNaal: Decodable { var type: String; var en: String; var ta: String; var arrow: String }
        var weekDay: Bilingual
        var tamilDate: Int
        var tamilMonth: Month
        var tamilYear: Year
        var nokkuNaal: NokkuNaal?
        var kariNaal: Bool?
        var thaniyaNaal: Bool?
    }

    struct Calendars: Decodable {
        struct NationalDate: Decodable { var month: String; var day: Int; var shakaYear: Int }
        var kaliYear: Int
        var kaliAharganaDays: Int
        var julianDay: Double
        var modifiedJulianDay: Int
        var rataDie: Int
        var ayanamshaLahiri: Double
        var nationalCivilDate: NationalDate
        var nationalNirayanaDate: NationalDate
    }

    var date: String
    var location: GeoLocation
    var sunMoon: SunMoon
    var panchang: Limbs
    var vara: Vara
    var lunarMonth: LunarMonth
    var rashiNakshatra: RashiNakshatra
    var rituAyana: RituAyana
    var auspiciousTimings: Auspicious
    var inauspiciousTimings: Inauspicious
    var udayaLagna: [UdayaLagna]?
    var chandrabalam: Balam?
    var tarabalam: Balam?
    var shoolVasa: ShoolVasa?
    var kharmas: Kharmas?
    var yogasExtra: YogasExtra?
    var tyajyam: Tyajyam?
    var gowriPanchang: DayNight?
    var hora: DayNight?
    var nallaNeram: [TimeWindow]?
    var tamilCalendar: TamilCalendar?
    var calendars: Calendars?
}

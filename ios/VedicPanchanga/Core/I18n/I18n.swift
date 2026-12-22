import Foundation
import Observation
import SwiftUI

struct Language: Identifiable, Hashable {
    let id: String
    let label: String
}

/// Runtime translations. The dictionaries are generated from the web app's
/// locale files by `ios/scripts/gen-i18n.mjs` (run `make ios-i18n` after the
/// web strings change), so both clients show the same wording.
@Observable
final class I18n {
    /// Selectable languages, same list and order as the website's switcher.
    static let languages: [Language] = [
        .init(id: "en", label: "English"),
        .init(id: "hi", label: "हिन्दी"),
        .init(id: "ta", label: "தமிழ்"),
        .init(id: "bn", label: "বাংলা"),
        .init(id: "ne", label: "नेपाली"),
        .init(id: "zh", label: "中文"),
        .init(id: "ja", label: "日本語"),
        .init(id: "es", label: "Español"),
        .init(id: "de", label: "Deutsch"),
        .init(id: "pt", label: "Português"),
        .init(id: "fr", label: "Français"),
        .init(id: "ru", label: "Русский"),
        .init(id: "ar", label: "العربية"),
        .init(id: "he", label: "עברית"),
    ]

    private static let rtl: Set<String> = ["ar", "fa", "he"]
    private static let localeIDs: [String: String] = [
        "en": "en_IN", "hi": "hi_IN", "ta": "ta_IN", "bn": "bn_IN", "ne": "ne_NP",
        "zh": "zh_CN", "ja": "ja_JP", "es": "es_ES", "de": "de_DE", "pt": "pt_PT",
        "fr": "fr_FR", "ru": "ru_RU", "ar": "ar_SA", "fa": "fa_IR", "he": "he_IL",
    ]
    private static let storageKey = "vp_lang"

    private struct Bundle_: Decodable {
        var ui: [String: String]
        var astro: [String: String]
        var signShort: [String]
        var vargaNames: [String: String]
        var vargaSubs: [String: String]
    }

    private(set) var lang: String
    private var dict: Bundle_
    private let english: Bundle_
    /// Strings only the app needs (tab names, settings), keyed lang -> key.
    /// Hand-maintained in Resources/app-strings.json, every key in all 15 languages.
    private let appStrings: [String: [String: String]]

    init() {
        english = Self.load("en")
        appStrings = Bundle.main.url(forResource: "app-strings", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode([String: [String: String]].self, from: $0) } ?? [:]
        let saved = UserDefaults.standard.string(forKey: Self.storageKey)
        let initial = saved.flatMap { id in Self.languages.contains { $0.id == id } ? id : nil }
            ?? Self.deviceLanguage()
        lang = initial
        dict = initial == "en" ? english : Self.load(initial)
    }

    /// First supported language in the device's preferred list, else English.
    private static func deviceLanguage() -> String {
        for preferred in Locale.preferredLanguages {
            let code = Locale(identifier: preferred).language.languageCode?.identifier ?? ""
            if languages.contains(where: { $0.id == code }) { return code }
        }
        return "en"
    }

    private static func load(_ lang: String) -> Bundle_ {
        guard let url = Bundle.main.url(forResource: lang, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(Bundle_.self, from: data)
        else {
            assertionFailure("missing i18n resource \(lang).json - run make ios-i18n")
            return Bundle_(ui: [:], astro: [:], signShort: [], vargaNames: [:], vargaSubs: [:])
        }
        return decoded
    }

    func setLanguage(_ id: String) {
        guard id != lang, Self.languages.contains(where: { $0.id == id }) else { return }
        dict = id == "en" ? english : Self.load(id)
        lang = id
        UserDefaults.standard.set(id, forKey: Self.storageKey)
    }

    var isRTL: Bool { Self.rtl.contains(lang) }
    var layoutDirection: LayoutDirection { isRTL ? .rightToLeft : .leftToRight }
    /// "then" / "until" arrow between two values, pointing the way the line reads.
    var arrow: String { isRTL ? "←" : "→" }

    /// Locale for month / weekday names. Digits are pinned to Latin 0-9 in
    /// every language, matching the website, and the calendar to Gregorian:
    /// the ar_SA default is the Islamic calendar.
    var locale: Locale { Self.locale(for: lang) }

    static func locale(for lang: String) -> Locale {
        Locale(identifier: (localeIDs[lang] ?? "en_IN") + "@calendar=gregorian;numbers=latn")
    }

    // MARK: UI strings

    func t(_ key: String) -> String {
        dict.ui[key] ?? appStrings[lang]?[key] ?? english.ui[key] ?? appStrings["en"]?[key] ?? key
    }

    /// `t` with `{0}`, `{1}` placeholders filled in.
    func t(_ key: String, _ args: CustomStringConvertible...) -> String {
        var out = t(key)
        for (i, arg) in args.enumerated() {
            out = out.replacingOccurrences(of: "{\(i)}", with: arg.description)
        }
        return out
    }

    func has(_ key: String) -> Bool { english.ui[key] != nil }

    // MARK: Astronomical names (port of frontend/src/i18n/astro.ts)

    private func key(_ prefix: String, _ name: String) -> String {
        let slug = name.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: "_")
        return "\(prefix)_\(slug)"
    }

    private func lookup(_ prefix: String, _ name: String?) -> String {
        guard let name, !name.isEmpty else { return name ?? "" }
        return dict.astro[key(prefix, name)] ?? name
    }

    func planet(_ name: String?) -> String { lookup("planet", name) }
    func sign(_ name: String?) -> String { lookup("sign", name) }
    func nakshatra(_ name: String?) -> String { lookup("nak", name) }
    func yoga(_ name: String?) -> String { lookup("yoga", name) }
    func karana(_ name: String?) -> String { lookup("karana", name) }
    func vara(_ name: String?) -> String { lookup("vara", name) }
    func lunarMonth(_ name: String?) -> String { lookup("month", name) }
    func direction(_ name: String?) -> String { lookup("direction", name) }
    func ayana(_ name: String?) -> String { lookup("ayana", name) }
    func gowri(_ name: String?) -> String { lookup("gowri", name) }
    func karaka(_ name: String?) -> String { lookup("karaka", name) }
    func yogam(_ name: String?) -> String { lookup("yogam", name) }
    func samvatsara(_ name: String?) -> String { name ?? "" }

    /// "Krishna Pratipada" / "Shukla Chaturdashi" / "Amavasya": paksha and
    /// ordinal are translated independently.
    func tithi(_ name: String?) -> String {
        guard let name, !name.isEmpty else { return name ?? "" }
        let parts = name.split(whereSeparator: \.isWhitespace).map(String.init)
        if parts.count == 1 { return dict.astro[key("tithi", parts[0])] ?? name }
        if let paksha = dict.astro[key("paksha", parts[0])],
           let ordinal = dict.astro[key("tithi", parts.dropFirst().joined(separator: " "))] {
            return "\(paksha) \(ordinal)"
        }
        return name
    }

    func paksha(_ name: String?) -> String {
        guard let name, !name.isEmpty else { return name ?? "" }
        let first = name.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? name
        return dict.astro[key("paksha", name)] ?? dict.astro[key("paksha", first)] ?? name
    }

    /// "Grishma (Summer)": translate the Sanskrit head, drop the English gloss.
    func ritu(_ name: String?) -> String {
        guard let name, !name.isEmpty else { return name ?? "" }
        let head = name.components(separatedBy: "(")[0].trimmingCharacters(in: .whitespaces)
        return dict.astro[key("ritu", head)] ?? name
    }

    /// Two-letter planet code for chart cells ("Su" -> "सू").
    func abbr(_ code: String) -> String {
        dict.astro["abbr_\(code.lowercased())"] ?? code
    }

    private static let signShortEN = ["Ar", "Ta", "Ge", "Cn", "Le", "Vi", "Li", "Sc", "Sg", "Cp", "Aq", "Pi"]
    static let signNames = [
        "Aries", "Taurus", "Gemini", "Cancer", "Leo", "Virgo",
        "Libra", "Scorpio", "Sagittarius", "Capricorn", "Aquarius", "Pisces",
    ]

    /// 1-based sign index -> short label.
    func signShort(_ index: Int) -> String {
        let i = index - 1
        if dict.signShort.indices.contains(i) { return dict.signShort[i] }
        return Self.signShortEN.indices.contains(i) ? Self.signShortEN[i] : ""
    }

    /// 1-based sign index -> full translated name.
    func signName(_ index: Int) -> String {
        let i = index - 1
        return Self.signNames.indices.contains(i) ? sign(Self.signNames[i]) : ""
    }

    func vargaName(_ division: Int, fallback: String) -> String {
        dict.vargaNames[String(division)] ?? fallback
    }

    func vargaSubtitle(_ division: Int, fallback: String?) -> String? {
        dict.vargaSubs[String(division)] ?? fallback
    }

    // MARK: Durations

    private static let hmsSuffix: [String: (h: String, m: String, s: String)] = [
        "hi": ("घं", "मि", "से"), "ne": ("घं", "मि", "से"), "ta": ("ம", "நி", "வி"),
        "bn": ("ঘ", "মি", "সে"), "ar": ("س", "د", "ث"), "fa": ("س", "د", "ث"),
        "zh": ("时", "分", "秒"), "ja": ("時", "分", "秒"),
    ]

    /// "10h 25m 55s" with translated unit letters.
    func hoursToHMS(_ hours: Double?) -> String {
        guard let hours else { return "-" }
        let total = Int((hours * 3600).rounded())
        let s = Self.hmsSuffix[lang] ?? ("h", "m", "s")
        return String(format: "%d%@ %02d%@ %02d%@", total / 3600, s.h, (total % 3600) / 60, s.m, total % 60, s.s)
    }
}

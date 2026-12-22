import Foundation

/// Parsing and display of the backend's ISO timestamps. Port of
/// frontend/src/lib/format.ts: Latin digits and an English AM / PM in every
/// language, month and weekday names in the app language.
enum VPDate {
    private static let withOffset: DateFormatter = make("yyyy-MM-dd'T'HH:mm:ssXXXXX")
    private static let dayOnly: DateFormatter = make("yyyy-MM-dd")

    private static func make(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = format
        return f
    }

    /// Accepts `2026-12-04T06:58:13+05:30`, fractional seconds, a trailing
    /// `Z`, and the naive form (taken as UTC) the dasha tables use.
    static func parse(_ iso: String?) -> Date? {
        guard var s = iso, s.count >= 10 else { return nil }
        if s.count == 10 { return dayOnly.date(from: s) }
        var zone = "Z"
        let tail = s.dropFirst(19)
        if let i = tail.firstIndex(where: { $0 == "+" || $0 == "-" || $0 == "Z" }) {
            zone = String(tail[i...])
        }
        var fraction = 0.0
        if tail.hasPrefix(".") {
            let digits = tail.dropFirst().prefix { $0.isNumber }
            fraction = Double("0." + digits) ?? 0
        }
        s = String(s.prefix(19)) + zone
        return withOffset.date(from: s)?.addingTimeInterval(fraction)
    }

    /// `yyyy-MM-dd` for a moment, in the given zone.
    static func dayString(_ date: Date, in tz: TimeZone) -> String {
        let f = make("yyyy-MM-dd")
        f.timeZone = tz
        return f.string(from: date)
    }

    /// Noon on a `yyyy-MM-dd` day in the given zone (noon avoids DST edges).
    static func date(day: String, in tz: TimeZone) -> Date? {
        let f = make("yyyy-MM-dd HH:mm")
        f.timeZone = tz
        return f.date(from: String(day.prefix(10)) + " 12:00")
    }

    static func calendar(in tz: TimeZone) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = tz
        return c
    }

    static func addDays(_ n: Int, to day: String, in tz: TimeZone) -> String {
        guard let d = date(day: day, in: tz),
              let moved = calendar(in: tz).date(byAdding: .day, value: n, to: d) else { return day }
        return dayString(moved, in: tz)
    }

    // A clock time is Latin digits plus a Latin meridiem. Inside right-to-left
    // text its pieces get reordered, so each one is wrapped in Unicode isolates.
    // Degrees ("12° 30' 15\"") need the same.
    static func isolate(_ s: String) -> String { "\u{2066}\(s)\u{2069}" }

    /// "06:50 AM"
    static func time(_ iso: String?, _ tz: TimeZone) -> String {
        guard let d = parse(iso) else { return "-" }
        return time(d, tz)
    }

    static func time(_ d: Date, _ tz: TimeZone) -> String {
        let f = make("hh:mm a")
        f.timeZone = tz
        return isolate(f.string(from: d))
    }

    /// "06:50 AM", with ", 5 Dec" appended when the moment is not on `day`.
    static func time(_ iso: String?, _ tz: TimeZone, day: String?, locale: Locale) -> String {
        guard let d = parse(iso) else { return "-" }
        let clock = time(d, tz)
        guard let day, dayString(d, in: tz) != day.prefix(10) else { return clock }
        return "\(clock), \(format(d, "d MMM", tz, locale))"
    }

    static func range(_ start: String?, _ end: String?, _ tz: TimeZone, day: String? = nil, locale: Locale) -> String {
        guard start != nil, end != nil else { return "-" }
        return "\(time(start, tz, day: day, locale: locale)) - \(time(end, tz, day: day, locale: locale))"
    }

    /// Localized date from a skeleton ("EEEE d MMMM y", "d MMM y", "MMMM y").
    static func format(_ d: Date, _ template: String, _ tz: TimeZone, _ locale: Locale) -> String {
        let f = DateFormatter()
        f.locale = locale
        f.timeZone = tz
        f.setLocalizedDateFormatFromTemplate(template)
        return f.string(from: d)
    }

    static func format(_ iso: String?, _ template: String, _ tz: TimeZone, _ locale: Locale) -> String {
        guard let iso else { return "-" }
        let d = iso.count == 10 ? date(day: iso, in: tz) : parse(iso)
        guard let d else { return "-" }
        return format(d, template, tz, locale)
    }

    /// Whether `now` falls inside the window.
    static func contains(_ start: String?, _ end: String?, _ now: Date) -> Bool {
        guard let s = parse(start), let e = parse(end) else { return false }
        return s <= now && now < e
    }

    /// "29/08/1995", the dasha tables' date style.
    static func numeric(_ d: Date, _ tz: TimeZone) -> String {
        let f = make("dd/MM/yyyy")
        f.timeZone = tz
        return isolate(f.string(from: d))
    }

    // Birth date and time are wall-clock values with no zone of their own
    // (the backend resolves the zone from the place). They are held as a Date
    // whose GMT fields are the wall-clock fields.

    static let gmt = TimeZone(secondsFromGMT: 0)!

    /// The wall clock showing in `tz` at `moment`, as a GMT-pinned Date.
    static func wallClock(_ moment: Date, in tz: TimeZone) -> Date {
        moment.addingTimeInterval(TimeInterval(tz.secondsFromGMT(for: moment)))
    }

    /// ("1995-08-29", "12:00") from a GMT-pinned wall-clock Date.
    static func wallParts(_ wall: Date) -> (day: String, time: String) {
        let f = make("yyyy-MM-dd HH:mm")
        let parts = f.string(from: wall).split(separator: " ")
        return (String(parts[0]), String(parts[1]))
    }

    static func wallClock(day: String, time: String) -> Date? {
        make("yyyy-MM-dd HH:mm").date(from: "\(day.prefix(10)) \(time.prefix(5))")
    }
}

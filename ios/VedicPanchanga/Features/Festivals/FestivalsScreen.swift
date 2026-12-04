import SwiftUI

/// Glyph and gradient per festival, generated from the website's
/// `lib/festivalThemes.ts`.
struct FestivalTheme: Decodable {
    var glyph: String
    var from: String
    var to: String

    private static let table: [String: FestivalTheme] = {
        guard let url = Bundle.main.url(forResource: "festival-themes", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: FestivalTheme].self, from: data)) ?? [:]
    }()

    static func of(_ id: String) -> FestivalTheme {
        if let theme = table[id] { return theme }
        if id.hasPrefix("ekadashi_") { return FestivalTheme(glyph: "🙏", from: "#0f6a5f", to: "#3fa796") }
        if id.hasSuffix("_shraddha") { return FestivalTheme(glyph: "🕯️", from: "#4e342e", to: "#8d6e63") }
        return FestivalTheme(glyph: "✨", from: "#b9531a", to: "#e08a2a")
    }

    var gradient: LinearGradient {
        LinearGradient(colors: [Color(hex: from), Color(hex: to)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension I18n {
    /// Festival name by engine id, falling back to the backend's English name.
    func festival(_ id: String, fallback: String) -> String {
        has("fest_\(id)") ? t("fest_\(id)") : fallback
    }
}

/// The year's festivals, vratas, sankrantis and eclipses for the shared place.
struct FestivalsScreen: View {
    @Environment(I18n.self) private var i18n
    @Environment(LocationStore.self) private var location

    @State private var year = 0
    @State private var state: Loadable<FestivalsResponse> = .idle
    @State private var majorOnly = true
    @State private var showPast = false

    private struct Key: Hashable { var year: Int; var place: LocationChoice }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 14) {
                HStack {
                    Button(i18n.t("festivals_year_prev"), systemImage: "chevron.backward") { year -= 1 }
                    Spacer()
                    Text(String(year)).font(.title2.weight(.semibold).monospacedDigit())
                    Spacer()
                    Button(i18n.t("festivals_year_next"), systemImage: "chevron.forward") { year += 1 }
                }
                .labelStyle(.iconOnly).buttonStyle(.bordered).buttonBorderShape(.circle)

                LoadableView(state: state, retry: { Task { await load() } }) { data in
                    content(data)
                }
                AdSlot(placement: .footer)
            }
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .pageBackground()
        .navigationTitle(i18n.t("nav_festivals"))
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { LocationButton() }
            ToolbarItem(placement: .topBarTrailing) {
                Toggle(i18n.t("festivals_major_only"), systemImage: "star", isOn: $majorOnly)
            }
        }
        .task(id: Key(year: year, place: location.choice)) {
            if year == 0 { year = VPDate.calendar(in: location.choice.timeZone).component(.year, from: .now); return }
            await load()
        }
    }

    private func load() async {
        if state.value?.year != year { state = .loading }
        let place = location.choice, y = year
        if let next = await Loadable.run({ try await APIClient.shared.festivals(place, year: y) }) { state = next }
    }

    @ViewBuilder
    private func content(_ data: FestivalsResponse) -> some View {
        let tz = TimeZone(identifier: data.location.timezone) ?? .current
        let today = VPDate.dayString(.now, in: tz)
        let all = data.festivals.filter { !majorOnly || $0.major }
        let upcoming = all.filter { $0.date >= today }
        let past = all.filter { $0.date < today }
        let hero = upcoming.first { $0.major }

        if let hero {
            FestivalHero(event: hero, tz: tz, today: today)
        }
        if !data.periods.isEmpty {
            Card(title: i18n.t("festivals_periods"), systemImage: "calendar.badge.clock") {
                ForEach(data.periods, id: \.key) { PeriodRow(period: $0, tz: tz, today: today) }
            }
        }
        if !past.isEmpty {
            Button(i18n.t(showPast ? "festivals_hide_past" : "festivals_show_past"),
                   systemImage: showPast ? "chevron.up" : "chevron.down") {
                withAnimation { showPast.toggle() }
            }
            .buttonStyle(.bordered).buttonBorderShape(.capsule)
        }
        let shown = (showPast ? past : []) + upcoming
        if shown.isEmpty {
            Text(i18n.t("festivals_none")).foregroundStyle(.secondary).padding(.vertical, 40)
        }
        ForEach(months(shown, tz), id: \.title) { month in
            Card(title: month.title) {
                ForEach(month.events, id: \.key) { event in
                    FestivalRow(event: event, tz: tz, today: today)
                    if event.key != month.events.last?.key { Divider() }
                }
            }
        }
        Text(i18n.t("festivals_location_note", location.choice.placeName))
            .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
    }

    private func months(_ events: [FestivalEvent], _ tz: TimeZone) -> [(title: String, events: [FestivalEvent])] {
        var out: [(title: String, events: [FestivalEvent])] = []
        for event in events {
            let title = VPDate.format(VPDate.date(day: event.date, in: tz) ?? .now, "MMMM y", tz, i18n.locale)
            if out.last?.title == title { out[out.count - 1].events.append(event) }
            else { out.append((title, [event])) }
        }
        return out
    }
}

/// Whole days from `today` to `day` (both `yyyy-MM-dd`).
private func daysBetween(_ today: String, _ day: String) -> Int {
    guard let a = VPDate.date(day: today, in: VPDate.gmt), let b = VPDate.date(day: day, in: VPDate.gmt) else { return 0 }
    return Int((b.timeIntervalSince(a) / 86400).rounded())
}

private extension I18n {
    func countdown(_ today: String, _ day: String) -> String? {
        let d = daysBetween(today, day)
        if d == 0 { return t("festivals_today") }
        if d == 1 { return t("festivals_tomorrow") }
        if d > 1 && d <= 60 { return t("festivals_in_days", d) }
        return nil
    }

    func timings(_ e: FestivalEvent, _ tz: TimeZone) -> [(label: String, value: String)] {
        func range(_ a: String, _ b: String) -> String { VPDate.range(a, b, tz, day: e.date, locale: locale) }
        var rows: [(String, String)] = []
        if let s = e.starts, let en = e.ends {
            let label = e.kind == "eclipse" ? "festivals_eclipse" : e.kind == "nakshatra" ? "festivals_nakshatra_span" : "festivals_tithi_span"
            rows.append((t(label), range(s, en)))
        }
        if let m = e.muhurta {
            let key = "festivals_kala_\(m.kala ?? "")"
            rows.append((t(has(key) ? key : "festivals_kala_muhurta"), range(m.start, m.end)))
        }
        if let p = e.parana { rows.append((t("festivals_parana"), range(p.start, p.end))) }
        if let i = e.instant {
            rows.append((t(e.kind == "eclipse" ? "festivals_eclipse_max" : "festivals_moment"),
                         VPDate.time(i, tz, day: e.date, locale: locale)))
        }
        return rows
    }

    /// "Shukla Dashami, Ashvina" style rule line under a festival name.
    func ruleLine(_ e: FestivalEvent) -> String? {
        let r = e.rule
        switch r.type {
        case "tithi":
            var parts = [paksha(r.paksha), tithi(r.tithi)].filter { !$0.isEmpty }.joined(separator: " ")
            if let month = r.month { parts += " · \(lunarMonth(month))" }
            if r.adhika == true { parts += " · \(t("festivals_adhika"))" }
            return parts.isEmpty ? nil : parts
        case "nakshatra":
            return [nakshatra(r.nakshatra), lunarMonth(r.month)].filter { !$0.isEmpty }.joined(separator: " · ")
        case "sankranti":
            return r.toSign.map { t("festivals_sun_enters", sign($0)) }
        case "eclipse":
            return r.eclipse.map { has("festivals_eclipse_\($0)") ? t("festivals_eclipse_\($0)") : $0 }
        default:
            return nil
        }
    }
}

private struct FestivalHero: View {
    @Environment(I18n.self) private var i18n
    let event: FestivalEvent
    let tz: TimeZone
    let today: String

    var body: some View {
        let theme = FestivalTheme.of(event.id)
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(i18n.t("festivals_next_up").uppercased()).font(.caption.weight(.bold)).opacity(0.85)
                Spacer()
                if let countdown = i18n.countdown(today, event.date) {
                    Text(countdown).font(.caption.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(.white.opacity(0.22), in: .capsule)
                }
            }
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(i18n.festival(event.id, fallback: event.name)).font(.title.bold())
                    Text(VPDate.format(VPDate.date(day: event.date, in: tz) ?? .now, "EEEE d MMMM y", tz, i18n.locale))
                        .font(.headline)
                    if let rule = i18n.ruleLine(event) { Text(rule).font(.subheadline).opacity(0.9) }
                }
                Spacer()
                Text(theme.glyph).font(.system(size: 54)).accessibilityHidden(true)
            }
            ForEach(i18n.timings(event, tz), id: \.label) { row in
                HStack(alignment: .firstTextBaseline) {
                    Text(row.label).opacity(0.85)
                    Spacer()
                    Text(row.value).fontWeight(.semibold).multilineTextAlignment(.trailing)
                }
                .font(.subheadline)
            }
        }
        .foregroundStyle(.white)
        .padding(18)
        .background(theme.gradient, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }
}

private struct PeriodRow: View {
    @Environment(I18n.self) private var i18n
    let period: FestivalPeriod
    let tz: TimeZone
    let today: String

    var body: some View {
        let theme = FestivalTheme.of(period.id)
        let live = period.start <= today && today <= period.end
        let status: String? = live
            ? i18n.t("festivals_day_of", daysBetween(period.start, today) + 1, period.days)
            : today > period.end ? i18n.t("festivals_ended") : i18n.countdown(today, period.start)
        HStack(alignment: .top, spacing: 12) {
            Capsule().fill(Color(hex: theme.from)).frame(width: 4)
            Text(theme.glyph).font(.title2).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(name).font(.subheadline.weight(.semibold))
                    Spacer()
                    if let status { Pill(text: status, tint: live ? .vpSuccess : .secondary) }
                }
                Text("\(day(period.start)) - \(day(period.end)) · \(i18n.t("festivals_period_days", period.days))")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var name: String {
        let base = i18n.festival(period.id, fallback: period.id.replacingOccurrences(of: "_", with: " ").capitalized)
        return period.month.map { "\(base) (\(i18n.lunarMonth($0)))" } ?? base
    }

    private func day(_ iso: String) -> String {
        VPDate.format(VPDate.date(day: iso, in: tz) ?? .now, "d MMM", tz, i18n.locale)
    }
}

private struct FestivalRow: View {
    @Environment(I18n.self) private var i18n
    let event: FestivalEvent
    let tz: TimeZone
    let today: String
    @State private var expanded = false

    var body: some View {
        let theme = FestivalTheme.of(event.id)
        let date = VPDate.date(day: event.date, in: tz) ?? .now
        let rows = i18n.timings(event, tz)
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.snappy) { expanded.toggle() }
            } label: {
                HStack(spacing: 12) {
                    VStack(spacing: 0) {
                        Text(VPDate.format(date, "d", tz, i18n.locale)).font(.title3.weight(.semibold).monospacedDigit())
                        Text(VPDate.format(date, "EEE", tz, i18n.locale)).font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(width: 40)
                    Text(theme.glyph).font(.title3)
                        .frame(width: 38, height: 38)
                        .background(theme.gradient.opacity(event.major ? 1 : 0.35), in: .rect(cornerRadius: 11))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(i18n.festival(event.id, fallback: event.name))
                            .font(.subheadline.weight(event.major ? .semibold : .regular))
                            .multilineTextAlignment(.leading)
                        if let rule = i18n.ruleLine(event) { Text(rule).font(.caption).foregroundStyle(.secondary) }
                    }
                    Spacer(minLength: 4)
                    if let countdown = i18n.countdown(today, event.date), daysBetween(today, event.date) <= 7 {
                        Pill(text: countdown, tint: .vpPrimary)
                    }
                    if !rows.isEmpty {
                        Image(systemName: "chevron.down").font(.caption).foregroundStyle(.tertiary)
                            .rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(rows.isEmpty)
            if expanded {
                ForEach(rows, id: \.label) { InfoRow(label: $0.label, value: $0.value) }
                if event.kind == "eclipse" {
                    Text(i18n.t("festivals_eclipse_note")).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .opacity(event.date < today ? 0.6 : 1)
    }
}

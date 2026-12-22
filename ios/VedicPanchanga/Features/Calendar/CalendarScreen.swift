import SwiftUI

/// Symbol and colour for one observance marker (port of the website's
/// `components/calendar/markers.ts`).
enum DayMarker {
    static func symbol(_ id: String) -> String {
        switch id {
        case "amavasya": "●"
        case "pournami": "○"
        case "ekadashi": "◆"
        case "pradosham": "▲"
        case "shivaratri": "☽"
        case "sankatahara_chaturthi": "◈"
        case "shashti": "✦"
        case "krittikai": "✶"
        case "thiruvathirai": "✺"
        case "ashtami": "■"
        case "navami": "□"
        default: "★"
        }
    }

    static func color(_ id: String) -> Color {
        switch id {
        case "amavasya": .primary
        case "pournami", "krittikai": .vpAmber
        case "ekadashi": .vpSuccess
        case "pradosham", "shivaratri": .vpMoon
        case "shashti": .vpDanger
        case "ashtami", "navami": .secondary
        default: .vpSun
        }
    }

    /// The names the panchang API uses for the Moon's sign. (The chart API
    /// uses the English ones in `I18n.signNames`.)
    static let signs = [
        "Mesha", "Vrishabha", "Mithuna", "Karka", "Simha", "Kanya",
        "Tula", "Vrishchika", "Dhanu", "Makara", "Kumbha", "Meena",
    ]

    /// The birth sign for which the Moon is in the 8th house while it
    /// transits `moonRashi`: the 6th sign counted from the Moon's.
    static func chandrashtama(_ moonRashi: String?) -> String? {
        guard let moonRashi, let i = signs.firstIndex(of: moonRashi) else { return nil }
        return signs[(i + 5) % 12]
    }
}

extension I18n {
    func marker(_ id: String) -> String {
        switch id {
        case "amavasya": tithi("Amavasya")
        case "pournami": tithi("Purnima")
        case "ekadashi": tithi("Ekadashi")
        case "ashtami": tithi("Ashtami")
        case "navami": tithi("Navami")
        case "krittikai": nakshatra("Krittika")
        case "thiruvathirai": nakshatra("Ardra")
        default: t("calendar_mk_\(id)")
        }
    }
}

/// Month grid with observance markers plus a summary of the selected day.
struct CalendarScreen: View {
    @Environment(I18n.self) private var i18n
    @Environment(LocationStore.self) private var location
    @Environment(AppRouter.self) private var router

    @State private var day = ""
    @State private var month: Loadable<MonthCalendarResponse> = .idle
    @State private var panchang: Loadable<PanchangData> = .idle

    private var tz: TimeZone { location.choice.timeZone }
    private var monthKey: String { String(day.prefix(7)) }

    private struct Key: Hashable { var text: String; var place: LocationChoice }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                monthHeader
                LoadableView(state: month, retry: { Task { await loadMonth() } }) { data in
                    MonthGrid(data: data, selected: $day, today: VPDate.dayString(.now, in: tz))
                    if let selected = data.days.first(where: { $0.date == day }) {
                        DayCard(day: selected, tz: TimeZone(identifier: data.location.timezone) ?? tz)
                    }
                }
                if month.value != nil {
                    LoadableView(state: panchang, retry: { Task { await loadDay() } }) { data in
                        DaySummary(data: data)
                        Button {
                            router.panchangDay = data.date
                            router.tab = .panchang
                        } label: {
                            Label(i18n.t("calendar_full_panchang"), systemImage: "arrow.forward.circle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered).controlSize(.large)
                        RasiCard(data: data)
                    }
                }
                if let data = month.value { LegendCard(markers: data.markers) }
                AdSlot(placement: .footer)
            }
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .pageBackground()
        // "Today" depends on the place: follow it when the time zone changes.
        .onChange(of: tz) { _, zone in
            if !day.isEmpty { day = VPDate.dayString(.now, in: zone) }
        }
        .navigationTitle(i18n.t("nav_calendar"))
        .toolbar { ToolbarItem(placement: .topBarLeading) { LocationButton() } }
        .task(id: Key(text: monthKey, place: location.choice)) {
            if day.isEmpty { day = VPDate.dayString(.now, in: tz); return }
            await loadMonth()
        }
        .task(id: Key(text: day, place: location.choice)) {
            if !day.isEmpty { await loadDay() }
        }
    }

    private var monthHeader: some View {
        HStack {
            Button(i18n.t("calendar_prev_month"), systemImage: "chevron.backward") { shiftMonth(-1) }
            Spacer()
            VStack(spacing: 0) {
                Text(VPDate.format(VPDate.date(day: day, in: tz) ?? .now, "MMMM y", tz, i18n.locale))
                    .font(.title3.weight(.semibold))
                if day != VPDate.dayString(.now, in: tz) {
                    Button(i18n.t("transits_today")) { day = VPDate.dayString(.now, in: tz) }
                        .font(.caption).buttonStyle(.plain).foregroundStyle(Color.vpPrimary)
                }
            }
            Spacer()
            Button(i18n.t("calendar_next_month"), systemImage: "chevron.forward") { shiftMonth(1) }
        }
        .labelStyle(.iconOnly).buttonStyle(.bordered).buttonBorderShape(.circle)
    }

    private func shiftMonth(_ step: Int) {
        let cal = VPDate.calendar(in: tz)
        guard let date = VPDate.date(day: day, in: tz), let moved = cal.date(byAdding: .month, value: step, to: date) else { return }
        day = VPDate.dayString(moved, in: tz)
    }

    private func loadMonth() async {
        let parts = monthKey.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return }
        if month.value?.month != parts[1] || month.value?.year != parts[0] {
            if month.value == nil { month = .loading }
        }
        let place = location.choice
        if let next = await Loadable.run({ try await APIClient.shared.monthCalendar(place, year: parts[0], month: parts[1]) }) {
            month = next
        }
    }

    private func loadDay() async {
        if panchang.value == nil { panchang = .loading }
        let place = location.choice, date = day
        if let next = await Loadable.run({ try await APIClient.shared.panchang(place, date: date) }) { panchang = next }
    }
}

private struct MonthGrid: View {
    @Environment(I18n.self) private var i18n
    let data: MonthCalendarResponse
    @Binding var selected: String
    let today: String

    private var weekdays: [String] {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = i18n.locale
        return cal.veryShortStandaloneWeekdaySymbols
    }

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 7)
        VStack(spacing: 4) {
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { index, name in
                    Text(name).font(.caption2.weight(.semibold))
                        .foregroundStyle(index == 0 ? Color.vpDanger : .secondary)
                }
            }
            LazyVGrid(columns: columns, spacing: 3) {
                ForEach(data.days) { day in
                    Button { selected = day.date } label: { cell(day) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(label(day))
                        .accessibilityAddTraits(day.date == selected ? .isSelected : [])
                }
            }
        }
        .padding(8)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }

    private func label(_ day: MonthCalendarDay) -> String {
        let names = day.festivals.map { i18n.festival($0.id, fallback: $0.name) } + day.markers.map(i18n.marker)
        return (["\(day.day)", i18n.tithi(day.tithi.name)] + names).joined(separator: ", ")
    }

    private func cell(_ day: MonthCalendarDay) -> some View {
        let on = day.date == selected
        let symbols = (day.festivals.isEmpty ? [] : ["festival"]) + day.markers
        return VStack(spacing: 1) {
            Text("\(day.day)")
                .font(.callout.weight(day.date == today ? .bold : .medium).monospacedDigit())
                .foregroundStyle(on ? Color.white : day.weekday == 0 ? Color.vpDanger : .primary)
            Text(i18n.tithi(day.tithi.name).split(separator: " ").last.map(String.init) ?? "")
                .font(.system(size: 8)).lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(on ? Color.white.opacity(0.9) : .secondary)
            HStack(spacing: 1) {
                ForEach(symbols.prefix(3), id: \.self) { id in
                    Text(DayMarker.symbol(id)).font(.system(size: 9))
                        .foregroundStyle(on ? Color.white : DayMarker.color(id))
                }
            }
            .frame(height: 11)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .background {
            RoundedRectangle(cornerRadius: 10)
                .fill(on ? Color.vpPrimary : day.date == today ? Color.vpPrimary.opacity(0.14) : Color.clear)
        }
        .opacity(day.inMonth ? 1 : 0.35)
        .contentShape(.rect)
    }
}

/// Festivals, observances and sunrise limbs of the selected grid day.
private struct DayCard: View {
    @Environment(I18n.self) private var i18n
    let day: MonthCalendarDay
    let tz: TimeZone

    var body: some View {
        let date = VPDate.date(day: day.date, in: tz) ?? .now
        Card(title: VPDate.format(date, "EEEE d MMMM", tz, i18n.locale), systemImage: "calendar") {
            ForEach(day.festivals, id: \.id) { festival in
                HStack(spacing: 8) {
                    Text(FestivalTheme.of(festival.id).glyph).accessibilityHidden(true)
                    Text(i18n.festival(festival.id, fallback: festival.name))
                        .font(.subheadline.weight(festival.major ? .semibold : .regular))
                }
            }
            if !day.markers.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(day.markers, id: \.self) { id in
                        Pill(text: "\(DayMarker.symbol(id)) \(i18n.marker(id))", tint: DayMarker.color(id))
                    }
                }
            }
            InfoRow(label: i18n.t("limb_tithi"), value: i18n.tithi(day.tithi.name),
                    detail: i18n.t("upto", VPDate.time(day.tithi.endsAt, tz, day: day.date, locale: i18n.locale)))
            InfoRow(label: i18n.t("limb_nakshatra"), value: i18n.nakshatra(day.nakshatra.name),
                    detail: i18n.t("upto", VPDate.time(day.nakshatra.endsAt, tz, day: day.date, locale: i18n.locale)))
            InfoRow(label: i18n.t("tamil_calendar_title"),
                    value: "\(i18n.lang == "ta" ? day.tamil.month.ta : day.tamil.month.en) \(day.tamil.date)")
        }
    }
}

/// Sun / Moon, the five limbs and the day's key windows.
private struct DaySummary: View {
    @Environment(I18n.self) private var i18n
    let data: PanchangData

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            let ctx = DayContext(tz: TimeZone(identifier: data.location.timezone) ?? .current, day: data.date,
                                 now: timeline.date, locale: i18n.locale)
            VStack(spacing: 14) {
                SunMoonCard(data: data, ctx: ctx)
                LimbsCard(data: data, ctx: ctx)
                Card(title: i18n.t("calendar_timings_title"), systemImage: "clock") {
                    let bad = data.inauspiciousTimings
                    TimeBand(title: i18n.t("muhurta_abhijit_full"), window: data.auspiciousTimings.abhijit, tint: .vpSuccess,
                             desc: i18n.t("muhurta_abhijit_desc"), emptyText: i18n.t("muhurta_abhijit_none"), ctx: ctx)
                    TimeBand(title: i18n.t("muhurta_rahu_kalam"), window: bad.rahuKalam, tint: .vpDanger,
                             desc: i18n.t("muhurta_rahu_kalam_desc"), ctx: ctx)
                    TimeBand(title: i18n.t("muhurta_yamaganda"), window: bad.yamaganda, tint: .vpDanger,
                             desc: i18n.t("muhurta_yamaganda_desc"), ctx: ctx)
                    TimeBand(title: i18n.t("muhurta_gulika"), window: bad.gulikaKalam, tint: .vpWarning,
                             desc: i18n.t("muhurta_gulika_desc"), ctx: ctx)
                    let avoid = (data.chandrabalam?.segments ?? []).compactMap { DayMarker.chandrashtama($0.rashi) }
                    if !avoid.isEmpty {
                        InfoRow(label: i18n.t("calendar_chandrashtama"),
                                value: avoid.map { i18n.sign($0) }.joined(separator: " \(i18n.arrow) "), tint: .vpDanger)
                    }
                }
            }
        }
    }
}

/// Chandrabalam by birth sign for each Moon-sign span of the day.
private struct RasiCard: View {
    @Environment(I18n.self) private var i18n
    let data: PanchangData

    var body: some View {
        let segments = data.chandrabalam?.segments ?? []
        let tz = TimeZone(identifier: data.location.timezone) ?? .current
        if !segments.isEmpty {
            Card(title: i18n.t("calendar_rasi_title"), systemImage: "moon.stars", tint: .vpMoon) {
                Text(i18n.t("calendar_rasi_sub")).font(.caption).foregroundStyle(.secondary)
                ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                    let good = Set((segment.goodRashis ?? []).compactMap(\.rashi))
                    let avoid = DayMarker.chandrashtama(segment.rashi)
                    let until = index == segments.count - 1 ? i18n.t("balam_next_sunrise")
                        : i18n.t("upto", VPDate.time(segment.endsAt, tz, day: data.date, locale: i18n.locale))
                    Text("\(i18n.t("rashi_moonsign")): \(i18n.sign(segment.rashi)) · \(until)")
                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 6) {
                        ForEach(DayMarker.signs, id: \.self) { sign in
                            let tint: Color = sign == avoid ? .vpDanger : good.contains(sign) ? .vpSuccess : .secondary
                            HStack {
                                Text(i18n.sign(sign)).font(.footnote.weight(.medium)).lineLimit(1)
                                Spacer(minLength: 2)
                                Text(i18n.t(sign == avoid ? "calendar_chandrashtama" : good.contains(sign) ? "calendar_rasi_good" : "calendar_rasi_plain"))
                                    .font(.caption2).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .padding(.horizontal, 8).padding(.vertical, 6)
                            .background(Color(.tertiarySystemFill), in: .rect(cornerRadius: 8))
                        }
                    }
                }
            }
        }
    }
}

private struct LegendCard: View {
    @Environment(I18n.self) private var i18n
    let markers: [String]

    var body: some View {
        Card(title: i18n.t("calendar_legend_title"), systemImage: "info.circle") {
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], spacing: 8) {
                ForEach(["festival"] + markers, id: \.self) { id in
                    HStack(spacing: 6) {
                        Text(DayMarker.symbol(id)).foregroundStyle(DayMarker.color(id)).frame(width: 18)
                        Text(id == "festival" ? i18n.t("nav_festivals") : i18n.marker(id)).font(.footnote)
                    }
                }
            }
            Text(i18n.t("calendar_legend_note")).font(.caption).foregroundStyle(.secondary)
        }
    }
}

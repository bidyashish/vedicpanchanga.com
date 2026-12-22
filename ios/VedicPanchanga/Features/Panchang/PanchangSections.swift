import SwiftUI

/// Every card of the daily panchang, in the website's order.
struct PanchangSections: View {
    @Environment(I18n.self) private var i18n
    var data: PanchangData
    var placeName: String
    var now: Date

    private var ctx: DayContext {
        DayContext(tz: TimeZone(identifier: data.location.timezone) ?? .current, day: data.date, now: now, locale: i18n.locale)
    }

    struct IndexEntry { var id: String; var title: String }

    /// Section ids and title keys for the jump menu.
    static func index(for data: PanchangData) -> [IndexEntry] {
        var out: [IndexEntry] = [
            .init(id: "sun-moon", title: "section_sun_moon"),
            .init(id: "limbs", title: "section_panchang_limbs"),
            .init(id: "auspicious", title: "auspicious_title"),
            .init(id: "inauspicious", title: "inauspicious_title"),
            .init(id: "rashi-nak", title: "section_rashi_nakshatra"),
            .init(id: "lagna", title: "section_lagna_kundali"),
            .init(id: "samvat", title: "section_lunar_month"),
        ]
        if data.hora != nil { out.append(.init(id: "hora", title: "hora_title")) }
        if !(data.nallaNeram ?? []).isEmpty { out.append(.init(id: "nalla", title: "nalla_neram_title")) }
        out.append(.init(id: "ritu", title: "section_ritu_ayana"))
        if data.tyajyam != nil { out.append(.init(id: "tyajyam", title: "tyajyam_title")) }
        if !(data.udayaLagna ?? []).isEmpty { out.append(.init(id: "udaya", title: "udaya_lagna_title")) }
        if data.chandrabalam != nil { out.append(.init(id: "chandrabalam", title: "chandrabalam_title")) }
        if data.tarabalam != nil { out.append(.init(id: "tarabalam", title: "tarabalam_title")) }
        if data.shoolVasa != nil { out.append(.init(id: "shool", title: "shool_vasa_title")) }
        if data.calendars != nil { out.append(.init(id: "calendars", title: "calendars_title")) }
        if data.tamilCalendar != nil { out.append(.init(id: "tamil", title: "tamil_calendar_title")) }
        if data.gowriPanchang != nil { out.append(.init(id: "gowri", title: "gowri_panchang_title")) }
        return out
    }

    var body: some View {
        let ctx = ctx
        VStack(spacing: 14) {
            PanchangHero(data: data, placeName: placeName, ctx: ctx)
            SunMoonCard(data: data, ctx: ctx).id("sun-moon")
            LimbsCard(data: data, ctx: ctx).id("limbs")
            AuspiciousCard(data: data, ctx: ctx).id("auspicious")
            InauspiciousCard(data: data, ctx: ctx).id("inauspicious")
            AdSlot(placement: .inContent)
            rashiNakshatra(ctx).id("rashi-nak")
            LagnaChartCard(data: data, placeName: placeName).id("lagna")
            lunarMonth.id("samvat")
            if let hora = data.hora {
                Card(title: i18n.t("hora_title"), systemImage: "clock") {
                    Text(i18n.t("hora_sub")).font(.caption).foregroundStyle(.secondary)
                    SegmentTable(title: i18n.t("gowri_day"), segments: hora.day, ctx: ctx, name: i18n.planet)
                    SegmentTable(title: i18n.t("gowri_night"), segments: hora.night, ctx: ctx, name: i18n.planet)
                }.id("hora")
            }
            if let nalla = data.nallaNeram, !nalla.isEmpty {
                Card(title: i18n.t("nalla_neram_title"), systemImage: "checkmark.seal", tint: .vpSuccess) {
                    Text(i18n.t("nalla_neram_sub")).font(.caption).foregroundStyle(.secondary)
                    ForEach(nalla) { window in
                        InfoRow(label: i18n.planet(window.planet), value: "\(VPDate.time(window.start, ctx.tz)) - \(VPDate.time(window.end, ctx.tz))")
                    }
                }.id("nalla")
            }
            ritu(ctx).id("ritu")
            if let tyajyam = data.tyajyam {
                TyajyamCard(tyajyam: tyajyam, tamil: data.tamilCalendar, varaName: i18n.vara(data.vara.sanskrit), ctx: ctx).id("tyajyam")
            }
            if let lagnas = data.udayaLagna, !lagnas.isEmpty {
                Card(title: i18n.t("udaya_lagna_title"), systemImage: "sunrise") {
                    Text(i18n.t("udaya_lagna_sub")).font(.caption).foregroundStyle(.secondary)
                    ForEach(lagnas) { lagna in
                        HStack {
                            Text(i18n.sign(lagna.rashi)).fontWeight(ctx.isNow(lagna.start, lagna.end) ? .bold : .medium)
                            if ctx.isNow(lagna.start, lagna.end) { NowBadge() }
                            Spacer()
                            Text(ctx.range(lagna.start, lagna.end)).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                    }
                }.id("udaya")
            }
            if let balam = data.chandrabalam {
                BalamCard(title: i18n.t("chandrabalam_title"), subtitle: i18n.t("chandrabalam_sub"), segments: balam.segments, ctx: ctx,
                          heading: { i18n.sign($0.rashi) }, items: { ($0.goodRashis ?? []).map { i18n.sign($0.rashi) } }).id("chandrabalam")
            }
            if let balam = data.tarabalam {
                BalamCard(title: i18n.t("tarabalam_title"), subtitle: i18n.t("tarabalam_sub"), segments: balam.segments, ctx: ctx,
                          heading: { i18n.nakshatra($0.nakshatra) }, items: { ($0.goodNakshatras ?? []).map { i18n.nakshatra($0.nakshatra) } }).id("tarabalam")
            }
            if let shool = data.shoolVasa {
                Card(title: i18n.t("shool_vasa_title"), systemImage: "safari") {
                    Text(i18n.t("shool_vasa_sub")).font(.caption).foregroundStyle(.secondary)
                    InfoRow(label: i18n.t("disha_shool"), value: i18n.direction(shool.dishaShool))
                    InfoRow(label: i18n.t("rahu_vasa"), value: i18n.direction(shool.rahuVasa))
                    InfoRow(label: i18n.t("chandra_vasa"), value: i18n.direction(shool.chandraVasa))
                }.id("shool")
            }
            if let cal = data.calendars { calendars(cal).id("calendars") }
            if let tamil = data.tamilCalendar { TamilCalendarCard(tamil: tamil).id("tamil") }
            if let gowri = data.gowriPanchang {
                Card(title: i18n.t("gowri_panchang_title"), systemImage: "moon.stars") {
                    Text(i18n.t("gowri_panchang_sub")).font(.caption).foregroundStyle(.secondary)
                    SegmentTable(title: i18n.t("gowri_day"), segments: gowri.day, ctx: ctx, name: i18n.gowri)
                    SegmentTable(title: i18n.t("gowri_night"), segments: gowri.night, ctx: ctx, name: i18n.gowri)
                }.id("gowri")
            }
        }
    }

    private func rashiNakshatra(_ ctx: DayContext) -> some View {
        let rn = data.rashiNakshatra
        return Card(title: i18n.t("section_rashi_nakshatra"), systemImage: "moon.circle", tint: .vpMoon) {
            TransitList(title: i18n.t("rashi_moonsign"), items: rn.moonsignSequence, tint: .vpSun, ctx: ctx) {
                i18n.sign($0.rashi ?? $0.name)
            }
            TransitList(title: i18n.t("rashi_nak_pada"), items: rn.moonNakshatraPadas, tint: .vpMoon, ctx: ctx) {
                "\(i18n.nakshatra($0.nakshatra)) \(i18n.t("col_pada")) \($0.pada ?? 0)"
            }
            Divider()
            InfoRow(label: i18n.t("rashi_sunsign"), value: i18n.sign(rn.sunsign.rashi), tint: .vpSun)
            InfoRow(label: i18n.t("rashi_surya_nak"),
                    value: "\(i18n.nakshatra(rn.suryaNakshatra.name)) · \(i18n.t("col_pada")) \(rn.suryaNakshatra.pada)",
                    detail: i18n.t("upto", ctx.time(rn.suryaNakshatra.endsAt)))
        }
    }

    private var lunarMonth: some View {
        let lm = data.lunarMonth
        let amanta = i18n.lunarMonth(lm.chandramasaAmanta)
        return Card(title: i18n.t("section_lunar_month"), systemImage: "calendar.badge.clock") {
            InfoRow(label: i18n.t("lunar_vikram"), value: "\(lm.vikramSamvat?.description ?? "-") · \(i18n.samvatsara(lm.samvatsaraVikram))")
            InfoRow(label: i18n.t("lunar_shaka"), value: "\(lm.shakaSamvat?.description ?? "-") · \(i18n.samvatsara(lm.samvatsaraShaka))")
            InfoRow(label: i18n.t("lunar_gujarati"), value: lm.gujaratiSamvat?.description ?? "-")
            InfoRow(label: i18n.t("lunar_chandramasa_purnimanta"), value: i18n.lunarMonth(lm.chandramasaPurnimanta))
            InfoRow(label: i18n.t("lunar_chandramasa_amanta"),
                    value: lm.chandramasaAdhika == true ? "\(amanta) · \(i18n.t("festivals_adhika"))" : amanta)
            InfoRow(label: i18n.t("lunar_nirayana_solar"), value: i18n.lunarMonth(lm.nirayanaSolarMonth))
            InfoRow(label: i18n.t("lunar_pravishte"), value: lm.pravishteDay?.description ?? "-")
            InfoRow(label: i18n.t("limb_paksha"), value: i18n.paksha(lm.paksha))
        }
    }

    private func ritu(_ ctx: DayContext) -> some View {
        Card(title: i18n.t("section_ritu_ayana"), systemImage: "leaf", tint: .vpSuccess) {
            InfoRow(label: i18n.t("ritu_drik_ritu"), value: i18n.ritu(data.rituAyana.drikRitu))
            InfoRow(label: i18n.t("ritu_vedic_ritu"), value: i18n.ritu(data.rituAyana.vedicRitu))
            InfoRow(label: i18n.t("ritu_drik_ayana"), value: i18n.ayana(data.rituAyana.drikAyana))
            InfoRow(label: i18n.t("ritu_vedic_ayana"), value: i18n.ayana(data.rituAyana.vedicAyana))
            InfoRow(label: i18n.t("ritu_dinamana"), value: i18n.hoursToHMS(data.sunMoon.dinamanHours))
            InfoRow(label: i18n.t("ritu_ratrimana"), value: i18n.hoursToHMS(data.sunMoon.ratrimanHours))
            InfoRow(label: i18n.t("ritu_madhyahna"), value: VPDate.time(data.sunMoon.madhyahna, ctx.tz))
        }
    }

    private func calendars(_ cal: PanchangData.Calendars) -> some View {
        func grouped(_ n: Int) -> String { n.formatted(.number.locale(Locale(identifier: "en_US"))) }
        return Card(title: i18n.t("calendars_title"), systemImage: "globe.asia.australia") {
            InfoRow(label: i18n.t("cal_kaliyuga"), value: String(cal.kaliYear))
            InfoRow(label: i18n.t("cal_kali_ahargana"), value: "\(grouped(cal.kaliAharganaDays)) \(i18n.t("cal_days"))")
            InfoRow(label: i18n.t("cal_julian_day"), value: String(format: "%.2f", cal.julianDay))
            InfoRow(label: i18n.t("cal_modified_julian"), value: grouped(cal.modifiedJulianDay))
            InfoRow(label: i18n.t("cal_rata_die"), value: grouped(cal.rataDie))
            InfoRow(label: i18n.t("cal_lahiri_ayanamsa"), value: String(format: "%.6f°", cal.ayanamshaLahiri))
            InfoRow(label: i18n.t("cal_national_civil"),
                    value: "\(i18n.lunarMonth(cal.nationalCivilDate.month)) \(cal.nationalCivilDate.day), \(cal.nationalCivilDate.shakaYear)")
            InfoRow(label: i18n.t("cal_national_nirayana"),
                    value: "\(i18n.lunarMonth(cal.nationalNirayanaDate.month)) \(cal.nationalNirayanaDate.day), \(cal.nationalNirayanaDate.shakaYear)")
        }
    }
}

/// Date, weekday and the day's headline limbs.
struct PanchangHero: View {
    @Environment(I18n.self) private var i18n
    var data: PanchangData
    var placeName: String
    var ctx: DayContext

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(i18n.t("panchang_title")).font(.caption.weight(.semibold)).foregroundStyle(Color.vpPrimary).textCase(.uppercase)
            Text(VPDate.format(data.date, "EEEEdMMMMy", ctx.tz, ctx.locale)).font(.title2.bold())
            Text("\(placeName) · \(data.location.timezone)").font(.footnote).foregroundStyle(.secondary)
            if let tithi = current(data.panchang.tithiSequence), let nak = current(data.panchang.nakshatraSequence) {
                HStack(spacing: 6) {
                    Pill(text: i18n.tithi(tithi.name), tint: .vpSun)
                    Pill(text: i18n.nakshatra(nak.name), tint: .vpAmber)
                    Pill(text: i18n.vara(data.vara.sanskrit), tint: .vpMoon)
                }
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            LinearGradient(colors: [Color.vpPrimary.opacity(0.18), Color.vpAmber.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: .rect(cornerRadius: 20)
        )
        .accessibilityElement(children: .combine)
    }

    /// The run in force right now, or the one at sunrise on another day.
    private func current(_ items: [TransitItem]) -> TransitItem? {
        items.first { item in
            guard let end = VPDate.parse(item.endsAt ?? item.end) else { return false }
            return end > ctx.now
        } ?? items.first
    }
}

struct SunMoonCard: View {
    @Environment(I18n.self) private var i18n
    var data: PanchangData
    var ctx: DayContext

    var body: some View {
        Card(title: i18n.t("section_sun_moon"), systemImage: "sun.max.fill", tint: .vpSun) {
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    tile("sunrise.fill", i18n.t("sunrise"), VPDate.time(data.sunMoon.sunrise, ctx.tz), .vpSun)
                    tile("sunset.fill", i18n.t("sunset"), VPDate.time(data.sunMoon.sunset, ctx.tz), .vpSun)
                }
                GridRow {
                    tile("moonrise.fill", i18n.t("moonrise"), ctx.time(data.sunMoon.moonrise), .vpMoon)
                    tile("moonset.fill", i18n.t("moonset"), ctx.time(data.sunMoon.moonset), .vpMoon)
                }
            }
        }
    }

    private func tile(_ icon: String, _ label: String, _ value: String, _ tint: Color) -> some View {
        // A moonset after midnight carries its date ("05:40 AM, 23 Dez."), which goes on its own line.
        let parts = value.components(separatedBy: ", ")
        return VStack(alignment: .leading, spacing: 4) {
            Label(label, systemImage: icon).font(.caption).foregroundStyle(tint)
            Text(parts[0]).font(.title3.weight(.semibold).monospacedDigit()).minimumScaleFactor(0.7).lineLimit(1)
            if parts.count > 1 {
                Text(parts[1]).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(12)
        .background(tint.opacity(0.1), in: .rect(cornerRadius: 14))
        .accessibilityElement(children: .combine)
    }
}

struct LimbsCard: View {
    @Environment(I18n.self) private var i18n
    var data: PanchangData
    var ctx: DayContext

    var body: some View {
        Card(title: i18n.t("section_panchang_limbs"), systemImage: "hand.raised.fingers.spread", tint: .vpAmber) {
            Text(i18n.t("section_panchang_limbs_sub")).font(.caption).foregroundStyle(.secondary)
            TransitList(title: i18n.t("limb_tithi"), items: data.panchang.tithiSequence, tint: .vpSun, ctx: ctx) { i18n.tithi($0.name) }
            TransitList(title: i18n.t("limb_nakshatra"), items: data.panchang.nakshatraSequence, tint: .vpAmber, ctx: ctx) { i18n.nakshatra($0.name) }
            TransitList(title: i18n.t("limb_yoga"), items: data.panchang.yogaSequence, tint: .vpMoon, ctx: ctx) { i18n.yoga($0.name) }
            TransitList(title: i18n.t("limb_karana"), items: data.panchang.karanaSequence, tint: .vpMoon, ctx: ctx) {
                let name = i18n.karana($0.name)
                return $0.isBhadra == true ? "\(name) (\(i18n.t("bhadra")))" : name
            }
            Divider()
            InfoRow(label: i18n.t("limb_vara"),
                    value: i18n.lang == "en" ? "\(data.vara.sanskrit) (\(data.vara.english))" : i18n.vara(data.vara.sanskrit), tint: .vpSun)
            InfoRow(label: i18n.t("limb_paksha"), value: i18n.paksha(data.panchang.paksha), tint: .vpMoon)
        }
    }
}

struct AuspiciousCard: View {
    @Environment(I18n.self) private var i18n
    var data: PanchangData
    var ctx: DayContext

    var body: some View {
        let a = data.auspiciousTimings
        let g = Color.vpSuccess
        Card(title: i18n.t("auspicious_title"), systemImage: "checkmark.circle.fill", tint: g) {
            TimeBand(title: i18n.t("muhurta_brahma"), window: a.brahmaMuhurta, tint: g, desc: i18n.t("muhurta_brahma_desc"), ctx: ctx)
            TimeBand(title: i18n.t("muhurta_pratah_sandhya"), window: a.pratahSandhya, tint: g, desc: i18n.t("muhurta_pratah_sandhya_desc"), ctx: ctx)
            TimeBand(title: i18n.t("muhurta_abhijit_full"), window: a.abhijit, tint: g, desc: i18n.t("muhurta_abhijit_desc"),
                     emptyText: i18n.t("muhurta_abhijit_none"), ctx: ctx)
            TimeBand(title: i18n.t("muhurta_vijay"), window: a.vijayMuhurta, tint: g, desc: i18n.t("muhurta_vijay_desc"), ctx: ctx)
            TimeBand(title: i18n.t("muhurta_godhuli"), window: a.godhuliMuhurta, tint: g, desc: i18n.t("muhurta_godhuli_desc"), ctx: ctx)
            TimeBand(title: i18n.t("muhurta_sayam_sandhya"), window: a.sayahnaSandhya, tint: g, desc: i18n.t("muhurta_sayam_sandhya_desc"), ctx: ctx)
            TimeBand(title: i18n.t("muhurta_nishita"), window: a.nishitaMuhurta, tint: g, desc: i18n.t("muhurta_nishita_desc"), ctx: ctx)
            ForEach(a.amritKalam ?? []) {
                TimeBand(title: i18n.t("muhurta_amrit_kalam"), window: $0, tint: g, desc: "\(i18n.t("muhurta_amrit_kalam_desc")) · \(i18n.nakshatra($0.nakshatra))", ctx: ctx)
            }
            ForEach(a.sarvarthaSiddhiYoga ?? []) {
                TimeBand(title: i18n.t("muhurta_sarvartha"), window: $0, tint: g, desc: "\(i18n.t("muhurta_sarvartha_desc")) · \(i18n.nakshatra($0.nakshatra))", ctx: ctx)
            }
            ForEach(a.amritaSiddhiYoga ?? []) {
                TimeBand(title: i18n.t("muhurta_amrita_siddhi"), window: $0, tint: g, desc: "\(i18n.t("muhurta_amrita_siddhi_desc")) · \(i18n.nakshatra($0.nakshatra))", ctx: ctx)
            }
            if let ravi = data.yogasExtra?.raviYoga {
                TimeBand(title: i18n.t("muhurta_ravi_yoga"), window: ravi, tint: g, desc: i18n.t("muhurta_ravi_yoga_desc"), ctx: ctx)
            }
        }
    }
}

struct InauspiciousCard: View {
    @Environment(I18n.self) private var i18n
    var data: PanchangData
    var ctx: DayContext

    var body: some View {
        let x = data.inauspiciousTimings
        let r = Color.vpDanger
        Card(title: i18n.t("inauspicious_title"), systemImage: "exclamationmark.octagon.fill", tint: r) {
            TimeBand(title: i18n.t("muhurta_rahu_kalam"), window: x.rahuKalam, tint: r, desc: i18n.t("muhurta_rahu_kalam_desc"), ctx: ctx)
            TimeBand(title: i18n.t("muhurta_yamaganda"), window: x.yamaganda, tint: .vpSun, desc: i18n.t("muhurta_yamaganda_desc"), ctx: ctx)
            TimeBand(title: i18n.t("muhurta_gulika"), window: x.gulikaKalam, tint: .secondary, desc: i18n.t("muhurta_gulika_desc"), ctx: ctx)
            ForEach(x.durMuhurtam ?? []) {
                TimeBand(title: "\(i18n.t($0.period == "night" ? "muhurta_dur_night" : "muhurta_dur")) #\($0.muhurtaNumber ?? 0)",
                         window: $0, tint: r, desc: i18n.t("muhurta_dur_desc"), ctx: ctx)
            }
            ForEach(x.bhadra ?? []) {
                TimeBand(title: i18n.t("muhurta_bhadra"), window: $0, tint: r, desc: i18n.t("muhurta_bhadra_desc"), ctx: ctx)
            }
            ForEach(x.varjyam ?? []) {
                TimeBand(title: i18n.t("muhurta_varjyam"), window: $0, tint: r, desc: "\(i18n.t("muhurta_varjyam_desc")) · \(i18n.nakshatra($0.nakshatra))", ctx: ctx)
            }
            if let gm = data.yogasExtra?.gandaMula {
                TimeBand(title: i18n.t("muhurta_ganda_mula"), window: TimeWindow(start: gm.start, end: gm.endsAt), tint: r,
                         desc: "\(i18n.t("muhurta_moon_in", i18n.nakshatra(gm.nakshatra))) · \(i18n.t("muhurta_ganda_mula_desc"))", ctx: ctx)
            }
            if let k = data.kharmas {
                TimeBand(title: i18n.t("muhurta_kharmas"), window: TimeWindow(start: k.start, end: k.end), tint: r,
                         desc: "\(i18n.t("muhurta_kharmas_sun_in", i18n.sign(k.sunSign))) · \(i18n.t("muhurta_kharmas_desc"))", ctx: ctx)
            }
        }
    }
}

struct BalamCard: View {
    @Environment(I18n.self) private var i18n
    var title: String
    var subtitle: String
    var segments: [PanchangData.BalamSegment]
    var ctx: DayContext
    var heading: (PanchangData.BalamSegment) -> String
    var items: (PanchangData.BalamSegment) -> [String]

    var body: some View {
        Card(title: title, systemImage: "sparkle", tint: .vpSuccess) {
            Text(subtitle).font(.caption).foregroundStyle(.secondary)
            ForEach(segments) { segment in
                let until = segment.id == segments.last?.id ? i18n.t("balam_next_sunrise") : i18n.t("upto", ctx.time(segment.endsAt))
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(heading(segment)) · \(until)").font(.subheadline.weight(.semibold))
                    TagCloud(items: items(segment))
                }
            }
        }
    }
}

struct TamilCalendarCard: View {
    @Environment(I18n.self) private var i18n
    var tamil: PanchangData.TamilCalendar

    var body: some View {
        // The API ships Tamil values with an English twin; the twin only helps in English.
        let en = i18n.lang == "en"
        Card(title: i18n.t("tamil_calendar_title"), systemImage: "calendar") {
            Text(i18n.t("tamil_calendar_sub")).font(.caption).foregroundStyle(.secondary)
            Text("\(tamil.tamilMonth.ta) \(tamil.tamilDate)").font(.title3.weight(.semibold))
            if tamil.nokkuNaal != nil || tamil.kariNaal == true || tamil.thaniyaNaal == true {
                FlowLayout {
                    if let n = tamil.nokkuNaal { Pill(text: "\(n.arrow) " + (en ? "\(n.ta) · \(n.en)" : n.ta), tint: .vpSun) }
                    if tamil.kariNaal == true { Pill(text: en ? "கரிநாள் · \(i18n.t("kari_naal_badge"))" : i18n.t("kari_naal_badge"), tint: .vpDanger) }
                    if tamil.thaniyaNaal == true { Pill(text: en ? "தனிய நாள் · \(i18n.t("thaniya_naal_badge"))" : i18n.t("thaniya_naal_badge"), tint: .vpDanger) }
                }
                let notes = [tamil.nokkuNaal.map { i18n.t("nokku_\($0.type)_desc") },
                             tamil.kariNaal == true ? i18n.t("kari_naal_desc") : nil,
                             tamil.thaniyaNaal == true ? i18n.t("thaniya_naal_desc") : nil].compactMap { $0 }
                Text(notes.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
            }
            InfoRow(label: i18n.t("tamil_weekday"), value: en ? "\(tamil.weekDay.ta) (\(tamil.weekDay.en))" : tamil.weekDay.ta)
            InfoRow(label: i18n.t("tamil_month_label"), value: en ? "\(tamil.tamilMonth.ta) · \(tamil.tamilMonth.en)" : tamil.tamilMonth.ta)
            InfoRow(label: i18n.t("tamil_date_label"), value: String(tamil.tamilDate))
            InfoRow(label: i18n.t("tamil_year_label"),
                    value: en ? "\(tamil.tamilYear.nameTa) · \(tamil.tamilYear.nameEn) (\(tamil.tamilYear.id)/60)" : "\(tamil.tamilYear.nameTa) (\(tamil.tamilYear.id)/60)")
        }
    }
}

struct TyajyamCard: View {
    @Environment(I18n.self) private var i18n
    var tyajyam: PanchangData.Tyajyam
    var tamil: PanchangData.TamilCalendar?
    var varaName: String
    var ctx: DayContext

    var body: some View {
        Card(title: i18n.t("tyajyam_title"), systemImage: "hourglass", tint: .vpDanger) {
            Text(i18n.t("tyajyam_sub")).font(.caption).foregroundStyle(.secondary)
            group("tyajyam_nakshatra", "tyajyam_nakshatra_desc", tyajyam.nakshatraTyajyam, .vpMoon) { i18n.nakshatra($0.nakshatra) }
            group("tyajyam_tithi", "tyajyam_tithi_desc", tyajyam.tithiTyajyam, .vpPrimary) { i18n.tithi($0.tithi) }
            group("tyajyam_vara", "tyajyam_vara_desc", tyajyam.varaTyajyam.map { [$0] }, .vpWarning) { _ in varaName }
            group("amritadi_title", "amritadi_sub", tyajyam.amritadiYogam, .vpSuccess,
                  dot: { ["Amrita", "Siddha"].contains($0.yogam ?? "") ? .vpSuccess : .vpDanger }) {
                "\(i18n.nakshatra($0.nakshatra)) · \(i18n.t("amritadi_\(($0.yogam ?? "").lowercased())"))"
            }
            group("tyajyam_lagna", "tyajyam_lagna_desc", tyajyam.lagnaTyajyam, .vpDanger) {
                "\(i18n.sign($0.sign)) (\(i18n.t("tyajyam_lagna_\($0.position ?? "")")))"
            }
            group("tyajyam_karana", "tyajyam_karana_desc", tyajyam.karanaTyajyam, .vpSun) { i18n.karana($0.karana) }
            group("tyajyam_tithi_lagna", "tyajyam_tithi_lagna_desc", tyajyam.tithiLagnaTyajyam, .vpAmber) {
                "\(i18n.tithi($0.tithi)) + \(i18n.sign($0.sign))"
            }
            group("tyajyam_dosha", "tyajyam_dosha_desc", tyajyam.doshaTyajyam, .secondary) { i18n.t("dosha_\($0.dosha ?? "")") }
            group("tyajyam_gowri", "tyajyam_gowri_desc", tyajyam.gowriTyajyam, .vpDanger) {
                "\(i18n.gowri($0.name)) · \(i18n.t($0.period == "day" ? "gowri_day" : "gowri_night"))"
            }
            if let avoid = tyajyam.tamilMonthAvoidables {
                let month = tamil.map { " · " + (i18n.lang == "ta" ? $0.tamilMonth.ta : $0.tamilMonth.en) } ?? ""
                header(i18n.t("tyajyam_tamil_month") + month, i18n.t("tyajyam_tamil_month_desc"), avoid.windows.count, .vpPrimary)
                Group {
                    Text(avoid.avoidTithis.map { i18n.tithi($0) }.joined(separator: ", "))
                    Text(avoid.avoidNakshatras.map { i18n.nakshatra($0) }.joined(separator: ", "))
                    Text(avoid.avoidLagnas.map { i18n.sign($0) }.joined(separator: ", "))
                }
                .font(.caption).foregroundStyle(.secondary)
                ForEach(avoid.windows) { w in
                    row(w, .vpPrimary, w.kind == "tithi" ? i18n.tithi(w.name) : w.kind == "nakshatra" ? i18n.nakshatra(w.name) : i18n.sign(w.name))
                }
            }
            Text("\(i18n.t("tyajyam_note")) · \(ctx.tz.identifier)").font(.caption2).foregroundStyle(.secondary)
        }
    }

    private func header(_ title: String, _ subtitle: String, _ count: Int, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Divider().padding(.bottom, 6)
            HStack {
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                Text(String(count)).font(.caption.weight(.bold).monospacedDigit())
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background(tint.opacity(0.15), in: .capsule).foregroundStyle(tint)
            }
            Text(subtitle).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func row(_ w: TimeWindow, _ tint: Color, _ label: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle().fill(tint).frame(width: 7, height: 7)
            VStack(alignment: .leading, spacing: 1) {
                Text(ctx.range(w.start, w.end)).font(.callout.monospacedDigit())
                if !label.isEmpty { Text(label).font(.caption).foregroundStyle(.secondary) }
            }
            if ctx.isNow(w.start, w.end) { NowBadge() }
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ subtitle: String, _ windows: [TimeWindow]?, _ tint: Color,
                       dot: ((TimeWindow) -> Color)? = nil, label: @escaping (TimeWindow) -> String) -> some View {
        let windows = windows ?? []
        header(i18n.t(title), i18n.t(subtitle), windows.count, tint)
        if windows.isEmpty {
            Text(i18n.t("tyajyam_none")).font(.caption).foregroundStyle(.secondary)
        } else {
            ForEach(windows) { row($0, dot?($0) ?? tint, label($0)) }
        }
    }
}

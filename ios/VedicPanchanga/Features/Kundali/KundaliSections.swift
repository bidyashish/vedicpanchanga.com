import SwiftUI

extension Planet {
    /// Dignity key, strongest first; falls back to the 5-fold friendship with the sign lord.
    func dignityKey(_ friendships: Friendships?) -> String? {
        if abbr == "As" { return nil }
        if exalted == true { return "dignity_exalted" }
        if moolatrikona == true { return "dignity_moola" }
        if ownSign == true { return "dignity_own" }
        if debilitated == true { return "dignity_debilitated" }
        return Self.friendKey(friendships?.composite[name]?[signLord])
    }

    static func friendKey(_ code: String?) -> String? {
        switch code {
        case "GF": "dignity_great_friend"
        case "F": "dignity_friend"
        case "N": "dignity_neutral"
        case "E": "dignity_enemy"
        case "GE": "dignity_great_enemy"
        default: nil
        }
    }

    static func dignityTint(_ key: String?) -> Color {
        switch key {
        case "dignity_exalted", "dignity_moola", "dignity_own", "dignity_great_friend", "dignity_friend": .vpSuccess
        case "dignity_debilitated", "dignity_enemy", "dignity_great_enemy": .vpDanger
        default: .secondary
        }
    }

    /// Status badges (retrograde, combust, vargottama ...), with a tint each.
    @MainActor
    func badges(_ i18n: I18n, long: Bool = false) -> [(text: String, tint: Color)] {
        var out: [(String, Color)] = []
        func with(_ key: String, _ other: String?) -> String {
            guard let other, !other.isEmpty else { return i18n.t(key) }
            return "\(i18n.t(key)) (\(i18n.planet(other)))"
        }
        if retrograde { out.append((i18n.t(long ? "pd_retrograde" : "pill_retrograde"), .vpWarning)) }
        if combust == true { out.append((i18n.t(long ? "pd_combust" : "pill_combust"), .vpDanger)) }
        if vargottama == true { out.append((i18n.t("pd_vargottama"), .vpSuccess)) }
        if digbala == true { out.append((i18n.t("pd_digbala"), .vpSuccess)) }
        if pushkaraBhaga == true { out.append((i18n.t("pd_pushkara_bhaga"), .vpSuccess)) }
        if pushkaraNavamsa == true { out.append((i18n.t("pd_pushkara_navamsa"), .vpSuccess)) }
        if neechaBhanga == true { out.append((i18n.t("pd_neecha_bhanga"), .vpSuccess)) }
        if parivartana == true { out.append((with("pd_parivartana", parivartanaWith), .vpViolet)) }
        if mrityuBhaga == true { out.append((i18n.t("pd_mrityu_bhaga"), .vpDanger)) }
        if gandanta == true { out.append((i18n.t("pd_gandanta"), .vpDanger)) }
        if grahaYuddha == true { out.append((with("pd_graha_yuddha", grahaYuddhaWith), .vpDanger)) }
        return out
    }
}

// MARK: Planets

struct PlanetsSection: View {
    @Environment(I18n.self) private var i18n
    let chart: ChartData
    var hideOuter: Bool
    var onSelect: (String) -> Void

    private var rows: [Planet] {
        [chart.ascendant] + chart.planetsData.filter { !hideOuter || !ChartDecor.outer.contains($0.abbr) }
    }

    var body: some View {
        Card(title: i18n.t("graha_positions"), systemImage: "circle.hexagongrid") {
            ForEach(Array(rows.enumerated()), id: \.element.abbr) { index, planet in
                if index > 0 { Divider() }
                Button { onSelect(planet.abbr) } label: { row(planet) }
                    .buttonStyle(.plain)
            }
        }
    }

    private func row(_ p: Planet) -> some View {
        let dignity = p.dignityKey(chart.friendships)
        return HStack(alignment: .top, spacing: 12) {
            Text(i18n.abbr(p.abbr))
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.planet(p.abbr))
                .frame(width: 38, height: 38)
                .background(Color.planet(p.abbr).opacity(0.13), in: .circle)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(i18n.planet(p.name)).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(i18n.sign(p.sign)) \(p.dms)").font(.subheadline.monospacedDigit())
                }
                Text("\(i18n.nakshatra(p.nakshatra)) · \(i18n.t("col_pada")) \(p.nakshatraPada) · \(i18n.t("col_nak_lord")) \(i18n.planet(p.nakshatraLord))")
                    .font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    if let house = p.house { Text("\(i18n.t("col_house")) \(house)").font(.caption).foregroundStyle(.secondary) }
                    if let dignity { Text(i18n.t(dignity)).font(.caption.weight(.medium)).foregroundStyle(Planet.dignityTint(dignity)) }
                }
                let badges = p.badges(i18n)
                if !badges.isEmpty {
                    FlowLayout(spacing: 5) {
                        ForEach(badges, id: \.text) { Pill(text: $0.text, tint: $0.tint) }
                    }
                }
            }
            Image(systemName: "chevron.forward").font(.caption).foregroundStyle(.tertiary).padding(.top, 4)
        }
        .padding(.vertical, 2)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

struct PlanetDetailSheet: View {
    @Environment(I18n.self) private var i18n
    @Environment(\.dismiss) private var dismiss
    let planet: Planet
    let chart: ChartData

    var body: some View {
        NavigationStack {
            List {
                Section(i18n.t("pd_position")) {
                    LabeledContent(i18n.t("col_sign"), value: i18n.sign(planet.sign))
                    LabeledContent(i18n.t("pd_degree"), value: VPDate.isolate(planet.dms))
                    LabeledContent(i18n.t("pd_sign_lord"), value: i18n.planet(planet.signLord))
                    LabeledContent(i18n.t("col_nakshatra"),
                                   value: "\(i18n.nakshatra(planet.nakshatra)) · \(i18n.t("col_pada")) \(planet.nakshatraPada)")
                    LabeledContent(i18n.t("pd_nakshatra_lord"), value: i18n.planet(planet.nakshatraLord))
                    if let house = planet.house { LabeledContent(i18n.t("pd_house"), value: String(house)) }
                    if let key = planet.dignityKey(chart.friendships) {
                        LabeledContent(i18n.t("col_dignity")) {
                            Text(i18n.t(key)).foregroundStyle(Planet.dignityTint(key))
                        }
                    }
                }
                if planet.abbr != "As" {
                    Section(i18n.t("pd_placements")) {
                        let badges = planet.badges(i18n, long: true)
                        if badges.isEmpty {
                            Text(i18n.t("pd_no_placements")).foregroundStyle(.secondary)
                        } else {
                            FlowLayout(spacing: 6) {
                                ForEach(badges, id: \.text) { Pill(text: $0.text, tint: $0.tint) }
                            }
                        }
                    }
                }
                if let aspects = chart.drishti?.byPlanet[planet.abbr], !aspects.details.isEmpty {
                    Section(i18n.t("pd_aspects")) {
                        ForEach(aspects.details, id: \.self) { AspectRow(aspect: $0) }
                    }
                }
                if let row = chart.friendships?.composite[planet.name] {
                    Section(i18n.t("pd_friendships")) {
                        ForEach(chart.friendships?.planets ?? [], id: \.self) { other in
                            if let key = Planet.friendKey(row[other]) {
                                LabeledContent {
                                    Text(i18n.t(key)).foregroundStyle(Planet.dignityTint(key))
                                } label: {
                                    Text(i18n.planet(other)).foregroundStyle(Planets.color(name: other))
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(i18n.planet(planet.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(i18n.t("pd_close"), systemImage: "xmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct AspectRow: View {
    @Environment(I18n.self) private var i18n
    let aspect: AspectDetail

    static func strengthKey(_ strength: Double) -> String {
        switch strength {
        case ..<26: "drishti_weak"
        case ..<51: "drishti_medium"
        case ..<76: "drishti_strong"
        default: "drishti_full"
        }
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(i18n.t("drishti_to", "\(i18n.t("drishti_house")) \(aspect.toHouse)")) · \(i18n.signName(aspect.toSign))")
                    .font(.subheadline)
                Text(i18n.t(aspect.aspectType == "special" ? "drishti_special" : "drishti_standard"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Pill(text: i18n.t(Self.strengthKey(aspect.strength)), tint: aspect.benefic ? .vpSuccess : .vpDanger)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: Dasha

struct DashaSection: View {
    @Environment(I18n.self) private var i18n
    let chart: ChartData
    @State private var asOn = Date()

    private var tz: TimeZone { TimeZone(identifier: chart.birth.timezone) ?? VPDate.gmt }

    var body: some View {
        let path = DashaMath.path(at: asOn, chart: chart)
        let mahas = DashaMath.mahadashas(chart)
        Card(title: i18n.t("dasha_current_title"), systemImage: "hourglass") {
            DatePicker(i18n.t("dasha_as_on"), selection: $asOn, displayedComponents: [.date, .hourAndMinute])
                .font(.subheadline)
            if path.isEmpty {
                Text(i18n.t("dasha_out_of_range")).font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(path) { node in
                    Divider()
                    DashaRow(node: node, status: nil, tz: tz, showLevel: true)
                }
                if let lord = path.first?.lord, let houses = chart.dashaBenefitHouses?[lord], !houses.isEmpty {
                    Divider()
                    InfoRow(label: i18n.t("dasha_benefit_bhavas"), value: houses.map(String.init).joined(separator: ", "))
                }
            }
        }
        Card(title: i18n.t("dasha_periods_title"), systemImage: "list.bullet.indent") {
            ForEach(mahas) { node in
                DashaTreeRow(node: node, siblings: mahas, chart: chart, at: asOn, tz: tz)
            }
            Text(i18n.t("dasha_tree_caption")).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct DashaRow: View {
    @Environment(I18n.self) private var i18n
    let node: DashaNode
    var status: DashaStatus?
    var tz: TimeZone
    var showLevel = false

    private var statusLabel: (String, Color)? {
        switch status {
        case .running: (i18n.t("dasha_status_running"), .vpSuccess)
        case .current: (i18n.t("dasha_status_current"), .vpSuccess)
        case .next: (i18n.t("dasha_status_next"), .vpWarning)
        default: nil
        }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(i18n.planet(node.lord)).font(.subheadline.weight(.semibold))
                        .foregroundStyle(Planets.color(name: node.lord))
                    if showLevel { Text(i18n.t("dasha_level_\(node.level)")).font(.caption).foregroundStyle(.secondary) }
                    if let (text, tint) = statusLabel { Pill(text: text, tint: tint) }
                }
                Text("\(VPDate.numeric(node.start, tz)) - \(VPDate.numeric(node.end, tz))")
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            Spacer()
            Text(i18n.dashaDuration(node.years)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
        .opacity(status == .completed ? 0.55 : 1)
        .accessibilityElement(children: .combine)
    }
}

/// One period that expands into its sub-periods, down to level five.
struct DashaTreeRow: View {
    let node: DashaNode
    let siblings: [DashaNode]
    let chart: ChartData
    let at: Date
    let tz: TimeZone
    @State private var open = false

    var body: some View {
        let status = DashaMath.status(of: node, among: siblings, at: at)
        if node.level >= 5 {
            DashaRow(node: node, status: status, tz: tz)
        } else {
            DisclosureGroup(isExpanded: $open) {
                if open {
                    let children = DashaMath.children(of: node, chart: chart)
                    VStack(spacing: 8) {
                        ForEach(children) { child in
                            DashaTreeRow(node: child, siblings: children, chart: chart, at: at, tz: tz)
                        }
                    }
                    .padding(.leading, 10)
                    .padding(.top, 6)
                }
            } label: {
                DashaRow(node: node, status: status, tz: tz)
            }
            .tint(.secondary)
        }
    }
}

// MARK: Vargas

struct VargasSection: View {
    @Environment(I18n.self) private var i18n
    let chart: ChartData
    var prefs: ChartPrefs

    var body: some View {
        Card {
            ChartControls(prefs: prefs, allowWestern: false)
        }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 16)], spacing: 16) {
            ForEach(chart.vargaOrder, id: \.self) { division in
                if let varga = chart.varga(division) {
                    let name = i18n.vargaName(division, fallback: varga.name)
                    Card {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("D\(division) · \(name)").font(.headline)
                            if let sub = i18n.vargaSubtitle(division, fallback: varga.subtitle) {
                                Text(sub).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        HouseChart(style: prefs.style == .south ? .south : .north, houses: varga.chart, ascSign: varga.ascSign,
                                   title: name,
                                   decor: ChartDecor(degrees: varga.planetDegrees ?? [:], showDegrees: prefs.showDegrees,
                                                     hideOuter: prefs.hideOuter))
                    }
                }
            }
        }
    }
}

// MARK: Ashtakavarga

struct AshtakavargaSection: View {
    @Environment(I18n.self) private var i18n
    let chart: ChartData
    private static let order = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"]

    var body: some View {
        Card(title: i18n.t("ashtakavarga_title"), systemImage: "tablecells") {
            Text(i18n.t("ashtakavarga_sub")).font(.caption).foregroundStyle(.secondary)
            ScrollView(.horizontal) {
                Grid(horizontalSpacing: 4, verticalSpacing: 8) {
                    GridRow {
                        Text(i18n.t("th_planet")).gridColumnAlignment(.leading)
                        ForEach(1...12, id: \.self) { Text(i18n.signShort($0)) }
                        Text(i18n.t("th_total"))
                    }
                    .font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                    Divider()
                    ForEach(Self.order, id: \.self) { planet in
                        if let row = chart.ashtakavarga.bav[planet] {
                            GridRow {
                                Text(i18n.planet(planet)).foregroundStyle(Planets.color(name: planet)).fontWeight(.medium)
                                ForEach(Array(row.enumerated()), id: \.offset) { _, value in
                                    Text(String(value)).foregroundStyle(value >= 5 ? Color.vpSuccess : value <= 2 ? Color.vpDanger : .primary)
                                }
                                Text(String(row.reduce(0, +))).fontWeight(.semibold)
                            }
                        }
                    }
                    Divider()
                    GridRow {
                        Text(i18n.t("sav")).fontWeight(.bold)
                        ForEach(Array(chart.ashtakavarga.sav.enumerated()), id: \.offset) { _, value in
                            Text(String(value)).fontWeight(.semibold)
                                .foregroundStyle(value >= 30 ? Color.vpSuccess : value < 25 ? Color.vpDanger : .primary)
                        }
                        Text(String(chart.ashtakavarga.sav.reduce(0, +))).fontWeight(.bold)
                    }
                }
                .font(.footnote.monospacedDigit())
                .padding(.bottom, 8)
            }
            // Fits most phones; elsewhere the flash shows there is more to scroll to.
            .scrollIndicatorsFlash(onAppear: true)
        }
    }
}

// MARK: Drishti

struct DrishtiSection: View {
    @Environment(I18n.self) private var i18n
    let chart: ChartData
    var prefs: ChartPrefs
    @State private var focus = "Su"

    var body: some View {
        if let drishti = chart.drishti {
            let codes = chart.planetsData.map(\.abbr).filter { drishti.byPlanet[$0] != nil && (!prefs.hideOuter || !ChartDecor.outer.contains($0)) }
            let active = drishti.byPlanet[focus]
            Card(title: i18n.t("drishti_title"), systemImage: "scope") {
                NorthIndianChart(houses: chart.d1Chart, ascSign: chart.d1AscSign,
                                 decor: ChartDecor.from(chart.planetsData, ascendant: chart.ascendant, showDegrees: false, hideOuter: prefs.hideOuter),
                                 highlight: Set(active?.aspectedHouses ?? []),
                                 onSelect: { if drishti.byPlanet[$0] != nil { focus = $0 } })
                Text(i18n.t("drishti_hint")).font(.caption).foregroundStyle(.secondary)
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(codes, id: \.self) { code in
                            Button(i18n.planet(Planets.nameByAbbr[code] ?? code)) { focus = code }
                                .buttonStyle(.bordered)
                                .buttonBorderShape(.capsule)
                                .tint(code == focus ? Color.planet(code) : .secondary)
                                .fontWeight(code == focus ? .semibold : .regular)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .font(.subheadline)
            }
            if let active {
                Card {
                    HStack {
                        Text(i18n.planet(active.name)).font(.headline).foregroundStyle(Color.planet(active.abbr))
                        Spacer()
                        Pill(text: i18n.t(active.benefic ? "drishti_benefic" : "drishti_malefic"),
                             tint: active.benefic ? .vpSuccess : .vpDanger)
                    }
                    ForEach(active.details, id: \.self) { detail in
                        Divider()
                        AspectRow(aspect: detail)
                    }
                }
            }
            if !drishti.mutual.isEmpty {
                Card(title: i18n.t("drishti_mutual"), systemImage: "arrow.left.arrow.right") {
                    FlowLayout(spacing: 6) {
                        ForEach(drishti.mutual, id: \.self) { pair in
                            Pill(text: "\(i18n.planet(pair.planet1)) ↔ \(i18n.planet(pair.planet2))", tint: .vpViolet)
                        }
                    }
                }
            }
        }
    }
}

// MARK: Jaimini

struct JaiminiSection: View {
    @Environment(I18n.self) private var i18n
    let chart: ChartData
    var prefs: ChartPrefs

    var body: some View {
        if let karakas = chart.karakas, !karakas.isEmpty {
            Card(title: i18n.t("jaimini_title"), systemImage: "list.number") {
                Text(i18n.t("jaimini_subtitle")).font(.caption).foregroundStyle(.secondary)
                ForEach(karakas) { karaka in
                    Divider()
                    HStack {
                        Text(String(karaka.rank)).font(.caption.monospacedDigit()).foregroundStyle(.secondary).frame(width: 18)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(i18n.karaka(karaka.title)).font(.subheadline.weight(.medium))
                            Text(i18n.planet(karaka.planet)).font(.caption).foregroundStyle(Color.planet(karaka.planetAbbr))
                        }
                        Spacer()
                        Text("\(i18n.sign(karaka.sign)) \(karaka.dms)").font(.subheadline.monospacedDigit())
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        let style: ChartStyle = prefs.style == .south ? .south : .north
        let decor = ChartDecor(hideOuter: prefs.hideOuter)
        if let k = chart.karakamsa {
            Card(title: i18n.t("karakamsa_title"), systemImage: "square.grid.3x3") {
                HouseChart(style: style, houses: k.chart, ascSign: k.lagnaSign, title: i18n.t("karakamsa_title"), decor: decor)
            }
        }
        if let s = chart.swamsa {
            Card(title: i18n.t("swamsa_title"), systemImage: "square.grid.3x3") {
                HouseChart(style: style, houses: s.chart, ascSign: s.lagnaSign, title: i18n.t("swamsa_title"), decor: decor)
            }
        }
    }
}

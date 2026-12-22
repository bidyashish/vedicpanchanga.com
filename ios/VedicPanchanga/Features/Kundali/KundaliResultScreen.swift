import QuickLook
import SwiftUI

enum KundaliSection: String, CaseIterable, Identifiable {
    case chart, planets, dasha, vargas, ashtakavarga, drishti, jaimini
    var id: String { rawValue }
    var titleKey: String {
        switch self {
        case .chart: "nav_kundali"
        case .planets: "graha_positions"
        case .dasha: "dasha_title"
        case .vargas: "learn_vargas_title"
        case .ashtakavarga: "ashtakavarga_title"
        case .drishti: "drishti_title"
        case .jaimini: "jaimini_title"
        }
    }
}

/// Shared chart display preferences (also used by the Panchang lagna chart).
struct ChartPrefs: DynamicProperty {
    @AppStorage("vp_chart_style") var style: ChartStyle = .north
    @AppStorage("vp_chart_degrees") var showDegrees = false
    @AppStorage("vp_chart_hide_outer") var hideOuter = false
}

/// Style picker and the two display toggles.
struct ChartControls: View {
    @Environment(I18n.self) private var i18n
    var prefs: ChartPrefs
    var allowWestern = true

    var body: some View {
        VStack(spacing: 10) {
            Picker(i18n.t("chart_style"), selection: prefs.$style) {
                ForEach(ChartStyle.allCases.filter { allowWestern || $0 != .west }) {
                    Text(i18n.t($0.titleKey)).tag($0)
                }
            }
            .pickerStyle(.segmented)
            HStack {
                Toggle(i18n.t("show_degree"), isOn: prefs.$showDegrees)
                Toggle(i18n.t("hide_outer"), isOn: prefs.$hideOuter)
            }
            .toggleStyle(.button)
            .buttonBorderShape(.capsule)
            .font(.subheadline)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct KundaliResultScreen: View {
    @Environment(I18n.self) private var i18n
    @Environment(AccountStore.self) private var account
    let input: BirthInput

    @State private var chart: Loadable<ChartData> = .idle
    @State private var section: KundaliSection = .chart
    @State private var selected: Planet?
    @State private var pdfURL: URL?
    @State private var pdfBusy = false
    @State private var saveState: SaveState = .idle
    @State private var signingIn = false
    @State private var alertKey: String?
    private var prefs = ChartPrefs()

    enum SaveState { case idle, saving, saved }

    init(input: BirthInput) {
        self.input = input
        _saveState = State(initialValue: input.savedID == nil ? .idle : .saved)
    }

    private var title: String { input.name.isEmpty ? i18n.t("unnamed_native") : input.name }

    var body: some View {
        ScrollView {
            LoadableView(state: chart, retry: { Task { await load() } }) { data in
                LazyVStack(spacing: 16) {
                    switch section {
                    case .chart: ChartOverview(chart: data, input: input, title: title, prefs: prefs, onSelect: select)
                    case .planets: PlanetsSection(chart: data, hideOuter: prefs.hideOuter, onSelect: select)
                    case .dasha: DashaSection(chart: data)
                    case .vargas: VargasSection(chart: data, prefs: prefs)
                    case .ashtakavarga: AshtakavargaSection(chart: data)
                    case .drishti: DrishtiSection(chart: data, prefs: prefs)
                    case .jaimini: JaiminiSection(chart: data, prefs: prefs)
                    }
                    AdSlot(placement: .footer)
                }
                .padding(16)
            }
        }
        .pageBackground()
        .safeAreaInset(edge: .top, spacing: 0) {
            ChipBar(items: KundaliSection.allCases.map { (id: $0, title: i18n.t($0.titleKey)) }, selection: $section)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if account.enabled {
                    Button(i18n.t(saveState == .saved ? "saved_saved" : "saved_save"),
                           systemImage: saveState == .saved ? "bookmark.fill" : "bookmark") {
                        Task { await save() }
                    }
                    .disabled(saveState != .idle || chart.value == nil)
                }
                Button(i18n.t(pdfBusy ? "preparing_pdf" : "print_pdf"), systemImage: "doc.richtext") {
                    Task { await makePDF() }
                }
                .disabled(pdfBusy || chart.value == nil)
            }
        }
        .task { if chart.value == nil { await load() } }
        .sheet(item: $selected) { planet in
            if let data = chart.value { PlanetDetailSheet(planet: planet, chart: data) }
        }
        .sheet(isPresented: $signingIn) { AuthSheet(reasonKey: "auth_reason_save") }
        .quickLookPreview($pdfURL)
        .alert(i18n.t(alertKey ?? "auth_error_generic"), isPresented: Binding(get: { alertKey != nil }, set: { if !$0 { alertKey = nil } })) {
            Button(i18n.t("app_ok"), role: .cancel) {}
        }
        .overlay { if pdfBusy { ProgressView(i18n.t("preparing_pdf")).padding(20).background(.regularMaterial, in: .rect(cornerRadius: 16)) } }
    }

    private func select(_ code: String) {
        guard let data = chart.value else { return }
        selected = code == "As" ? data.ascendant : data.planetsData.first { $0.abbr == code }
    }

    private func load() async {
        chart = .loading
        if let result = await Loadable.run({ try await APIClient.shared.chart(input.request) }) { chart = result }
    }

    private func save() async {
        guard account.user != nil else { signingIn = true; return }
        saveState = .saving
        do {
            _ = try await APIClient.shared.createChart(input.savedInput(fallbackName: i18n.t("saved_name_fallback")))
            saveState = .saved
        } catch let error as APIError {
            saveState = .idle
            alertKey = error.code == "chart_limit_reached" || error.status == 403 ? "saved_limit_reached" : "auth_error_generic"
        } catch {
            saveState = .idle
            alertKey = "auth_error_generic"
        }
    }

    private func makePDF() async {
        pdfBusy = true
        defer { pdfBusy = false }
        let request = PrintPdfRequest(
            name: input.name.isEmpty ? nil : input.name, sex: input.sex.isEmpty ? nil : input.sex,
            birthDate: input.birthDate, birthTime: input.birthTime, latitude: input.place.latitude,
            longitude: input.place.longitude, timezone: input.place.timezone, placeName: input.place.placeName,
            ayanamsa: input.ayanamsa, chartStyle: prefs.style == .south ? "south" : "north", lang: i18n.lang)
        do {
            let data = try await APIClient.shared.printPDF(request)
            let safe = title.components(separatedBy: CharacterSet(charactersIn: "/\\:")).joined(separator: "-")
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(safe) - \(input.birthDate).pdf")
            try data.write(to: url, options: .atomic)
            pdfURL = url
        } catch {
            alertKey = "auth_error_generic"
        }
    }
}

/// Birth summary plus the Rashi (D1) and Navamsa (D9) charts.
struct ChartOverview: View {
    @Environment(I18n.self) private var i18n
    let chart: ChartData
    let input: BirthInput
    let title: String
    var prefs: ChartPrefs
    var onSelect: (String) -> Void

    private var tz: TimeZone { TimeZone(identifier: chart.birth.timezone) ?? VPDate.gmt }

    var body: some View {
        let asc = chart.ascendant
        Card {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.title3.weight(.semibold))
                Text("\(VPDate.format(chart.birth.localTime, "EEE d MMM y", tz, i18n.locale)) · \(VPDate.time(chart.birth.localTime, tz))")
                    .font(.subheadline)
                Text(input.place.placeName).font(.subheadline).foregroundStyle(.secondary)
            }
            Divider()
            InfoRow(label: i18n.t("lagna_caption_at"), value: "\(i18n.sign(asc.sign)) \(VPDate.isolate(asc.dms))", tint: .vpPrimary)
            InfoRow(label: i18n.t("lagna_caption_nakshatra"),
                    value: "\(i18n.nakshatra(asc.nakshatra)) · \(i18n.t("lagna_caption_pada")) \(asc.nakshatraPada)")
            InfoRow(label: i18n.t("timezone"), value: chart.birth.timezone)
            InfoRow(label: i18n.t("ayanamsa"), value: chart.birth.ayanamsaLabel,
                    detail: String(format: "%.4f°", chart.birth.ayanamsa))
            InfoRow(label: i18n.t("julian_day"), value: String(format: "%.4f", chart.birth.julianDay))
        }
        Card {
            ChartControls(prefs: prefs)
        }
        let decor = ChartDecor.from(chart.planetsData, ascendant: asc, showDegrees: prefs.showDegrees, hideOuter: prefs.hideOuter)
        Card(title: i18n.vargaName(1, fallback: "Rashi"), systemImage: "square.grid.3x3.square") {
            if prefs.style == .west {
                WesternChart(planets: prefs.hideOuter ? chart.planetsData.filter { !ChartDecor.outer.contains($0.abbr) } : chart.planetsData,
                             ascendant: asc, onSelect: onSelect)
            } else {
                HouseChart(style: prefs.style, houses: chart.d1Chart, ascSign: chart.d1AscSign,
                           title: i18n.vargaName(1, fallback: "Rashi"), decor: decor, onSelect: onSelect)
            }
            Text(i18n.t(prefs.style == .north ? "lagna_caption" : "drishti_hint")).font(.caption).foregroundStyle(.secondary)
        }
        if let d9 = chart.varga(9) {
            Card(title: i18n.vargaName(9, fallback: d9.name), systemImage: "square.grid.3x3") {
                HouseChart(style: prefs.style == .south ? .south : .north, houses: d9.chart, ascSign: d9.ascSign,
                           title: i18n.vargaName(9, fallback: d9.name),
                           decor: ChartDecor(degrees: d9.planetDegrees ?? [:], showDegrees: prefs.showDegrees, hideOuter: prefs.hideOuter),
                           onSelect: onSelect)
            }
        }
    }
}

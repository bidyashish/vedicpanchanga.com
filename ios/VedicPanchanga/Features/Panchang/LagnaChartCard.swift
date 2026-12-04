import SwiftUI

/// The sky right now over the chosen place, as a kundali chart. Anchored to
/// the current wall-clock minute rather than sunrise (at sunrise the lagna
/// always sits on the Sun's sign, which made the chart look stuck).
struct LagnaChartCard: View {
    @Environment(I18n.self) private var i18n
    let data: PanchangData
    let placeName: String
    @State private var chart: ChartData?
    @State private var failed = false
    @State private var selected: Planet?
    private var prefs = ChartPrefs()

    init(data: PanchangData, placeName: String) {
        self.data = data
        self.placeName = placeName
    }

    var body: some View {
        Card(title: i18n.t("live_chart"), systemImage: "square.grid.3x3.square") {
            if let chart {
                ChartControls(prefs: prefs)
                let select: (String) -> Void = { code in
                    selected = code == "As" ? chart.ascendant : chart.planetsData.first { $0.abbr == code }
                }
                if prefs.style == .west {
                    WesternChart(planets: prefs.hideOuter ? chart.planetsData.filter { !ChartDecor.outer.contains($0.abbr) } : chart.planetsData,
                                 ascendant: chart.ascendant, onSelect: select)
                } else {
                    HouseChart(style: prefs.style, houses: chart.d1Chart, ascSign: chart.d1AscSign,
                               title: i18n.vargaName(1, fallback: "Rashi"),
                               decor: .from(chart.planetsData, ascendant: chart.ascendant, showDegrees: prefs.showDegrees,
                                            hideOuter: prefs.hideOuter),
                               onSelect: select)
                }
                let asc = chart.ascendant
                Text("\(i18n.t("lagna_caption_at")) \(i18n.sign(asc.sign)) \(asc.dms) · \(i18n.t("lagna_caption_nakshatra")) \(i18n.nakshatra(asc.nakshatra)) · \(i18n.t("lagna_caption_pada")) \(asc.nakshatraPada)")
                    .font(.caption).foregroundStyle(.secondary)
            } else if failed {
                Text(i18n.t("chart_unavailable")).font(.subheadline).foregroundStyle(.secondary)
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 120)
            }
        }
        .task(id: data.date + placeName) { await load() }
        .sheet(item: $selected) { planet in
            if let chart { PlanetDetailSheet(planet: planet, chart: chart) }
        }
    }

    private func load() async {
        let tz = TimeZone(identifier: data.location.timezone) ?? VPDate.gmt
        let now = VPDate.wallParts(VPDate.wallClock(.now, in: tz))
        let request = CalculateRequest(birthDate: String(data.date.prefix(10)), birthTime: now.time,
                                       latitude: data.location.latitude, longitude: data.location.longitude,
                                       timezone: data.location.timezone, placeName: placeName, ayanamsa: "lahiri")
        do {
            chart = try await APIClient.shared.chart(request)
            failed = false
        } catch is CancellationError {
        } catch {
            failed = chart == nil
        }
    }
}

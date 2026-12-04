import SwiftUI

/// Scans a date range for auspicious days for a chosen purpose.
struct MuhurtaScreen: View {
    @Environment(I18n.self) private var i18n
    @Environment(LocationStore.self) private var location

    @State private var purposes: [IDLabel] = []
    @State private var purpose = "griha_pravesh"
    @State private var start = Date()
    @State private var end = Calendar.current.date(byAdding: .day, value: 30, to: .now) ?? .now
    @State private var rashi = 0
    @State private var nakshatra = 0
    @State private var state: Loadable<MuhurtaResponse> = .idle

    static let nakshatras = [
        "Ashwini", "Bharani", "Krittika", "Rohini", "Mrigashira", "Ardra", "Punarvasu", "Pushya", "Ashlesha",
        "Magha", "Purva Phalguni", "Uttara Phalguni", "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha", "Jyeshtha",
        "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana", "Dhanishta", "Shatabhisha", "Purva Bhadrapada",
        "Uttara Bhadrapada", "Revati",
    ]

    private var tz: TimeZone { location.choice.timeZone }

    private func label(_ p: IDLabel) -> String {
        let key = "muhurta_purpose_\(p.id)"
        return i18n.has(key) ? i18n.t(key) : p.label
    }

    var body: some View {
        List {
            Section {
                Picker(i18n.t("muhurta_purpose"), selection: $purpose) {
                    ForEach(purposes) { Text(label($0)).tag($0.id) }
                }
                DatePicker(i18n.t("muhurta_start_date"), selection: $start, displayedComponents: .date)
                DatePicker(i18n.t("muhurta_end_date"), selection: $end, in: start..., displayedComponents: .date)
                LocationRow()
            } footer: {
                Text(i18n.t("muhurta_subtitle"))
            }
            .environment(\.timeZone, tz)

            Section {
                Picker(i18n.t("muhurta_birth_rashi"), selection: $rashi) {
                    Text(i18n.t("muhurta_none")).tag(0)
                    ForEach(1...12, id: \.self) { Text(i18n.signName($0)).tag($0) }
                }
                Picker(i18n.t("muhurta_birth_nak"), selection: $nakshatra) {
                    Text(i18n.t("muhurta_none")).tag(0)
                    ForEach(Array(Self.nakshatras.enumerated()), id: \.offset) { index, name in
                        Text(i18n.nakshatra(name)).tag(index + 1)
                    }
                }
            } header: {
                Text(i18n.t("muhurta_native_filter"))
            } footer: {
                Text(i18n.t("muhurta_native_sub"))
            }

            Section {
                Button {
                    Task { await find() }
                } label: {
                    HStack {
                        if state.isLoading { ProgressView() }
                        Text(i18n.t(state.isLoading ? "muhurta_searching" : "muhurta_find")).fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(state.isLoading)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            switch state {
            case .idle, .loading:
                EmptyView()
            case .failed:
                Section { LoadableView(state: state, retry: { Task { await find() } }) { _ in EmptyView() } }
            case .loaded(let response):
                let zone = TimeZone(identifier: response.location?.timezone ?? "") ?? tz
                Section {
                    if response.muhurtas.isEmpty {
                        Text(i18n.t("muhurta_no_matches")).foregroundStyle(.secondary)
                    }
                    ForEach(response.muhurtas) { MuhurtaRow(result: $0, tz: zone) }
                } header: {
                    Text(i18n.t("muhurta_results"))
                } footer: {
                    Text("\(response.dateRange.daysScanned) \(i18n.t("muhurta_days_scanned")) · \(response.totalMatches) \(i18n.t("muhurta_matches_found"))")
                }
            }
        }
        .navigationTitle(i18n.t("nav_muhurta"))
        .task {
            guard purposes.isEmpty else { return }
            purposes = (try? await APIClient.shared.muhurtaPurposes()) ?? [
                IDLabel(id: "griha_pravesh", label: "Griha Pravesha"), IDLabel(id: "business", label: "Business"),
                IDLabel(id: "travel", label: "Travel"),
            ]
            if !purposes.contains(where: { $0.id == purpose }), let first = purposes.first { purpose = first.id }
        }
    }

    private func find() async {
        state = .loading
        let place = location.choice
        let request = MuhurtaRequest(
            purpose: purpose, startDate: VPDate.dayString(start, in: tz), endDate: VPDate.dayString(end, in: tz),
            latitude: place.latitude, longitude: place.longitude, timezone: place.timezone,
            birthRashiId: rashi == 0 ? nil : rashi, birthNakshatraId: nakshatra == 0 ? nil : nakshatra,
            minScore: 60, limit: 30)
        state = await Loadable.run { try await APIClient.shared.findMuhurtas(request) } ?? .idle
    }
}

private struct MuhurtaRow: View {
    @Environment(I18n.self) private var i18n
    let result: MuhurtaResult
    let tz: TimeZone
    @State private var expanded = false

    private var tint: Color { result.score >= 80 ? .vpSuccess : result.score >= 70 ? .vpAmber : .vpWarning }

    private func range(_ w: TimeWindow?) -> String {
        guard let w else { return "-" }
        return VPDate.range(w.start, w.end, tz, day: result.date, locale: i18n.locale)
    }

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            VStack(alignment: .leading, spacing: 8) {
                InfoRow(label: i18n.t("muhurta_sunrise_sunset"),
                        value: "\(VPDate.time(result.sunrise, tz)) - \(VPDate.time(result.sunset, tz))")
                if result.abhijit != nil { InfoRow(label: i18n.t("muhurta_abhijit"), value: range(result.abhijit), tint: .vpSuccess) }
                if result.rahuKalam != nil { InfoRow(label: i18n.t("muhurta_rahu"), value: range(result.rahuKalam), tint: .vpDanger) }
                InfoRow(label: i18n.t("rashi_moonsign"), value: i18n.sign(result.moonRashi))
                // Reasons and cautions are written by the backend in English.
                if !result.reasons.isEmpty {
                    Text(i18n.t("muhurta_reasons")).font(.caption.weight(.semibold)).foregroundStyle(Color.vpSuccess)
                    ForEach(result.reasons, id: \.self) { Label($0, systemImage: "checkmark").font(.caption) }
                }
                if !result.cautions.isEmpty {
                    Text(i18n.t("muhurta_cautions")).font(.caption.weight(.semibold)).foregroundStyle(Color.vpDanger)
                    ForEach(result.cautions, id: \.self) { Label($0, systemImage: "exclamationmark.triangle").font(.caption) }
                }
            }
            .padding(.vertical, 4)
        } label: {
            HStack(spacing: 12) {
                Text("\(result.score)")
                    .font(.headline.monospacedDigit()).foregroundStyle(tint)
                    .frame(width: 44, height: 44)
                    .background(tint.opacity(0.14), in: .circle)
                VStack(alignment: .leading, spacing: 2) {
                    Text(VPDate.format(VPDate.date(day: result.date, in: tz) ?? .now, "EEE d MMM y", tz, i18n.locale))
                        .font(.headline)
                    Text("\(i18n.tithi(result.tithi)) · \(i18n.nakshatra(result.nakshatra))")
                        .font(.caption).foregroundStyle(.secondary)
                    if result.muhurtaWindow != nil {
                        Text("\(i18n.t("muhurta_window")): \(range(result.muhurtaWindow))")
                            .font(.caption.monospacedDigit()).foregroundStyle(Color.vpPrimary)
                    }
                }
            }
        }
    }
}

import SwiftUI

/// Timeline of sign ingresses, nakshatra changes and retrograde stations.
struct TransitsScreen: View {
    @Environment(I18n.self) private var i18n
    @Environment(LocationStore.self) private var location

    @State private var start = Date()
    @State private var end = Calendar.current.date(byAdding: .month, value: 3, to: .now) ?? .now
    @State private var nakshatras = true
    @State private var retrograde = true
    @State private var state: Loadable<TransitsResponse> = .idle

    private var tz: TimeZone { location.choice.timeZone }
    private var loadKey: String {
        "\(VPDate.dayString(start, in: tz))|\(VPDate.dayString(end, in: tz))|\(nakshatras)|\(retrograde)|\(location.choice.hashValue)"
    }

    var body: some View {
        List {
            Section {
                DatePicker(i18n.t("transits_start"), selection: $start, displayedComponents: .date)
                DatePicker(i18n.t("transits_end"), selection: $end, in: start..., displayedComponents: .date)
                Toggle(i18n.t("transits_nakshatras"), isOn: $nakshatras)
                Toggle(i18n.t("transits_retrograde"), isOn: $retrograde)
            } footer: {
                Text(i18n.t("transits_subtitle"))
            }
            .environment(\.timeZone, tz)

            switch state {
            case .idle, .loading:
                Section { ProgressView(i18n.t("transits_loading")).frame(maxWidth: .infinity, minHeight: 120) }
            case .failed:
                Section { LoadableView(state: state, retry: { Task { await load() } }) { _ in EmptyView() } }
            case .loaded(let response):
                if response.events.isEmpty {
                    Section { Text(i18n.t("transits_no_events")).foregroundStyle(.secondary) }
                }
                let zone = TimeZone(identifier: response.timezone) ?? tz
                ForEach(months(response.events, zone), id: \.title) { month in
                    Section {
                        ForEach(month.events) { TransitRow(event: $0, tz: zone) }
                    } header: {
                        HStack {
                            Text(month.title)
                            Spacer()
                            Text("\(month.events.count) \(i18n.t("transits_events_short"))")
                        }
                    }
                }
            }
        }
        .navigationTitle(i18n.t("nav_transits"))
        .toolbar { ToolbarItem(placement: .primaryAction) { LocationButton() } }
        .task(id: loadKey) { await load() }
    }

    private func months(_ events: [TransitEvent], _ zone: TimeZone) -> [(title: String, events: [TransitEvent])] {
        var out: [(title: String, events: [TransitEvent])] = []
        for event in events {
            let title = VPDate.format(event.dateLocal, "MMMM y", zone, i18n.locale)
            if out.last?.title == title { out[out.count - 1].events.append(event) }
            else { out.append((title, [event])) }
        }
        return out
    }

    private func load() async {
        if state.value == nil { state = .loading }
        let options = APIClient.TransitOptions(nakshatras: nakshatras, retrograde: retrograde, moon: true, moonNakshatras: true)
        let result = await Loadable.run {
            try await APIClient.shared.transits(location.choice, start: VPDate.dayString(start, in: tz),
                                                end: VPDate.dayString(end, in: tz), options: options)
        }
        if let result { state = result }
    }
}

private struct TransitRow: View {
    @Environment(I18n.self) private var i18n
    let event: TransitEvent
    let tz: TimeZone

    private static let slow: Set<String> = ["Jupiter", "Saturn", "Rahu", "Ketu", "Uranus", "Neptune", "Pluto"]

    private var tint: Color {
        switch event.eventType {
        case "retrograde": .vpDanger
        case "direct": .vpSuccess
        case "sign_ingress" where Self.slow.contains(event.planet): .vpAmber
        default: .planet(event.abbr)
        }
    }

    private var summary: String {
        switch event.eventType {
        case "sign_ingress": "\(i18n.t("transits_enters")) \(i18n.sign(event.toSign))"
        case "nakshatra_ingress": "\(i18n.t("transits_enters")) \(i18n.nakshatra(event.toNakshatra)) \(i18n.t("transits_nakshatra"))"
        case "retrograde": "\(i18n.t("transits_retrogrades_in")) \(i18n.sign(event.inSign))"
        default: "\(i18n.t("transits_direct_in")) \(i18n.sign(event.inSign))"
        }
    }

    var body: some View {
        let past = (VPDate.parse(event.dateLocal) ?? .distantFuture) < .now
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(VPDate.format(event.dateLocal, "d", tz, i18n.locale)).font(.title3.weight(.semibold).monospacedDigit())
                Text(VPDate.format(event.dateLocal, "EEE", tz, i18n.locale)).font(.caption2).foregroundStyle(.secondary)
            }
            .frame(width: 40)
            Capsule().fill(tint).frame(width: 4, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Text(i18n.planet(event.planet)).fontWeight(.semibold).foregroundStyle(Color.planet(event.abbr))) \(summary)")
                    .font(.subheadline)
                Text(VPDate.time(event.dateLocal, tz)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .opacity(past ? 0.55 : 1)
        .accessibilityElement(children: .combine)
    }
}

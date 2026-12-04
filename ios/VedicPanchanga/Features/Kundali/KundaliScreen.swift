import SwiftUI

/// Everything needed to cast a chart. Date and time are wall-clock strings at
/// the birth place ("1995-08-29", "12:00"), like the website's form.
struct BirthInput: Hashable {
    var name = ""
    /// "Male", "Female" or empty.
    var sex = ""
    var birthDate: String
    var birthTime: String
    var place: LocationChoice
    var ayanamsa = "lahiri"
    /// Set when the chart was opened from the account's saved charts.
    var savedID: String?

    init(saved: SavedChart) {
        name = saved.name
        sex = saved.sex ?? ""
        birthDate = saved.birthDate
        birthTime = String(saved.birthTime.prefix(5))
        place = LocationChoice(placeName: saved.placeName, latitude: saved.latitude, longitude: saved.longitude,
                               timezone: saved.timezone)
        ayanamsa = saved.ayanamsa
        savedID = saved.id
    }

    init(name: String = "", sex: String = "", wall: Date, place: LocationChoice, ayanamsa: String = "lahiri") {
        let parts = VPDate.wallParts(wall)
        self.name = name
        self.sex = sex
        birthDate = parts.day
        birthTime = parts.time
        self.place = place
        self.ayanamsa = ayanamsa
    }

    var request: CalculateRequest {
        .init(birthDate: birthDate, birthTime: birthTime, latitude: place.latitude, longitude: place.longitude,
              timezone: place.timezone, placeName: place.placeName, ayanamsa: ayanamsa)
    }

    func savedInput(fallbackName: String) -> SavedChartInput {
        .init(name: name.isEmpty ? fallbackName : name, sex: sex.isEmpty ? nil : sex, birthDate: birthDate,
              birthTime: birthTime, latitude: place.latitude, longitude: place.longitude, timezone: place.timezone,
              placeName: place.placeName, ayanamsa: ayanamsa, notes: nil)
    }
}

/// Birth form, plus the account's saved charts when signed in.
struct KundaliScreen: View {
    @Environment(I18n.self) private var i18n
    @Environment(LocationStore.self) private var location
    @Environment(AccountStore.self) private var account

    @State private var name = ""
    @State private var sex = ""
    @State private var wall = Date()
    @State private var place: LocationChoice?
    @State private var ayanamsa = "lahiri"
    @State private var ayanamsas: [IDLabel] = []
    @State private var pickingPlace = false
    @State private var opened: BirthInput?
    @State private var saved: [SavedChart] = []
    @State private var savedLimit = 0
    @State private var savedLoading = false
    @State private var query = ""
    @State private var signingIn = false

    private var birthPlace: LocationChoice { place ?? location.choice }

    private var filtered: [SavedChart] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return saved }
        return saved.filter { $0.name.lowercased().contains(q) || $0.placeName.lowercased().contains(q) }
    }

    var body: some View {
        Form {
            Section {
                TextField(i18n.t("native_name"), text: $name)
                    .textContentType(.name)
                Picker(i18n.t("gender"), selection: $sex) {
                    Text(i18n.t("gender_unspecified")).tag("")
                    Text(i18n.t("gender_male")).tag("Male")
                    Text(i18n.t("gender_female")).tag("Female")
                }
                DatePicker(i18n.t("date_of_birth"), selection: $wall, displayedComponents: .date)
                DatePicker(i18n.t("time_of_birth"), selection: $wall, displayedComponents: .hourAndMinute)
                Button { pickingPlace = true } label: {
                    LabeledContent(i18n.t("place_of_birth")) {
                        Text(birthPlace.placeName).multilineTextAlignment(.trailing)
                    }
                }
                .tint(.primary)
                if !ayanamsas.isEmpty {
                    Picker(i18n.t("ayanamsa"), selection: $ayanamsa) {
                        ForEach(ayanamsas) { Text($0.label).tag($0.id) }
                    }
                }
            } header: {
                Text(i18n.t("birth_details"))
            } footer: {
                Text(i18n.t("enter_native_time_place"))
            }
            // The pickers edit a wall-clock value, so they must not shift it by the device zone.
            .environment(\.timeZone, VPDate.gmt)

            Section {
                Button {
                    opened = BirthInput(name: name.trimmingCharacters(in: .whitespaces), sex: sex, wall: wall,
                                        place: birthPlace, ayanamsa: ayanamsa)
                } label: {
                    Text(i18n.t("generate_kundali")).fontWeight(.semibold).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                Button(i18n.t("birth_now"), systemImage: "clock.arrow.circlepath") {
                    place = nil
                    wall = VPDate.wallClock(.now, in: location.choice.timeZone)
                }
                .accessibilityHint(i18n.t("birth_now_hint"))
            }

            if account.enabled { savedSection }
        }
        .navigationTitle(i18n.t("nav_kundali"))
        .navigationDestination(item: $opened) { KundaliResultScreen(input: $0) }
        .sheet(isPresented: $pickingPlace) { LocationPicker { place = $0 } }
        .sheet(isPresented: $signingIn) { AuthSheet(reasonKey: "auth_reason_save") }
        .task {
            if ayanamsas.isEmpty { ayanamsas = (try? await APIClient.shared.ayanamsaOptions()) ?? [] }
        }
        .task(id: account.user?.id) { await loadSaved() }
        .onChange(of: opened) { _, now in
            // Coming back from a chart: it may have been saved meanwhile.
            if now == nil { Task { await loadSaved() } }
        }
        .onAppear {
            if place == nil, name.isEmpty { wall = VPDate.wallClock(.now, in: location.choice.timeZone) }
#if DEBUG
            if UserDefaults.standard.bool(forKey: "vp_demo"), opened == nil {
                opened = BirthInput(name: "Demo", wall: VPDate.wallClock(day: "1990-05-15", time: "10:30") ?? wall,
                                    place: .newDelhi)
            }
#endif
        }
    }

    @ViewBuilder
    private var savedSection: some View {
        Section {
            if account.user == nil {
                Button(i18n.t("saved_signin_to_save"), systemImage: "person.crop.circle") { signingIn = true }
            } else if savedLoading, saved.isEmpty {
                ProgressView(i18n.t("saved_loading"))
            } else if saved.isEmpty {
                Text(i18n.t("saved_empty")).foregroundStyle(.secondary)
            } else {
                if saved.count > 5 {
                    TextField(i18n.t("saved_search"), text: $query)
                        .autocorrectionDisabled()
                }
                ForEach(filtered) { chart in
                    Button { opened = BirthInput(saved: chart) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(chart.name.isEmpty ? i18n.t("saved_name_fallback") : chart.name).foregroundStyle(.primary)
                            Text("\(chart.birthDate) \(chart.birthTime.prefix(5)) · \(chart.placeName)")
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .swipeActions {
                        Button(i18n.t("saved_delete"), systemImage: "trash", role: .destructive) {
                            Task { await delete(chart) }
                        }
                    }
                }
                if filtered.isEmpty { Text(i18n.t("saved_no_match")).foregroundStyle(.secondary) }
            }
        } header: {
            Text(i18n.t("saved_title"))
        } footer: {
            if account.user != nil, savedLimit > 0 { Text(i18n.t("saved_count", saved.count, savedLimit)) }
        }
    }

    private func loadSaved() async {
        guard account.user != nil else { saved = []; return }
        savedLoading = true
        defer { savedLoading = false }
        if let envelope = try? await APIClient.shared.charts() {
            saved = envelope.charts
            savedLimit = envelope.limit
        }
    }

    private func delete(_ chart: SavedChart) async {
        if (try? await APIClient.shared.deleteChart(chart.id)) != nil {
            saved.removeAll { $0.id == chart.id }
        }
    }
}

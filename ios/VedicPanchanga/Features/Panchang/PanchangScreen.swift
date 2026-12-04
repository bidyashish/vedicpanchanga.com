import SwiftUI

/// Daily panchang for the shared place. Port of the website's home page.
struct PanchangScreen: View {
    @Environment(I18n.self) private var i18n
    @Environment(LocationStore.self) private var location
    @Environment(AppRouter.self) private var router
    @State private var day = ""
    @State private var state: Loadable<PanchangData> = .idle
    @State private var loading = false
    @State private var jump: String?

    private var tz: TimeZone { location.choice.timeZone }

    private struct Key: Hashable { var day: String; var place: LocationChoice }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 14) {
                    DayStepper(day: $day, tz: tz)
                    LoadableView(state: state, retry: { Task { await load() } }) { data in
                        TimelineView(.periodic(from: .now, by: 60)) { context in
                            PanchangSections(data: data, placeName: location.choice.placeName, now: context.date)
                        }
                        .opacity(loading ? 0.5 : 1)
                    }
                    AdSlot(placement: .footer)
                }
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .onChange(of: jump) { _, id in
                guard let id else { return }
                withAnimation { proxy.scrollTo(id, anchor: .top) }
                jump = nil
            }
        }
        .pageBackground()
        // "Today" depends on the place: follow it when the time zone changes.
        .onChange(of: tz) { _, zone in
            if !day.isEmpty { day = VPDate.dayString(.now, in: zone) }
        }
        .navigationTitle(i18n.t("nav_panchang"))
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { LocationButton() }
            if let data = state.value {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu(i18n.t("app_sections"), systemImage: "list.bullet") {
                        ForEach(PanchangSections.index(for: data), id: \.id) { entry in
                            Button(i18n.t(entry.title)) { jump = entry.id }
                        }
                    }
                }
            }
        }
        .task(id: Key(day: day, place: location.choice)) {
            if day.isEmpty { day = VPDate.dayString(.now, in: tz); return }
            await load()
        }
        .refreshable { await load() }
        .onChange(of: router.panchangDay, initial: true) { _, wanted in
            // "Open the full Panchang for this day" from the Calendar tab.
            guard let wanted else { return }
            day = wanted
            router.panchangDay = nil
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        if state.value == nil { state = .loading }
        let place = location.choice, date = day
        if let next = await Loadable.run({ try await APIClient.shared.panchang(place, date: date) }) {
            state = next
        }
    }
}

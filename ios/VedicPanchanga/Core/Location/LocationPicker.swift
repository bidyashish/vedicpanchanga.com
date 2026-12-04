import MapKit
import SwiftUI

/// Sheet for choosing a place: search, or the device's current location.
/// Used for the shared location and for the birth place on the kundali form.
struct LocationPicker: View {
    @Environment(I18n.self) private var i18n
    @Environment(LocationStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var search = PlaceSearch()
    @State private var resolving = false

    /// Called with the chosen place. The picker does not write to the store itself.
    var onPick: (LocationChoice) -> Void

    var body: some View {
        @Bindable var search = search
        NavigationStack {
            List {
                if search.query.isEmpty {
                    Section {
                        Button {
                            Task {
                                let before = store.choice
                                await store.useCurrentLocation()
                                if store.choice != before || !store.locateFailed { onPick(store.choice); dismiss() }
                            }
                        } label: {
                            Label(i18n.t("use_my_location"), systemImage: "location.fill")
                        }
                        .disabled(store.isLocating)
                    }
                }
                Section {
                    ForEach(search.results, id: \.self) { result in
                        Button {
                            Task {
                                resolving = true
                                defer { resolving = false }
                                if let place = await search.resolve(result) { onPick(place); dismiss() }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(result.title).foregroundStyle(.primary)
                                if !result.subtitle.isEmpty {
                                    Text(result.subtitle).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .overlay { if resolving || store.isLocating { ProgressView() } }
            .searchable(text: $search.query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: i18n.t("search_city"))
            .autocorrectionDisabled()
            .navigationTitle(i18n.t("muhurta_location"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(i18n.t("pd_close"), systemImage: "xmark") { dismiss() }
                }
            }
            .alert(i18n.t("app_location_failed"), isPresented: Bindable(store).locateFailed) {
                Button(i18n.t("app_ok"), role: .cancel) {}
            }
        }
    }
}

/// Toolbar button showing the shared place; opens the picker.
struct LocationButton: View {
    @Environment(I18n.self) private var i18n
    @Environment(LocationStore.self) private var store
    @State private var showing = false

    var body: some View {
        Button { showing = true } label: {
            // An explicit stack: toolbars reduce a Label to its icon.
            HStack(spacing: 4) {
                Image(systemName: "mappin.and.ellipse")
                Text(store.choice.placeName.components(separatedBy: ",")[0]).lineLimit(1)
            }
            .font(.subheadline.weight(.medium))
        }
        .accessibilityLabel("\(i18n.t("muhurta_location")): \(store.choice.placeName)")
        .sheet(isPresented: $showing) {
            LocationPicker { store.set($0) }
        }
    }
}

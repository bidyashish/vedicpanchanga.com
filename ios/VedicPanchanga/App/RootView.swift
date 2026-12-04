import SwiftUI

enum AppTab: Hashable { case panchang, calendar, kundali, festivals, more }

/// Five tabs: the four most-used tools plus "More" for the rest. On iPad the
/// same tabs adapt into a sidebar.
struct RootView: View {
    @Environment(I18n.self) private var i18n
    @Environment(AppRouter.self) private var router

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.tab) {
            Tab(i18n.t("nav_panchang"), systemImage: "sun.horizon.fill", value: .panchang) {
                NavigationStack { PanchangScreen() }
            }
            Tab(i18n.t("nav_calendar"), systemImage: "calendar", value: .calendar) {
                NavigationStack { CalendarScreen() }
            }
            Tab(i18n.t("nav_kundali"), systemImage: "square.grid.3x3.square", value: .kundali) {
                NavigationStack { KundaliScreen() }
            }
            Tab(i18n.t("nav_festivals"), systemImage: "sparkles", value: .festivals) {
                NavigationStack { FestivalsScreen() }
            }
            Tab(i18n.t("app_more"), systemImage: "ellipsis.circle.fill", value: .more) {
                NavigationStack { MoreScreen() }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        // Rebuild on language change so every string and the layout direction refresh.
        .id(i18n.lang)
    }
}

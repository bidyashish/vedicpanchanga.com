import SwiftUI

@main
struct VedicPanchangaApp: App {
    @State private var i18n = I18n()
    @State private var location = LocationStore()
    @State private var account = AccountStore()
    @State private var premium = PremiumStore()
    @State private var router = AppRouter()
    @AppStorage("vp_theme") private var theme: AppTheme = .system

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(i18n)
                .environment(location)
                .environment(account)
                .environment(premium)
                .environment(router)
                .environment(\.layoutDirection, i18n.layoutDirection)
                // By default a line takes its direction from its first letters, so
                // an Arabic row of clock times would run left to right.
                .writingDirection(strategy: .layoutBased)
                .environment(\.locale, i18n.locale)
                .preferredColorScheme(theme.colorScheme)
                .tint(.vpPrimary)
                .task {
#if DEBUG
                    // Screenshots: `-vp_tab kundali` opens on that tab.
                    switch UserDefaults.standard.string(forKey: "vp_tab") {
                    case "calendar": router.tab = .calendar
                    case "kundali": router.tab = .kundali
                    case "festivals": router.tab = .festivals
                    case "more": router.tab = .more
                    default: break
                    }
#endif
                    await account.bootstrap()
                    await premium.start(account: account)
                }
        }
    }
}

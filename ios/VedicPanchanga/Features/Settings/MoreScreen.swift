import SwiftUI

/// The fifth tab: the remaining tools, the Learn articles, account and settings.
struct MoreScreen: View {
    @Environment(I18n.self) private var i18n
    @Environment(AccountStore.self) private var account
    @AppStorage("vp_theme") private var theme: AppTheme = .system

    @State private var debugRoute: Route?

    enum Route: Hashable {
        case muhurta, transits, frequency, account, article(String)

        @ViewBuilder var screen: some View {
            switch self {
            case .muhurta: MuhurtaScreen()
            case .transits: TransitsScreen()
            case .frequency: FrequencyScreen()
            case .account: AccountScreen()
            case .article(let slug): ArticleScreen(slug: slug)
            }
        }
    }

    var body: some View {
        List {
            Section {
                link(.muhurta, "nav_muhurta", "clock.badge.checkmark", .vpSuccess)
                link(.transits, "nav_transits", "point.topleft.down.to.point.bottomright.curvepath", .vpViolet)
                link(.frequency, "nav_frequency", "waveform", .vpMoon)
            }
            Section(i18n.t("learn_menu")) {
                ForEach(Articles.all) { article in
                    NavigationLink(value: Route.article(article.slug)) {
                        Label(i18n.t(article.title), systemImage: "book.closed")
                    }
                }
            }
            if account.enabled {
                Section {
                    NavigationLink(value: Route.account) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(i18n.t("nav_account"))
                                if let user = account.user {
                                    Text(user.email).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        } icon: {
                            Image(systemName: account.user == nil ? "person.crop.circle" : "person.crop.circle.fill")
                        }
                    }
                }
            }
            Section(i18n.t("app_settings")) {
                Picker(selection: Binding(get: { i18n.lang }, set: { i18n.setLanguage($0) })) {
                    ForEach(I18n.languages) { Text($0.label).tag($0.id) }
                } label: {
                    Label(i18n.t("app_language"), systemImage: "globe")
                }
                Picker(selection: $theme) {
                    Text(i18n.t("app_theme_system")).tag(AppTheme.system)
                    Text(i18n.t("app_theme_light")).tag(AppTheme.light)
                    Text(i18n.t("app_theme_dark")).tag(AppTheme.dark)
                } label: {
                    Label(i18n.t("app_theme"), systemImage: "circle.lefthalf.filled")
                }
                LocationRow()
            }
            Section {
                Link(destination: AppConfig.siteURL.appendingPathComponent("privacy")) {
                    Label(i18n.t("footer_privacy"), systemImage: "hand.raised")
                }
                Link(destination: AppConfig.siteURL.appendingPathComponent("terms")) {
                    Label(i18n.t("footer_terms"), systemImage: "doc.text")
                }
                LabeledContent(i18n.t("app_version"), value: AppConfig.appVersion)
            } footer: {
                Text(AppConfig.siteURL.host() ?? "")
            }
        }
        .navigationTitle(i18n.t("app_more"))
        .navigationDestination(for: Route.self) { $0.screen }
#if DEBUG
        // Screenshots: `-vp_route transits` (or an article slug) opens that screen.
        .navigationDestination(item: $debugRoute) { $0.screen }
        .task {
            guard let name = UserDefaults.standard.string(forKey: "vp_route") else { return }
            debugRoute = ["muhurta": .muhurta, "transits": .transits, "frequency": .frequency, "account": .account][name]
                ?? .article(name)
        }
#endif
    }

    private func link(_ route: Route, _ key: String, _ icon: String, _ tint: Color) -> some View {
        NavigationLink(value: route) {
            Label { Text(i18n.t(key)) } icon: { Image(systemName: icon).foregroundStyle(tint) }
        }
    }
}

/// Settings row for the shared place.
struct LocationRow: View {
    @Environment(I18n.self) private var i18n
    @Environment(LocationStore.self) private var store
    @State private var showing = false

    var body: some View {
        Button { showing = true } label: {
            LabeledContent {
                Text(store.choice.placeName).multilineTextAlignment(.trailing)
            } label: {
                Label(i18n.t("muhurta_location"), systemImage: "mappin.and.ellipse")
            }
        }
        .tint(.primary)
        .sheet(isPresented: $showing) { LocationPicker { store.set($0) } }
    }
}

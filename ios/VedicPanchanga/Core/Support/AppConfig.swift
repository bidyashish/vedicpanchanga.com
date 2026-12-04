import Foundation

/// Build-time configuration, read from Info.plist (values come from the
/// xcconfig files in ios/Config; credentials from the gitignored Secrets.xcconfig).
enum AppConfig {
    private static func string(_ key: String) -> String {
        (Bundle.main.object(forInfoDictionaryKey: key) as? String)?
            .trimmingCharacters(in: .whitespaces) ?? ""
    }

    /// Backend origin, no trailing slash. Routes live under `/api`.
    static let apiBaseURL: URL = URL(string: string("VPAPIBaseURL")) ?? URL(string: "https://vedicpanchanga.com")!
    static let apiKey: String = string("VPAPIKey")
    static let siteURL: URL = URL(string: string("VPSiteURL")) ?? URL(string: "https://vedicpanchanga.com")!

    /// Google "iOS" OAuth client id; empty hides the Google button.
    static let googleClientID: String = string("VPGoogleClientID")
    static let googleRedirectScheme: String = string("VPGoogleRedirectScheme")

    static let productMonthly: String = string("VPProductMonthly")
    static let productYearly: String = string("VPProductYearly")
    static var productIDs: [String] { [productMonthly, productYearly].filter { !$0.isEmpty } }

    static var appVersion: String { string("CFBundleShortVersionString") }
}

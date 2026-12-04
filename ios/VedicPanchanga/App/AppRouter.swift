import Observation

/// Which tab is showing; lets a link inside one tab (an article, the calendar)
/// send the user to another.
@Observable
final class AppRouter {
    var tab: AppTab = .panchang
    /// A day the Panchang tab should jump to (`yyyy-MM-dd`), consumed once.
    var panchangDay: String?

    /// Maps one of the website's paths to a tab, when it has one.
    static func tab(forPath path: String) -> AppTab? {
        switch path {
        case "/", "/panchang": .panchang
        case "/calendar": .calendar
        case "/kundali": .kundali
        case "/festivals": .festivals
        default: nil
        }
    }
}

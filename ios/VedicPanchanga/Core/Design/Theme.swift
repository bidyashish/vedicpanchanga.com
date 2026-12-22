import SwiftUI
import UIKit

/// The website's colour tokens (frontend/src/index.css), light and dark.
extension Color {
    private static func dyn(_ light: (Double, Double, Double), _ dark: (Double, Double, Double)) -> Color {
        // SwiftUI resolves colours on its background render thread during
        // animations. `@Sendable` keeps the closure off the main actor (the
        // project default), where Swift would trap on that call.
        Color(uiColor: UIColor { @Sendable traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0 / 255, green: c.1 / 255, blue: c.2 / 255, alpha: 1)
        })
    }

    static let vpPrimary = dyn((204, 82, 0), (255, 133, 51))
    static let vpSuccess = dyn((22, 163, 74), (74, 222, 128))
    static let vpDanger = dyn((220, 38, 38), (248, 113, 113))
    static let vpWarning = dyn((217, 119, 6), (251, 191, 36))
    static let vpSun = dyn((255, 102, 0), (255, 153, 85))
    static let vpMoon = dyn((30, 64, 175), (147, 179, 255))
    static let vpAmber = dyn((180, 83, 9), (245, 176, 80))
    static let vpViolet = dyn((147, 51, 234), (192, 132, 252))
    static let vpInkSoft = Color.secondary

    init(hex: String) {
        var v: UInt64 = 0
        Scanner(string: hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))).scanHexInt64(&v)
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    /// Planet colour by two-letter code (frontend/src/lib/planets.ts).
    static func planet(_ abbr: String) -> Color {
        switch abbr {
        case "Su": .vpSun
        case "Mo": .vpMoon
        case "Ma": .vpDanger
        case "Me": .vpSuccess
        case "Ju": .vpAmber
        case "Ve": .vpViolet
        case "Ur": Color(red: 56 / 255, green: 189 / 255, blue: 248 / 255)
        case "Ne": Color(red: 34 / 255, green: 197 / 255, blue: 94 / 255)
        case "Pl": .vpWarning
        case "As", "Lg": .vpPrimary
        default: .secondary
        }
    }
}

enum Planets {
    static let abbrByName: [String: String] = [
        "Sun": "Su", "Moon": "Mo", "Mars": "Ma", "Mercury": "Me", "Jupiter": "Ju", "Venus": "Ve",
        "Saturn": "Sa", "Rahu": "Ra", "Ketu": "Ke", "Uranus": "Ur", "Neptune": "Ne", "Pluto": "Pl",
        "Ascendant": "As", "Lagna": "As",
    ]
    static let nameByAbbr: [String: String] = [
        "Su": "Sun", "Mo": "Moon", "Ma": "Mars", "Me": "Mercury", "Ju": "Jupiter", "Ve": "Venus",
        "Sa": "Saturn", "Ra": "Rahu", "Ke": "Ketu", "Ur": "Uranus", "Ne": "Neptune", "Pl": "Pluto",
        "As": "Ascendant", "Lg": "Ascendant",
    ]
    static let glyph: [String: String] = [
        "Su": "☉", "Mo": "☽", "Ma": "♂", "Me": "☿", "Ju": "♃", "Ve": "♀", "Sa": "♄", "Ra": "☊", "Ke": "☋",
    ]

    static func color(name: String) -> Color { .planet(abbrByName[name] ?? "") }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

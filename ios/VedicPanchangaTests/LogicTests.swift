import Foundation
import Testing
@testable import VedicPanchanga

struct LogicTests {
    @Test func parsesBackendTimestamps() {
        #expect(VPDate.parse("2026-12-04T06:58:13+05:30") != nil)
        #expect(VPDate.parse(nil) == nil)
        #expect(VPDate.parse("not a date") == nil)
    }

    /// Sub-periods split the parent in proportion to each lord's share of the
    /// 120-year cycle, start with the parent's lord and tile it exactly.
    @Test func dashaSubdivisionTilesTheParent() {
        let start = Date(timeIntervalSince1970: 0)
        let parent = DashaNode(lord: "Venus", start: start,
                               end: start.addingTimeInterval(20 * DashaMath.yearSeconds), level: 1)
        let children = DashaMath.subdivide(parent)
        #expect(children.count == 9)
        #expect(children.first?.lord == "Venus")
        #expect(children.map(\.lord) == ["Venus", "Sun", "Moon", "Mars", "Rahu", "Jupiter", "Saturn", "Mercury", "Ketu"])
        #expect(children.first?.start == parent.start)
        #expect(abs(children.last!.end.timeIntervalSince(parent.end)) < 1)
        #expect(abs(children[0].years - 20.0 * 20 / 120) < 1e-6)
        for (a, b) in zip(children, children.dropFirst()) { #expect(abs(a.end.timeIntervalSince(b.start)) < 1e-3) }
        #expect(children.allSatisfy { $0.level == 2 })
    }

    @Test func dashaDurationParts() {
        #expect(DashaMath.durationParts(2.5) == .init(years: 2, months: 6))
        #expect(DashaMath.durationParts(0) == .init())
        #expect(DashaMath.durationParts(1.0 / 365.25) == .init(days: 1))
    }

    @Test func routerMapsWebPathsToTabs() {
        #expect(AppRouter.tab(forPath: "/kundali") == .kundali)
        #expect(AppRouter.tab(forPath: "/calendar") == .calendar)
    }

    @Test func everyLanguageBundleLoads() {
        for lang in ["en", "hi", "ta", "bn", "ne", "zh", "ja", "es", "de", "pt", "fr", "ru", "ar", "fa", "he"] {
            #expect(Bundle.main.url(forResource: lang, withExtension: "json") != nil, "missing \(lang).json")
        }
    }

    /// The panchang's days are Gregorian in every language; ar_SA alone would
    /// give Islamic months and years.
    @Test func everyLanguageShowsGregorianDatesInLatinDigits() {
        let day = VPDate.date(day: "2026-12-22", in: VPDate.gmt)!
        for lang in I18n.languages.map(\.id) + ["fa"] {
            let text = VPDate.format(day, "d MMMM y", VPDate.gmt, I18n.locale(for: lang))
            #expect(text.contains("2026") && text.contains("22"), "\(lang): \(text)")
        }
    }
}

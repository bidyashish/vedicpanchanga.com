import Foundation
import Testing
@testable import VedicPanchanga

/// Decodes real backend responses (captured from a local server for New Delhi,
/// see ios/README.md) with the app's own decoder. A renamed or retyped backend
/// field shows up here instead of as a blank screen.
struct DecodingTests {
    private final class Marker {}

    private func load<T: Decodable>(_ name: String, as type: T.Type = T.self) throws -> T {
        let url = try #require(Bundle(for: Marker.self).url(forResource: name, withExtension: "json"))
        return try APIClient.decoder.decode(T.self, from: Data(contentsOf: url))
    }

    @Test func panchang() throws {
        let data: PanchangData = try load("panchang")
        #expect(VPDate.parse(data.sunMoon.sunrise) != nil)
    }

    /// The calendar's Moon-strength card matches these names against its own list.
    @Test func moonSignsAreTheOnesTheCalendarKnows() throws {
        let data: PanchangData = try load("panchang")
        let segments = try #require(data.chandrabalam?.segments)
        #expect(!segments.isEmpty)
        for segment in segments {
            #expect(DayMarker.chandrashtama(segment.rashi) != nil, "unknown sign \(segment.rashi ?? "nil")")
            let good = (segment.goodRashis ?? []).compactMap(\.rashi)
            #expect(good.count == 6 && good.allSatisfy(DayMarker.signs.contains))
        }
        #expect(DayMarker.chandrashtama("Vrishabha") == "Tula")
    }

    @Test func chart() throws {
        let data: ChartData = try load("chart")
        #expect(data.planetsData.count >= 9)
        #expect(!DashaMath.mahadashas(data).isEmpty)
    }

    @Test func festivals() throws {
        let data: FestivalsResponse = try load("festivals")
        #expect(!data.festivals.isEmpty)
    }

    @Test func monthCalendar() throws {
        let data: MonthCalendarResponse = try load("month")
        #expect(data.days.count % 7 == 0)
    }

    @Test func transits() throws {
        let _: TransitsResponse = try load("transits")
    }

    @Test func muhurta() throws {
        let _: MuhurtaResponse = try load("muhurta")
        let purposes: [IDLabel] = try load("purposes")
        let ayanamsas: [IDLabel] = try load("ayanamsa")
        #expect(!purposes.isEmpty && !ayanamsas.isEmpty)
    }

    @Test func accountPayloads() throws {
        let user = try APIClient.decoder.decode(UserEnvelope.self, from: Data("""
        {"user": {"id": "u1", "email": "a@example.com", "name": null, "picture": null,
          "provider": "apple", "has_password": false, "created_at": "2026-12-04T00:00:00+00:00",
          "plan": "premium", "is_premium": true, "premium_until": "2027-01-04T00:00:00+00:00",
          "subscription_status": "active", "cancel_at_period_end": false, "has_billing": false,
          "billing_provider": "apple", "chart_limit": 200}}
        """.utf8)).user
        #expect(user?.billingProvider == "apple" && user?.isPremium == true)

        // A server that predates the iOS endpoints omits the Apple flags.
        let config = try APIClient.decoder.decode(AuthConfig.self, from: Data("""
        {"enabled": true, "google_client_id": null, "email_password": true, "password_reset": false,
          "billing": false, "plans": [], "free_chart_limit": 10, "premium_chart_limit": 200}
        """.utf8))
        #expect(config.enabled)
    }
}

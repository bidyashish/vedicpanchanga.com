"""Month grid behind `GET /api/month-calendar` (#108).

The vrata markers are pinned to DrikPanchang's New Delhi 2026 pages (fixture
`fixtures/drikpanchang_vratas_delhi_2026.json`); do not change the expected
dates without re-checking Drik.
"""

from __future__ import annotations

import json
from datetime import date
from pathlib import Path

import pytest

from festivals import MAX_YEAR, MIN_YEAR, compute_festivals
from month_calendar import MARKERS, compute_month_calendar

DELHI = (28.6139, 77.209, "Asia/Kolkata")
CHENNAI = (13.0827, 80.2707, "Asia/Kolkata")
FIXTURE = Path(__file__).parent / "fixtures" / "drikpanchang_vratas_delhi_2026.json"


@pytest.fixture(scope="module")
def delhi_2026():
    return [compute_month_calendar(2026, m, *DELHI) for m in range(1, 13)]


def _marked(months, marker):
    return sorted(
        d["date"]
        for cal in months
        for d in cal["days"]
        if d["in_month"] and marker in d["markers"]
    )


class TestGrid:
    @pytest.mark.parametrize("month", range(1, 13))
    def test_whole_weeks_sunday_to_saturday(self, delhi_2026, month):
        days = delhi_2026[month - 1]["days"]
        assert len(days) % 7 == 0 and 28 <= len(days) <= 42
        assert date.fromisoformat(days[0]["date"]).isoweekday() == 7
        assert date.fromisoformat(days[-1]["date"]).isoweekday() == 6
        assert [d["weekday"] for d in days[:7]] == list(range(7))
        inside = [d for d in days if d["in_month"]]
        assert inside[0]["day"] == 1
        assert all(date.fromisoformat(d["date"]).month == month for d in inside)
        # Spill-over days sit only at the two ends.
        flags = [d["in_month"] for d in days]
        assert flags.index(True) < 7 and flags[::-1].index(True) < 7

    def test_december_spills_into_next_year(self):
        cal = compute_month_calendar(2026, 12, *CHENNAI)
        assert cal["days"][0]["date"] == "2026-11-29"
        assert cal["days"][-1]["date"] == "2027-01-02"

    def test_day_fields(self):
        cal = compute_month_calendar(2026, 12, *CHENNAI)
        day = next(d for d in cal["days"] if d["date"] == "2026-12-12")
        assert day["weekday"] == 6  # Saturday
        assert day["tithi"]["name"] == "Shukla Tritiya"
        assert day["tithi"]["paksha"] == "Shukla"
        assert day["nakshatra"]["name"] == "Uttara Ashadha"
        assert day["tamil"]["month"]["en"] == "Karthigai"
        assert day["tamil"]["date"] == 27
        assert day["sunrise"] < day["sunset"]
        assert day["tithi"]["ends_at"] > day["sunrise"]

    def test_tamil_month_rolls_over_inside_the_grid(self):
        cal = compute_month_calendar(2026, 12, *CHENNAI)
        by_date = {d["date"]: d["tamil"] for d in cal["days"]}
        assert (
            by_date["2026-12-15"]["month"]["en"],
            by_date["2026-12-15"]["date"],
        ) == (
            "Karthigai",
            30,
        )
        assert (
            by_date["2026-12-16"]["month"]["en"],
            by_date["2026-12-16"]["date"],
        ) == (
            "Margazhi",
            1,
        )

    def test_kari_naal_follows_the_tamil_date(self):
        # The Dec 2026 grid runs Karthigai 14 .. Margazhi 18: Kari Naal falls
        # on Karthigai 17 and Margazhi 6, 9, 11 (tamil_calendar._KARI_NAAL).
        cal = compute_month_calendar(2026, 12, *CHENNAI)
        kari = [d["date"] for d in cal["days"] if d["tamil"]["kari_naal"]]
        assert kari == ["2026-12-02", "2026-12-21", "2026-12-24", "2026-12-26"]

    def test_markers_are_known_and_ordered(self, delhi_2026):
        order = {m: i for i, m in enumerate(MARKERS)}
        for cal in delhi_2026:
            assert cal["markers"] == list(MARKERS)
            for d in cal["days"]:
                idx = [order[m] for m in d["markers"]]
                assert idx == sorted(idx)


class TestMarkers:
    @pytest.mark.parametrize(
        "marker",
        ["pradosham", "sankatahara_chaturthi", "shivaratri", "shashti", "krittikai"],
    )
    def test_matches_drikpanchang_delhi_2026(self, delhi_2026, marker):
        expected = json.loads(FIXTURE.read_text())["markers"][marker]
        assert _marked(delhi_2026, marker) == expected

    @pytest.mark.parametrize(
        "series,marker",
        [("ekadashi", "ekadashi"), ("purnima", "pournami"), ("amavasya", "amavasya")],
    )
    def test_engine_series_become_markers(self, delhi_2026, series, marker):
        events = compute_festivals(2026, *DELHI)["festivals"]
        expected = sorted({e["date"] for e in events if e["series"] == series})
        assert _marked(delhi_2026, marker) == expected

    def test_ashtami_and_navami_follow_the_sunrise_tithi(self, delhi_2026):
        for cal in delhi_2026:
            for d in cal["days"]:
                assert ("ashtami" in d["markers"]) == (d["tithi"]["index"] in (8, 23))
                assert ("navami" in d["markers"]) == (d["tithi"]["index"] in (9, 24))

    def test_festivals_listed_on_their_day(self):
        cal = compute_month_calendar(2026, 11, *DELHI)
        diwali = next(d for d in cal["days"] if d["date"] == "2026-11-08")
        assert any(f["id"] == "diwali" and f["major"] for f in diwali["festivals"])


class TestValidation:
    def test_bounds(self):
        with pytest.raises(ValueError):
            compute_month_calendar(MIN_YEAR - 1, 1, *DELHI)
        with pytest.raises(ValueError):
            compute_month_calendar(MAX_YEAR + 1, 1, *DELHI)
        with pytest.raises(ValueError):
            compute_month_calendar(2026, 13, *DELHI)

    def test_edge_years_compute(self):
        assert compute_month_calendar(MIN_YEAR, 1, *DELHI)["days"]
        assert compute_month_calendar(MAX_YEAR, 12, *DELHI)["days"]

    def test_timezone_resolved_when_missing(self):
        cal = compute_month_calendar(2026, 12, 13.0827, 80.2707)
        assert cal["location"]["timezone"] == "Asia/Kolkata"


@pytest.mark.http
class TestMonthCalendarApi:
    def test_endpoint_shape(self, api, base_url):
        r = api.get(
            f"{base_url}/api/month-calendar",
            params={
                "year": 2026,
                "month": 12,
                "latitude": 13.0827,
                "longitude": 80.2707,
            },
        )
        assert r.status_code == 200
        body = r.json()
        assert (body["year"], body["month"]) == (2026, 12)
        assert len(body["days"]) == 35

    @pytest.mark.parametrize("params", [{"year": 1800}, {"month": 0}, {"latitude": 95}])
    def test_validation(self, api, base_url, params):
        query = {"year": 2026, "month": 12, "latitude": 13.0827, "longitude": 80.2707}
        r = api.get(f"{base_url}/api/month-calendar", params={**query, **params})
        assert r.status_code == 400

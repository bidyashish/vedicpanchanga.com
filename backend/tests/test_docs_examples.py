"""Worked examples from docs/calculations/*.md, pinned so the docs cannot drift.

These are regression anchors of THIS implementation (computed by the code and
then checked by hand in the docs), not values copied from an external almanac.
The externally verified cases live in test_balam.py, test_festivals.py and the
Kelowna cases in test_panchang_detailed.py. If a change here is intentional,
update the matching table in docs/calculations/ in the same commit (#106).

Tolerances: 1 second for instants, 1e-4 degree for longitudes.
"""

from __future__ import annotations

from datetime import datetime

import pytest

DELHI = (28.6139, 77.2090, "Asia/Kolkata")
DAY = "2026-09-17"


def _assert_time(actual: str, expected: str) -> None:
    """Instants agree to 1 second. `expected` may omit the UTC offset."""
    a = datetime.fromisoformat(actual)
    e = datetime.fromisoformat(expected)
    if e.tzinfo is None:
        e = e.replace(tzinfo=a.tzinfo)
    assert abs((a - e).total_seconds()) <= 1, f"{actual} != {expected}"


def _assert_span(span: dict, start: str, end: str) -> None:
    _assert_time(span["start"], start)
    _assert_time(span["end"], end)


@pytest.fixture(scope="module", autouse=True)
def _swiss_ephemeris(chart_module, panchang_module):
    """Pin the ephemeris the way production does.

    ayanamsa.py sets swe.set_ephe_path() at import, so every module uses the
    .se1 files. The cache is still cleared so these 1-second pins cannot be
    affected by positions another test cached under a patched ephemeris.
    """
    panchang_module._sun_moon_sid.cache_clear()


@pytest.fixture(scope="module")
def day(panchang_module) -> dict:
    return panchang_module.compute_detailed_panchang(DAY, *DELHI)


# ---------------------------------------------------------------------------
# docs/calculations/sunrise-and-sunset.md
# ---------------------------------------------------------------------------


def test_sunrise_sunset_example(day):
    sm = day["sun_moon"]
    _assert_time(sm["sunrise"], "2026-09-17T06:06:47")
    _assert_time(sm["sunset"], "2026-09-17T18:24:17")
    _assert_time(sm["next_sunrise"], "2026-09-18T06:07:16")
    _assert_time(sm["moonrise"], "2026-09-17T12:01:09")
    _assert_time(sm["moonset"], "2026-09-17T22:03:15")
    _assert_time(sm["madhyahna"], "2026-09-17T12:15:32")
    assert sm["dinaman_hours"] == pytest.approx(12.2916, abs=1e-3)
    assert sm["ratriman_hours"] == pytest.approx(11.7166, abs=1e-3)
    assert day["vara"]["index"] == 4
    assert day["vara"]["sanskrit"] == "Guruvara"


# ---------------------------------------------------------------------------
# docs/calculations/panchanga.md
# ---------------------------------------------------------------------------


def test_sidereal_sun_moon_at_sunrise(panchang_module):
    from ayanamsa import sidereal_context

    with sidereal_context("lahiri"):
        sun, moon = panchang_module._sun_moon_sid(2461300.5255439817)
    assert sun == pytest.approx(149.92808, abs=1e-4)
    assert moon == pytest.approx(219.76229, abs=1e-4)
    elong = (moon - sun) % 360
    assert int(elong // 12) + 1 == 6  # Shukla Shashthi
    assert int(elong // 6) == 11  # karana half index -> Taitila
    assert int(moon // (360 / 27)) == 16  # Anuradha (API index 17)
    assert int(((sun + moon) % 360) // (360 / 27)) == 0  # Vishkumbha (API 1)


def test_five_limbs_example(day):
    p = day["panchang"]
    assert (p["tithi"]["index"], p["tithi"]["name"]) == (6, "Shukla Shashthi")
    _assert_time(p["tithi"]["starts_at"], "2026-09-16T08:59:54")
    _assert_time(p["tithi"]["ends_at"], "2026-09-17T10:48:23")
    assert (p["nakshatra"]["index"], p["nakshatra"]["name"]) == (17, "Anuradha")
    _assert_time(p["nakshatra"]["ends_at"], "2026-09-17T19:53:54")
    assert (p["yoga"]["index"], p["yoga"]["name"]) == (1, "Vishkumbha")
    _assert_time(p["yoga"]["ends_at"], "2026-09-17T12:49:44")
    assert (p["karana"]["half_index"], p["karana"]["name"]) == (11, "Taitila")
    _assert_time(p["karana"]["ends_at"], "2026-09-17T10:48:23")
    assert p["tithi_sequence"][1]["name"] == "Shukla Saptami"
    assert p["nakshatra_sequence"][1]["name"] == "Jyeshtha"
    rn = day["rashi_nakshatra"]
    assert (rn["moonsign"]["index"], rn["sunsign"]["index"]) == (8, 5)
    assert rn["moon_nakshatra_padas"][0]["pada"] == 2
    _assert_time(rn["moon_nakshatra_padas"][0]["ends_at"], "2026-09-17T06:35:09")


def test_tara_example(panchang_module):
    # Rohini native (index 3, 0-based) on an Anuradha (16) day -> Pratyari (5).
    assert panchang_module.tara_position(3, 16) == 5
    assert 5 not in panchang_module.GOOD_TARA_POSITIONS


def test_calendar_fields_example(day):
    lm = day["lunar_month"]
    assert (lm["vikram_samvat"], lm["shaka_samvat"], lm["gujarati_samvat"]) == (
        2083,
        1948,
        2082,
    )
    assert lm["chandramasa_amanta"] == "Bhadrapada"
    assert lm["pravishte_day"] == 31
    cal = day["calendars"]
    assert cal["kali_year"] == 5128
    assert cal["kali_ahargana_days"] == 1872835
    assert cal["modified_julian_day"] == 61300
    assert cal["rata_die"] == 739876
    assert cal["ayanamsha_lahiri"] == pytest.approx(24.230221, abs=1e-5)
    assert day["ritu_ayana"]["drik_ayana"] == "Dakshinayana"


# ---------------------------------------------------------------------------
# docs/calculations/auspicious-and-inauspicious-periods.md
# ---------------------------------------------------------------------------


def test_weekday_eighths_example(day):
    bad = day["inauspicious_timings"]
    _assert_span(bad["rahu_kalam"], "2026-09-17T13:47:43", "2026-09-17T15:19:54")
    _assert_span(bad["yamaganda"], "2026-09-17T06:06:47", "2026-09-17T07:38:58")
    _assert_span(bad["gulika_kalam"], "2026-09-17T09:11:09", "2026-09-17T10:43:21")


def test_muhurta_windows_example(day):
    good = day["auspicious_timings"]
    _assert_span(good["abhijit"], "2026-09-17T11:50:57", "2026-09-17T12:40:07")
    _assert_span(good["vijay_muhurta"], "2026-09-17T14:18:27", "2026-09-17T15:07:37")
    _assert_span(good["brahma_muhurta"], "2026-09-17T04:33:03", "2026-09-17T05:19:55")
    _assert_span(good["nishita_muhurta"], "2026-09-17T23:52:21", "2026-09-18T00:39:12")
    _assert_span(good["godhuli_muhurta"], "2026-09-17T18:24:17", "2026-09-17T18:47:43")
    _assert_span(good["pratah_sandhya"], "2026-09-17T04:56:29", "2026-09-17T06:06:47")
    _assert_span(good["sayahna_sandhya"], "2026-09-17T18:24:17", "2026-09-17T19:34:35")
    dur = day["inauspicious_timings"]["dur_muhurtam"]
    assert [d["muhurta_number"] for d in dur] == [6, 12]
    _assert_span(dur[0], "2026-09-17T10:12:37", "2026-09-17T11:01:47")
    _assert_span(dur[1], "2026-09-17T15:07:37", "2026-09-17T15:56:47")


def test_nakshatra_windows_example(day):
    # Varjyam lists only windows starting inside the day (sunrise to next
    # sunrise): Anuradha's fell on the evening of the 16th, so the day's one
    # Varjyam is Jyeshtha's. Nakshatra Tyajyam is the same window but lists
    # every nakshatra touching the day.
    (varjyam,) = day["inauspicious_timings"]["varjyam"]
    assert varjyam["nakshatra"] == "Jyeshtha"
    _assert_span(varjyam, "2026-09-18T02:09:49", "2026-09-18T03:57:13")
    anuradha, jyeshtha = day["tyajyam"]["nakshatra_tyajyam"]
    _assert_span(anuradha, "2026-09-16T21:47:57", "2026-09-16T23:34:02")
    _assert_span(jyeshtha, varjyam["start"], varjyam["end"])
    (sarvartha,) = day["auspicious_timings"]["sarvartha_siddhi_yoga"]
    _assert_span(sarvartha, "2026-09-17T06:06:47", "2026-09-17T19:53:54")
    amrit = day["auspicious_timings"]["amrit_kalam"][0]
    assert amrit["nakshatra"] == "Anuradha"
    _assert_span(amrit, "2026-09-17T08:24:25", "2026-09-17T10:10:29")
    _assert_span(
        day["yogas_extra"]["ravi_yoga"], "2026-09-17T06:06:47", "2026-09-17T19:53:54"
    )
    ganda = day["yogas_extra"]["ganda_mula"]
    assert ganda["nakshatra"] == "Jyeshtha"
    _assert_time(ganda["start"], "2026-09-17T19:53:54")
    _assert_time(ganda["ends_at"], "2026-09-18T06:07:16")


def test_hora_and_gowri_example(day):
    first_hora = day["hora"]["day"][0]
    assert first_hora["name"] == "Jupiter"  # Thursday's day lord
    _assert_span(first_hora, "2026-09-17T06:06:47", "2026-09-17T07:08:14.5")
    assert day["hora"]["night"][0]["name"] == "Moon"  # 12 mod 7 = 5 steps on
    assert day["gowri_panchang"]["day"][0]["name"] == "Sugam"


# ---------------------------------------------------------------------------
# docs/calculations/planetary-calculations.md and charts-and-dashas.md
# ---------------------------------------------------------------------------

EXPECTED_PLANETS = {
    # name: (longitude, sign_id, house, retrograde)
    "Sun": (256.859923, 9, 10, False),
    "Moon": (306.465258, 11, 12, False),
    "Mars": (226.118116, 8, 9, False),
    "Mercury": (272.014436, 10, 11, True),
    "Jupiter": (71.458920, 3, 4, True),
    "Venus": (282.530007, 10, 11, True),
    "Saturn": (261.909691, 9, 10, False),
    "Rahu": (294.726414, 10, 11, False),
    "Ketu": (114.726414, 4, 5, False),
}


def test_chart_positions_example(delhi_chart):
    assert delhi_chart["birth"]["julian_day"] == pytest.approx(
        2447892.7708333, abs=1e-6
    )
    assert delhi_chart["birth"]["ayanamsa"] == pytest.approx(23.717417, abs=1e-5)
    asc = delhi_chart["ascendant"]
    assert asc["longitude"] == pytest.approx(343.92264, abs=1e-4)
    assert (asc["sign_id"], asc["dms"]) == (12, "13° 55' 22\"")
    planets = {p["name"]: p for p in delhi_chart["planets_data"]}
    for name, (lon, sign, house, retro) in EXPECTED_PLANETS.items():
        p = planets[name]
        assert p["longitude"] == pytest.approx(lon, abs=1e-4), name
        assert (p["sign_id"], p["house"], p["retrograde"]) == (sign, house, retro), name
    moon = planets["Moon"]
    assert (moon["nakshatra"], moon["nakshatra_pada"], moon["nakshatra_lord"]) == (
        "Dhanishta",
        4,
        "Mars",
    )
    # 5.05 deg from the Sun: outside the flat 5 deg orb.
    assert planets["Saturn"]["combust"] is False
    assert delhi_chart["kalsarpa"]["present"] is False


def test_varga_example():
    from vargas import varga_sign

    sun = 256.859923
    assert varga_sign(sun, 2) == 4
    assert varga_sign(sun, 9) == 6
    assert varga_sign(sun, 11) == 11
    assert varga_sign(sun, 30) == 9
    assert varga_sign(343.92264, 9) == 8  # navamsa lagna


def test_vimshottari_example(delhi_chart):
    dasha = delhi_chart["dasha"]
    assert [d["lord"] for d in dasha[:4]] == ["Mars", "Rahu", "Jupiter", "Saturn"]
    assert dasha[0]["years"] == pytest.approx(0.106, abs=1e-3)
    _assert_time(dasha[0]["end"], "1990-02-08T21:24:46")
    _assert_time(dasha[1]["end"], "2008-02-09T09:24:46")
    rahu = delhi_chart["dasha_antar"][1]["antardashas"]
    assert (rahu[0]["lord"], rahu[0]["years"]) == ("Rahu", pytest.approx(2.7))
    _assert_time(rahu[0]["end"], "1992-10-22T01:36:46")
    assert (rahu[1]["lord"], rahu[1]["years"]) == ("Jupiter", pytest.approx(2.4))
    _assert_time(rahu[1]["end"], "1995-03-17T16:00:46")
    # The first Mahadasha lists all nine antardashas from its conceptual start.
    _assert_time(
        delhi_chart["dasha_antar"][0]["antardashas"][0]["start"], "1983-02-09T03:24:46"
    )


def test_ashtakavarga_and_jaimini_example(delhi_chart):
    av = delhi_chart["ashtakavarga"]
    assert av["sav"] == [29, 31, 30, 24, 27, 31, 30, 29, 32, 25, 19, 30]
    assert sum(av["sav"]) == 337
    assert av["bav"]["Sun"] == [2, 3, 6, 5, 4, 4, 4, 4, 7, 3, 3, 3]
    karakas = [k["planet"] for k in delhi_chart["karakas"][:3]]
    assert karakas == ["Saturn", "Sun", "Mars"]
    assert delhi_chart["karakamsa"]["lagna_sign"] == 7
    assert delhi_chart["swamsa"]["lagna_sign"] == 8


# ---------------------------------------------------------------------------
# docs/calculations/muhurta-and-festivals.md
# ---------------------------------------------------------------------------


def test_muhurta_scoring_example():
    from muhurta import find_muhurtas

    res = find_muhurtas("marriage", "2026-11-20", "2026-11-21", *DELHI, min_score=0)
    days = {d["date"]: d for d in res["all_days"]}
    assert days["2026-11-20"]["vetoed"] is True  # last day of Chaturmas
    assert days["2026-11-20"]["score"] == 0
    assert days["2026-11-21"]["vetoed"] is False
    assert days["2026-11-21"]["score"] == 85  # 50 + 15 tithi + 20 nakshatra


def test_tamil_calendar_example(day):
    tc = day["tamil_calendar"]
    assert (tc["tamil_month"]["en"], tc["tamil_date"]) == ("Purattasi", 1)
    assert tc["tamil_year"]["name_en"] == "Parabhava"
    assert tc["nokku_naal"]["type"] == "sama"

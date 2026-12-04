"""Pravishte / Gate, the National Nirayana date and the Kali year, pinned to
DrikPanchang day-panchang pages for New Delhi (geoname 1261481), read on
2026-12-04.

Each row: date -> (Pravishte, National Nirayana month, day, its Shaka year or
None where the page was not read for it, Kaliyuga).

Three published Pravishte values are transitional-day quirks that we do not
reproduce, and they are left out: DrikPanchang prints 0 on 14 Jan 2023 and
14 Jan 2027 (Makara sankranti after sunset; we show day 30 of Dhanu) and 31
on 13 Apr 2024 (Mesha sankranti at 21:04; we show day 1, and both sides
agree on day 2 the next morning).
"""

from __future__ import annotations

import pytest

from advanced_panchang import compute_detailed_panchang

DELHI = {"latitude": 28.63556, "longitude": 77.22444, "timezone_name": "Asia/Kolkata"}

DRIK = {
    "2021-02-12": (1, "Magha", 30, 1942, 5121),  # Kumbha sankranti 21:12
    "2021-05-14": (1, "Vaishakha", 31, 1943, 5122),  # Vrishabha sankranti 23:25
    "2023-01-14": (None, "Magha", 1, 1944, 5123),
    "2023-01-15": (1, "Magha", 2, 1944, 5123),  # Makara sankranti 20:45 the day before
    "2024-03-20": (7, "Chaitra", 6, 1945, 5124),  # leap year: Phalguna has 31 days
    "2024-04-13": (None, "Chaitra", 30, 1945, 5125),
    "2024-04-14": (2, "Vaishakha", 1, 1946, 5125),
    "2026-01-14": (1, "Magha", 1, 1947, 5126),  # Makara sankranti in daytime
    "2026-07-16": (1, "Shravana", 1, 1948, 5127),  # Karka sankranti 23:39
    "2026-11-15": (30, "Margashirsha", 1, 1948, 5127),
    "2026-11-16": (1, "Margashirsha", 2, 1948, 5127),  # Vrishchika sankranti 19:43
    "2026-11-17": (2, "Margashirsha", 3, 1948, 5127),
    "2026-12-04": (19, "Margashirsha", 20, 1948, 5127),
    "2026-12-05": (20, "Margashirsha", 21, 1948, 5127),
    "2026-12-15": (30, "Pausha", 1, 1948, 5127),
    "2026-12-16": (1, "Pausha", 2, 1948, 5127),
    "2026-12-17": (2, "Pausha", 3, 1948, 5127),
    "2027-01-13": (29, "Pausha", 30, 1948, 5127),
    "2027-01-14": (None, "Magha", 1, 1948, 5127),
    "2027-01-15": (1, "Magha", 2, 1948, 5127),  # Makara sankranti 21:10 the day before
    "2027-01-16": (2, "Magha", 3, 1948, 5127),
    "2027-03-21": (7, "Chaitra", 7, 1948, 5127),
    "2027-06-21": (7, "Ashadha", 7, 1949, 5128),
    "2027-09-12": (27, "Bhadrapada", 28, 1949, 5128),
    "2028-08-16": (1, "Bhadrapada", 1, 1950, 5129),  # Simha sankranti 20:28
    "2028-09-16": (1, "Ashwin", 1, 1950, 5129),  # Kanya sankranti 20:21
    "2030-11-16": (1, "Margashirsha", 2, 1952, 5131),  # Vrishchika sankranti 20:29
}


@pytest.mark.parametrize("day", sorted(DRIK))
def test_calendar_fields_match_drikpanchang(day):
    pravishte, month, nday, shaka, kali = DRIK[day]
    p = compute_detailed_panchang(day, **DELHI)
    if pravishte is not None:
        assert p["lunar_month"]["pravishte_day"] == pravishte
    assert p["calendars"]["national_nirayana_date"] == {
        "month": month,
        "day": nday,
        "shaka_year": shaka,
    }
    assert p["calendars"]["kali_year"] == kali


def test_pravishte_month_follows_the_sankranti_day():
    # 16 Nov 2026: the Sun enters Vrishchika at 19:43, after that day's
    # sunrise, yet the whole civil day is day 1 of the new solar month.
    lm = compute_detailed_panchang("2026-11-16", **DELHI)["lunar_month"]
    assert (lm["nirayana_solar_month"], lm["pravishte_day"]) == ("Margashirsha", 1)
    # 14 Jan 2027: Makara sankranti after sunset, the month starts on the 15th.
    lm = compute_detailed_panchang("2027-01-14", **DELHI)["lunar_month"]
    assert (lm["nirayana_solar_month"], lm["pravishte_day"]) == ("Pausha", 30)

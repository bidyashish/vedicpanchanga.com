"""Varjyam, Amrit Kalam, Sarvartha Siddhi and Amrita Siddhi Yoga, pinned to
DrikPanchang (external reference).

Reference values were read from drikpanchang.com day-panchang pages for New
Delhi (geoname 1261481) on 2026-11-30 and stored in
`fixtures/drikpanchang_varjyam_delhi.json`: 29 consecutive days
(17 Sep - 15 Oct 2026, so every one of the 27 nakshatras appears) plus six
Mondays chosen to settle the Monday Sarvartha Siddhi set. DrikPanchang rounds
to the minute, hence the 2 minute tolerance.

What the data established (issue #106):
- Varjyam and Amrit Kalam both last 4 ghatikas of the nakshatra's actual span.
- Mula has two Varjyams (ghatika 20 and 56).
- Amrit Kalam starts come from their own table, not "Varjyam + 26.67".
- Monday Sarvartha Siddhi = Rohini, Mrigashira, Pushya, Anuradha, Shravana
  (Jyeshtha is not in the set).

Do not change the fixture without re-checking DrikPanchang.
"""

from __future__ import annotations

import json
from datetime import datetime, timedelta
from functools import lru_cache
from pathlib import Path

import pytest

from advanced_panchang import (
    AMRIT_KALAM_GHATIKAS,
    SARVARTHA_SIDDHI,
    VARJYAM_GHATIKAS,
    compute_detailed_panchang,
)
from constants import NAKSHATRAS

DELHI = {"latitude": 28.6139, "longitude": 77.2090, "timezone_name": "Asia/Kolkata"}
TOLERANCE = timedelta(minutes=2)
DRIK = json.loads(
    (Path(__file__).parent / "fixtures" / "drikpanchang_varjyam_delhi.json").read_text()
)["days"]


@lru_cache(maxsize=None)
def _panchang(day: str) -> dict:
    return compute_detailed_panchang(day, **DELHI)


def _naive(iso: str) -> datetime:
    """Local wall-clock time without the UTC offset."""
    return datetime.fromisoformat(iso).replace(tzinfo=None)


def _ours(day: str, key: str) -> list:
    p = _panchang(day)
    group = "inauspicious_timings" if key == "varjyam" else "auspicious_timings"
    return [
        (_naive(w["start"]), _naive(w["end"]), w["nakshatra"]) for w in p[group][key]
    ]


def _match(day: str, key: str, start: str, end: str):
    s, e = _naive(start), _naive(end)
    for o_start, o_end, nak in _ours(day, key):
        if abs(o_start - s) <= TOLERANCE and abs(o_end - e) <= TOLERANCE:
            return nak
    return None


@pytest.mark.parametrize("key", ["varjyam", "amrit_kalam"])
def test_windows_match_drikpanchang(key):
    """The day's list is exactly DrikPanchang's: same windows, same start and
    end, and nothing extra (only windows starting between sunrise and the next
    sunrise are listed)."""
    seen = set()
    for day, ref in DRIK.items():
        ours = _ours(day, key)
        assert len(ours) == len(ref[key]), (
            f"{key} on {day}: ours {ours}, Drik {ref[key]}"
        )
        for start, end in ref[key]:
            nak = _match(day, key, start, end)
            assert nak, f"{key} {start} - {end} on {day} not in {ours}"
            seen.add(nak)
    assert seen == set(NAKSHATRAS), f"fixture does not cover {set(NAKSHATRAS) - seen}"


def test_mula_has_two_varjyams():
    """DrikPanchang, 19 Sep 2026: 07:44 - 09:32 and 23:55 - 01:43 (Mula ends 01:43)."""
    mula = [w for w in _ours("2026-09-19", "varjyam") if w[2] == "Mula"]
    assert len(mula) == 2
    assert VARJYAM_GHATIKAS[NAKSHATRAS.index("Mula")] == (20, 56)


def test_tables_cover_every_nakshatra():
    assert len(VARJYAM_GHATIKAS) == len(AMRIT_KALAM_GHATIKAS) == 27
    assert all(0 <= g < 60 for row in VARJYAM_GHATIKAS for g in row)
    assert all(0 <= g < 60 for g in AMRIT_KALAM_GHATIKAS)


def _day_bounds(day: str):
    sun = _panchang(day)["sun_moon"]
    return _naive(sun["sunrise"]), _naive(sun["next_sunrise"])


@pytest.mark.parametrize("key", ["sarvartha_siddhi_yoga", "amrita_siddhi_yoga"])
def test_siddhi_yogas_match_drikpanchang(key):
    """A yoga is present on exactly the days DrikPanchang shows it, clipped to
    the weekday (sunrise to next sunrise). DrikPanchang prints one merged
    window when two qualifying nakshatras follow each other; ours keeps one
    window per nakshatra, so the merged extent is compared."""
    for day, ref in DRIK.items():
        ours = _ours(day, key)
        assert bool(ours) == bool(ref[key]), (
            f"{key} on {day}: ours {ours}, Drik {ref[key]}"
        )
        if not ref[key]:
            continue
        sunrise, next_sunrise = _day_bounds(day)
        start, end = min(w[0] for w in ours), max(w[1] for w in ours)
        assert sunrise <= start and end <= next_sunrise, (day, ours)
        if ref[key] == ["Whole Day"]:
            assert (start, end) == (sunrise, next_sunrise), day
            continue
        d_start, d_end = _naive(ref[key][0][0]), _naive(ref[key][-1][1])
        assert abs(start - d_start) <= TOLERANCE, (day, start, d_start)
        assert abs(end - d_end) <= TOLERANCE, (day, end, d_end)


def test_monday_sarvartha_siddhi_set():
    """Monday: Rohini, Mrigashira, Pushya, Anuradha, Shravana. DrikPanchang ends
    the yoga at 02:57 on 7 Apr 2026 (Anuradha -> Jyeshtha) and at 09:58 on
    4 May 2026 (the same change), so Jyeshtha is not in the set."""
    assert {NAKSHATRAS[i] for i in SARVARTHA_SIDDHI[1]} == {
        "Rohini",
        "Mrigashira",
        "Pushya",
        "Anuradha",
        "Shravana",
    }
    assert [w[2] for w in _ours("2026-04-06", "sarvartha_siddhi_yoga")] == ["Anuradha"]


def test_nakshatra_start_bound_across_aries_zero():
    """Regression: the start of a nakshatra running at sunrise was searched with
    a plain `>=` on longitude, which fails across 360 -> 0. Ashwini then
    "started" 1.5 days before sunrise and its Varjyam landed hours early
    (02:35 instead of DrikPanchang's 05:15 on 29 Sep 2026)."""
    p = _panchang("2026-09-28")
    ashwini = next(
        n for n in p["panchang"]["nakshatra_sequence"] if n["name"] == "Ashwini"
    )
    tyajyam = _panchang("2026-09-29")["tyajyam"]["nakshatra_tyajyam"][0]
    assert tyajyam["nakshatra"] == "Ashwini"
    # Ashwini Tyajyam starts 50 ghatikas (5/6 of the span) after the true start.
    span = _naive(ashwini["ends_at"]) - _naive(ashwini["starts_at"])
    expected = _naive(ashwini["starts_at"]) + span * 5 / 6
    assert abs(_naive(tyajyam["start"]) - expected) <= timedelta(seconds=2)

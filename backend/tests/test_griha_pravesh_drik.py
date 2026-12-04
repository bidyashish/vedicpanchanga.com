"""Griha Pravesh muhurta days pinned to DrikPanchang, New Delhi 2026-2027.

The fixture holds Drik's verdict for all 730 days: `available` (with the
published start / end of the muhurta), `prohibited` (lunar month not
auspicious, Sunday / Tuesday, Adhika Maas, Guru / Shukra asta and their
Balya / Vriddha days) and `no_window` (no auspicious nakshatra, or a
prohibited tithi covers it). Do not change the expected values without
re-checking Drik.
"""

import json
from datetime import date, datetime, timedelta
from pathlib import Path

import pytest

from muhurta import find_muhurtas

FIXTURE = json.loads(
    (
        Path(__file__).parent
        / "fixtures"
        / "drikpanchang_griha_pravesh_delhi_2026_2027.json"
    ).read_text()
)
DELHI = dict(latitude=28.63556, longitude=77.22444, timezone_name="Asia/Kolkata")
LISTING_SCORE = 60  # the min_score the /muhurta page sends
# Drik minutes are rounded and our nakshatra / tithi boundaries sit about a
# minute off Drik's.
TOLERANCE = timedelta(minutes=3)


@pytest.fixture(scope="module")
def days():
    out = {}
    start = date(2026, 1, 1)
    while start <= date(2027, 12, 31):
        end = min(start + timedelta(days=119), date(2027, 12, 31))
        res = find_muhurtas(
            "griha_pravesh", start.isoformat(), end.isoformat(), min_score=0, **DELHI
        )
        out.update({d["date"]: d for d in res["all_days"]})
        start = end + timedelta(days=1)
    return out


def test_fixture_covers_both_years():
    total = sum(len(FIXTURE[k]) for k in ("available", "prohibited", "no_window"))
    assert total == 730
    assert len(FIXTURE["available"]) == 82


def test_available_days_are_listed_with_drik_window(days):
    wrong = []
    for day, (start, end) in FIXTURE["available"].items():
        d = days[day]
        win = d.get("muhurta_window")
        if d["vetoed"] or d["score"] < LISTING_SCORE or not win:
            wrong.append((day, d["score"], d["cautions"]))
            continue
        for ours, drik in ((win["start"], start), (win["end"], end)):
            ours_dt = datetime.fromisoformat(ours).replace(tzinfo=None)
            if abs(ours_dt - datetime.fromisoformat(drik)) > TOLERANCE:
                wrong.append((day, ours, drik))
    assert wrong == []


def test_prohibited_days_are_vetoed(days):
    wrong = [day for day in FIXTURE["prohibited"] if not days[day]["vetoed"]]
    assert wrong == []


def test_days_without_a_window_are_not_listed(days):
    wrong = [
        day
        for day in FIXTURE["no_window"]
        if days[day]["vetoed"] or days[day]["score"] >= LISTING_SCORE
    ]
    assert wrong == []


def test_kharmas_days_are_listed_with_a_caution(days):
    """Drik lists house entry inside Kharmas (18 Dec 2026, Sun in Dhanu);
    we follow it but say so on the day."""
    d = days["2026-12-18"]
    assert not d["vetoed"] and d["score"] >= LISTING_SCORE
    assert any("Kharmas" in c for c in d["cautions"])

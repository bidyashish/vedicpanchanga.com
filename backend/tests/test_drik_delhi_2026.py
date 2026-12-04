"""Day-panchang fields pinned to DrikPanchang (New Delhi, 2026).

The fixture holds 23 day-panchang pages (at least one per month) read from
drikpanchang.com for New Delhi (geoname 1261481). It pins the fields that
used to be approximations: the lunar month, the three samvat years, Vedic
ritu, Rahu / Chandra Vasa, moonrise / moonset, the Sandhya and Godhuli
windows, the Ganda Mula / Ravi Yoga windows, and Bhadra (clipped at the
next sunrise).

DrikPanchang publishes whole minutes and its sunrise runs a few tens of
seconds later than ours, so times are compared to within one minute.
"""

from __future__ import annotations

import json
from datetime import datetime
from pathlib import Path

import pytest

from advanced_panchang import compute_detailed_panchang

DELHI = {"latitude": 28.63556, "longitude": 77.22444, "timezone_name": "Asia/Kolkata"}
FIXTURE = json.loads(
    (
        Path(__file__).parent / "fixtures" / "drikpanchang_days_delhi_2026.json"
    ).read_text()
)["days"]


@pytest.fixture(scope="module", params=sorted(FIXTURE))
def case(request):
    return FIXTURE[request.param], compute_detailed_panchang(request.param, **DELHI)


def _assert_clock(
    iso: str | None, hhmm: str | None, label: str, tolerance: float = 1
) -> None:
    """`iso` falls within `tolerance` minutes of the published local HH:MM."""
    if hhmm is None or iso is None:
        assert iso is None and hhmm is None, f"{label}: {iso} vs {hhmm}"
        return
    t = datetime.fromisoformat(iso)
    ours = t.hour * 60 + t.minute + t.second / 60
    theirs = int(hhmm[:2]) * 60 + int(hhmm[3:])
    diff = (ours - theirs + 720) % 1440 - 720
    assert abs(diff) <= tolerance, f"{label}: {iso} vs {hhmm}"


def _assert_nakshatra_window(ours, published, start, end, label) -> None:
    """Ganda Mula / Ravi Yoga window against the published one. Our nakshatra
    boundaries run up to ~70 s from DrikPanchang's, hence the 2 minutes."""
    sun = ours["sun_moon"]
    if published is None:
        assert start is None and end is None, label
    elif published == "whole_day":
        assert (start, end) == (sun["sunrise"], sun["next_sunrise"]), label
    else:
        _assert_clock(start, published[0], f"{label} start", tolerance=2)
        _assert_clock(end, published[1], f"{label} end", tolerance=2)


def test_lunar_month(case):
    drik, ours = case
    lm = ours["lunar_month"]
    assert lm["chandramasa_amanta"] == drik["amanta"]
    assert lm["chandramasa_purnimanta"] == drik["purnimanta"]


def test_samvat_years(case):
    drik, ours = case
    lm = ours["lunar_month"]
    for key in ("vikram_samvat", "shaka_samvat", "gujarati_samvat"):
        assert lm[key] == drik[key], key


def test_vedic_ritu(case):
    drik, ours = case
    assert ours["ritu_ayana"]["vedic_ritu"] == drik["vedic_ritu"]


def test_rahu_and_chandra_vasa(case):
    drik, ours = case
    assert ours["shool_vasa"]["rahu_vasa"] == drik["rahu_vasa"]
    assert ours["shool_vasa"]["chandra_vasa"] == drik["chandra_vasa"]


def test_moonrise_moonset(case):
    drik, ours = case
    _assert_clock(ours["sun_moon"]["moonrise"], drik["moonrise"], "moonrise")
    _assert_clock(ours["sun_moon"]["moonset"], drik["moonset"], "moonset")


@pytest.mark.parametrize(
    "key", ["pratah_sandhya", "godhuli_muhurta", "sayahna_sandhya"]
)
def test_sandhya_and_godhuli(case, key):
    drik, ours = case
    window = ours["auspicious_timings"][key]
    _assert_clock(window["start"], drik[key][0], f"{key} start")
    _assert_clock(window["end"], drik[key][1], f"{key} end")


def test_ganda_mula(case):
    drik, ours = case
    w = ours["yogas_extra"]["ganda_mula"] or {}
    _assert_nakshatra_window(
        ours, drik["ganda_mula"], w.get("start"), w.get("ends_at"), "ganda mula"
    )


def test_ravi_yoga(case):
    drik, ours = case
    w = ours["yogas_extra"]["ravi_yoga"] or {}
    _assert_nakshatra_window(
        ours, drik["ravi_yoga"], w.get("start"), w.get("end"), "ravi yoga"
    )


def test_bhadra(case):
    drik, ours = case
    bhadra = ours["inauspicious_timings"]["bhadra"]
    if drik["bhadra"] is None:
        assert bhadra == []
        return
    assert len(bhadra) == 1
    # Karana boundaries carry the same ~70 s offset as nakshatra ones.
    _assert_clock(bhadra[0]["start"], drik["bhadra"][0], "bhadra start", tolerance=2)
    _assert_clock(bhadra[0]["end"], drik["bhadra"][1], "bhadra end", tolerance=2)


def test_adhika_month_is_flagged():
    # Adhika Jyeshtha 2026 runs 17 May - 15 Jun; the nija month follows.
    adhika = compute_detailed_panchang("2026-06-01", **DELHI)["lunar_month"]
    assert adhika["chandramasa_amanta"] == "Jyeshtha"
    assert adhika["chandramasa_adhika"] is True
    nija = compute_detailed_panchang("2026-06-21", **DELHI)["lunar_month"]
    assert nija["chandramasa_adhika"] is False


def test_no_moonrise_inside_the_vedic_day_is_none():
    # Roughly once a lunation the Moon does not rise between one sunrise and
    # the next; that day reports no moonrise instead of borrowing a neighbour's.
    seen_none = False
    for day in range(1, 31):
        sm = compute_detailed_panchang(f"2026-11-{day:02d}", **DELHI)["sun_moon"]
        if sm["moonrise"] is None:
            seen_none = True
        else:
            assert sm["sunrise"] <= sm["moonrise"] < sm["next_sunrise"]
    assert seen_none

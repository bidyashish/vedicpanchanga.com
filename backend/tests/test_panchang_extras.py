"""Unit tests for `panchang_extras` (Ganda Mula, Ravi Yoga).

Both are windows over the Vedic day (sunrise to next sunrise): they start when
a qualifying nakshatra begins - which may be mid-day - and end when it ends or
at the next sunrise. The DrikPanchang-pinned cases are in
test_drik_delhi_2026.py; these cover the window logic on synthetic days.
"""

from __future__ import annotations

import pytest

from constants import NAKSHATRAS
from panchang_extras import (
    GANDA_MULA_NAKSHATRAS,
    RAVI_YOGA_OFFSETS,
    detect_ganda_mula,
    detect_ravi_yoga,
)

SUNRISE, NEXT_SUNRISE = 100.0, 101.0


def _seg(index_1based: int, start: float, end: float) -> dict:
    return {
        "name": NAKSHATRAS[index_1based - 1],
        "index": index_1based,
        "start_jd": start,
        "ends_at_jd": end,
    }


def _named(name: str, start: float, end: float) -> dict:
    return _seg(NAKSHATRAS.index(name) + 1, start, end)


# -- Ganda Mula -------------------------------------------------------------
@pytest.mark.parametrize("nak", sorted(GANDA_MULA_NAKSHATRAS))
def test_each_ganda_mula_nakshatra_detected(nak):
    out = detect_ganda_mula([_named(nak, 99.8, 100.6)], SUNRISE, NEXT_SUNRISE)
    assert out == {"nakshatra": nak, "start_jd": SUNRISE, "end_jd": 100.6}


def test_non_ganda_mula_returns_none():
    assert (
        detect_ganda_mula([_named("Rohini", 99.8, 101.2)], SUNRISE, NEXT_SUNRISE)
        is None
    )


def test_ganda_mula_starting_mid_day_runs_to_next_sunrise():
    day = [_named("Pushya", 99.7, 100.4), _named("Ashlesha", 100.4, 101.3)]
    out = detect_ganda_mula(day, SUNRISE, NEXT_SUNRISE)
    assert out == {"nakshatra": "Ashlesha", "start_jd": 100.4, "end_jd": NEXT_SUNRISE}


def test_adjacent_ganda_mula_nakshatras_merge():
    day = [_named("Ashlesha", 99.5, 100.3), _named("Magha", 100.3, 101.2)]
    out = detect_ganda_mula(day, SUNRISE, NEXT_SUNRISE)
    assert out == {"nakshatra": "Ashlesha", "start_jd": SUNRISE, "end_jd": NEXT_SUNRISE}


def test_ganda_mula_ends_with_the_nakshatra():
    day = [_named("Magha", 99.5, 100.2), _named("Purva Phalguni", 100.2, 101.1)]
    out = detect_ganda_mula(day, SUNRISE, NEXT_SUNRISE)
    assert out == {"nakshatra": "Magha", "start_jd": SUNRISE, "end_jd": 100.2}


# -- Ravi Yoga --------------------------------------------------------------
@pytest.mark.parametrize("offset", sorted(RAVI_YOGA_OFFSETS))
def test_ravi_yoga_at_each_qualifying_offset(offset):
    # Sun in nakshatra 1, Moon in nakshatra `offset` (counted inclusively).
    out = detect_ravi_yoga([_seg(offset, 99.9, 100.7)], 1, SUNRISE, NEXT_SUNRISE)
    assert (out["start_jd"], out["end_jd"]) == (SUNRISE, 100.7)


def test_ravi_yoga_inactive_at_non_qualifying_offset():
    assert detect_ravi_yoga([_seg(3, 99.9, 101.5)], 1, SUNRISE, NEXT_SUNRISE) is None


def test_ravi_yoga_offset_wraps_through_27():
    # Sun 25, Moon 8 -> offset 11: no. Sun 26, Moon 11 -> offset 13: yes.
    assert detect_ravi_yoga([_seg(8, 99.9, 101.5)], 25, SUNRISE, NEXT_SUNRISE) is None
    assert detect_ravi_yoga([_seg(11, 99.9, 101.5)], 26, SUNRISE, NEXT_SUNRISE)


def test_ravi_yoga_starting_mid_day():
    day = [_seg(3, 99.7, 100.4), _seg(4, 100.4, 101.3)]
    out = detect_ravi_yoga(day, 1, SUNRISE, NEXT_SUNRISE)
    assert (out["start_jd"], out["end_jd"]) == (100.4, NEXT_SUNRISE)


def test_ravi_yoga_rejects_out_of_range_sun_index():
    assert detect_ravi_yoga([_seg(4, 99.9, 100.7)], 0, SUNRISE, NEXT_SUNRISE) is None
    assert detect_ravi_yoga([_seg(4, 99.9, 100.7)], 28, SUNRISE, NEXT_SUNRISE) is None

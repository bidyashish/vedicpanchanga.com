"""Panchang yoga detectors verified against drikpanchang. Other classical
sections (Mantri Mandala, Agnivāsa, Śivavāsa, Kumbha Cakra, Homahuti) are
intentionally omitted - they need authoritative source tables we don't
have, and printing a wrong value is worse than printing none."""

from __future__ import annotations

from typing import Callable, Dict, List, Optional


GANDA_MULA_NAKSHATRAS = {"Ashwini", "Ashlesha", "Magha", "Jyeshtha", "Mula", "Revati"}

# Ravi Yoga: Moon's nakshatra counted from the Sun's nakshatra (inclusive).
RAVI_YOGA_OFFSETS = {4, 6, 9, 10, 13, 20}


def _first_window(
    nakshatras: List[Dict], day_start: float, day_end: float, qualifies: Callable
) -> Optional[Dict]:
    """First run of consecutive qualifying nakshatra segments inside the Vedic
    day [day_start, day_end), clipped to the day. `nakshatras` is the day's
    sequence of {name, index, start_jd, ends_at_jd} in time order.

    DrikPanchang shows these windows from the moment the nakshatra begins
    (which may be mid-day) until it ends or the next sunrise, whichever is
    first. Only the first run is returned; a second, disjoint run in the same
    day would need three nakshatras in one day and is not reported.
    """
    window: Optional[Dict] = None
    for seg in nakshatras:
        start = max(seg["start_jd"], day_start)
        end = min(seg["ends_at_jd"], day_end)
        if end <= start:
            continue
        if qualifies(seg):
            if window is None:
                window = {"nakshatra": seg["name"], "start_jd": start, "end_jd": end}
            else:
                window["end_jd"] = end
        elif window is not None:
            break
    return window


def detect_ganda_mula(
    nakshatras: List[Dict], day_start: float, day_end: float
) -> Optional[Dict]:
    return _first_window(
        nakshatras,
        day_start,
        day_end,
        lambda seg: seg["name"] in GANDA_MULA_NAKSHATRAS,
    )


def detect_ravi_yoga(
    nakshatras: List[Dict], sun_nak_index_1based: int, day_start: float, day_end: float
) -> Optional[Dict]:
    if not 1 <= sun_nak_index_1based <= 27:
        return None
    return _first_window(
        nakshatras,
        day_start,
        day_end,
        lambda seg: (
            ((seg["index"] - sun_nak_index_1based) % 27) + 1 in RAVI_YOGA_OFFSETS
        ),
    )

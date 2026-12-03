"""Month-at-a-glance calendar grid (`GET /api/month-calendar`, issue #108).

`compute_month_calendar(year, month, latitude, longitude, timezone_name)`
returns the full Sunday-to-Saturday grid for one Gregorian month (leading and
trailing days of the neighbouring months included, flagged `in_month: false`).
Each day carries the tithi and nakshatra prevailing at local sunrise with
their end times, the Tamil solar date, the festivals of the day and a list of
recurring-observance `markers` for the wall-calendar symbol legend.

Nothing here does new astronomy: the tithi / nakshatra segments, sunrise table
and day pickers come from the festival engine's cached `_sky`, the Tamil date
from `tamil_calendar`, the festivals from `compute_festivals`.

Marker conventions
------------------
`ekadashi`, `pournami` and `amavasya` are the festival engine's own events
(pinned to DrikPanchang in tests/test_festivals.py).

The next five reproduce DrikPanchang's New Delhi 2026 vrata pages date for
date (tests/test_month_calendar.py):

- `pradosham`: the day whose pradosh kala Trayodashi covers (either paksha).
- `sankatahara_chaturthi`: the day Krishna Chaturthi covers moonrise.
- `shivaratri`: the night whose midpoint Krishna Chaturdashi covers.
- `shashti`: the first day Shukla Shashthi has begun by sunset (Skanda
  Sashti is kept on the Panchami-joined day, so the sunrise tithi can still
  be Panchami).
- `krittikai`: the day Krittika nakshatra prevails at sunset; when it misses
  both sunsets, the day it prevails at sunrise.

These follow the plain almanac convention and are NOT pinned to a source:

- `ashtami`, `navami`: the tithi prevailing at sunrise (either paksha).
- `thiruvathirai`: the day Ardra nakshatra prevails at sunrise.
"""

from __future__ import annotations

import bisect
import calendar as pycal
from datetime import date as date_cls
from datetime import timedelta
from typing import Any, Dict, List, Optional

from constants import NAKSHATRAS, tithi_name
from festivals import (
    KRISHNA,
    MAX_YEAR,
    MIN_YEAR,
    SHUKLA,
    _TF,
    _iso,
    _kala_pick,
    _nishita_pick,
    _Segment,
    _sky,
    _Sky,
    _udaya_day,
    compute_festivals,
)
from tamil_calendar import compute_tamil_calendar

# Order used for the legend and for the markers list of a day.
MARKERS = (
    "amavasya",
    "pournami",
    "ekadashi",
    "pradosham",
    "shivaratri",
    "sankatahara_chaturthi",
    "shashti",
    "krittikai",
    "thiruvathirai",
    "ashtami",
    "navami",
)

_SERIES_MARKER = {
    "amavasya": "amavasya",
    "purnima": "pournami",
    "ekadashi": "ekadashi",
}
_KRITTIKA, _ARDRA = 2, 5  # 0-based nakshatra indices


def _tithi_label(index: int) -> str:
    """'Shukla Ashtami' / 'Krishna Navami' / 'Purnima' / 'Amavasya'."""
    if index in (15, 30):
        return tithi_name(index)
    paksha = SHUKLA if index < 15 else KRISHNA
    return f"{paksha} {tithi_name(index).split()[-1]}"


def _segment_at(segments: List[_Segment], starts: List[float], jd: float) -> _Segment:
    return segments[max(bisect.bisect_right(starts, jd) - 1, 0)]


def _grid_bounds(year: int, month: int) -> tuple[date_cls, date_cls]:
    first = date_cls(year, month, 1)
    last = date_cls(year, month, pycal.monthrange(year, month)[1])
    # isoweekday: Mon=1 .. Sun=7; the grid runs Sunday to Saturday.
    start = first - timedelta(days=first.isoweekday() % 7)
    end = last + timedelta(days=6 - last.isoweekday() % 7)
    return start, end


def _segment_markers(
    sky: _Sky, jd_lo: float, jd_hi: float
) -> Dict[date_cls, List[str]]:
    """Markers that need a day-picking rule rather than the sunrise tithi."""
    out: Dict[date_cls, List[str]] = {}

    def mark(day, name: str) -> None:
        if day is not None:
            out.setdefault(day.date, []).append(name)

    for seg in sky.tithis:
        if seg.end <= jd_lo or seg.start >= jd_hi:
            continue
        if seg.index in (13, 28):
            picked = _kala_pick(sky, seg, "pradosh")
            mark(picked[0] if picked else None, "pradosham")
        elif seg.index == 19:
            picked = _kala_pick(sky, seg, "moonrise")
            mark(picked[0] if picked else None, "sankatahara_chaturthi")
        elif seg.index == 29:
            picked = _nishita_pick(sky, seg)
            mark(picked[0] if picked else None, "shivaratri")
        elif seg.index == 6:
            begun = [
                d for d in sky.candidates(seg.start, seg.end) if seg.start < d.sunset
            ]
            mark(begun[0] if begun else None, "shashti")
    for seg in sky.nakshatras:
        if seg.end <= jd_lo or seg.start >= jd_hi:
            continue
        if seg.index == _KRITTIKA:
            at_sunset = [
                d
                for d in sky.candidates(seg.start, seg.end)
                if seg.start <= d.sunset < seg.end
            ]
            mark(at_sunset[0] if at_sunset else _udaya_day(sky, seg), "krittikai")
        elif seg.index == _ARDRA:
            mark(_udaya_day(sky, seg), "thiruvathirai")
    return out


def compute_month_calendar(
    year: int,
    month: int,
    latitude: float,
    longitude: float,
    timezone_name: Optional[str] = None,
) -> Dict[str, Any]:
    if not MIN_YEAR <= year <= MAX_YEAR:
        raise ValueError(f"year must be between {MIN_YEAR} and {MAX_YEAR}")
    if not 1 <= month <= 12:
        raise ValueError("month must be between 1 and 12")
    if not timezone_name:
        timezone_name = _TF.timezone_at(lat=latitude, lng=longitude) or "UTC"

    # The engine's sky for `year` spans 20 Dec (year - 1) to 12 Jan (year + 1),
    # which covers the spill-over days of every month grid.
    sky = _sky(year, round(latitude, 4), round(longitude, 4), timezone_name)
    nak_starts = [s.start for s in sky.nakshatras]
    start, end = _grid_bounds(year, month)

    festivals: Dict[str, List[Dict[str, Any]]] = {}
    for y in sorted({start.year, end.year}):
        if not MIN_YEAR <= y <= MAX_YEAR:
            continue
        for e in compute_festivals(y, latitude, longitude, timezone_name)["festivals"]:
            festivals.setdefault(e["date"], []).append(e)

    first_day, last_day = sky.day(start), sky.day(end)
    if first_day is None or last_day is None:
        raise ValueError("date range outside the computed ephemeris window")
    picked = _segment_markers(sky, first_day.sunrise, last_day.next_sunrise)

    days: List[Dict[str, Any]] = []
    d = start
    while d <= end:
        day = sky.day(d)
        iso = d.isoformat()
        tithi = sky.tithi_at(day.sunrise)
        nak = _segment_at(sky.nakshatras, nak_starts, day.sunrise)
        tamil = compute_tamil_calendar(iso, timezone_name)
        events = festivals.get(iso, [])

        marks = set(picked.get(d, []))
        for e in events:
            if e.get("series") in _SERIES_MARKER:
                marks.add(_SERIES_MARKER[e["series"]])
        if tithi.index in (8, 23):
            marks.add("ashtami")
        if tithi.index in (9, 24):
            marks.add("navami")

        days.append(
            {
                "date": iso,
                "day": d.day,
                "in_month": d.month == month,
                "weekday": d.isoweekday() % 7,  # 0 = Sunday
                "sunrise": _iso(sky, day.sunrise),
                "sunset": _iso(sky, day.sunset),
                "tithi": {
                    "index": tithi.index,
                    "name": _tithi_label(tithi.index),
                    "paksha": SHUKLA if tithi.index <= 15 else KRISHNA,
                    "ends_at": _iso(sky, tithi.end),
                },
                "nakshatra": {
                    "index": nak.index + 1,
                    "name": NAKSHATRAS[nak.index],
                    "ends_at": _iso(sky, nak.end),
                },
                "tamil": {
                    "date": tamil["tamil_date"],
                    "month": {
                        "id": tamil["tamil_month"]["id"],
                        "en": tamil["tamil_month"]["en"],
                        "ta": tamil["tamil_month"]["ta"],
                    },
                },
                "markers": [m for m in MARKERS if m in marks],
                "festivals": [
                    {"id": e["id"], "name": e["name"], "major": e["major"]}
                    for e in events
                    if e.get("series") not in _SERIES_MARKER
                ],
            }
        )
        d += timedelta(days=1)

    return {
        "year": year,
        "month": month,
        "location": {
            "latitude": latitude,
            "longitude": longitude,
            "timezone": timezone_name,
        },
        "markers": list(MARKERS),
        "days": days,
    }

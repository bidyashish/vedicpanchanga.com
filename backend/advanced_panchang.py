"""Drik-style detailed Panchang with all traditional elements."""

from __future__ import annotations

import calendar as _cal
from datetime import date as date_cls
from datetime import datetime, timedelta
from functools import lru_cache
from typing import Any, Dict, List, Optional

import pytz
import swisseph as swe
from timezonefinder import TimezoneFinder

from constants import (
    GULIKA_SEGMENT,
    NAKSHATRAS,
    RAHU_KAAL_SEGMENT,
    SIGNS,
    VARA_ENGLISH,
    VARA_NAMES,
    YAMAGANDA_SEGMENT,
    YOGAS,
    karana_name,
    tithi_name,
)
from ayanamsa import sidereal_context
from gowri_panchang import compute_gowri_panchang
from hora import compute_hora
from nalla_neram import compute_nalla_neram
from tamil_calendar import compute_tamil_calendar
from tyajyam import (
    compute_dosha_tyajyam,
    compute_gowri_tyajyam,
    compute_karana_tyajyam,
    compute_lagna_tyajyam,
    compute_tamil_month_avoidables,
    compute_tithi_lagna_tyajyam,
    compute_tyajyam,
)
from panchang_constants import (
    ABHIJIT_MUHURTA_INDEX,
    CHANDRA_MASA,
    CHANDRA_VASA,
    DISHA_SHOOL,
    DUR_MUHURTA,
    DUR_MUHURTA_NIGHT,
    GOOD_CHANDRA_HOUSES,
    GOOD_TARA_POSITIONS,
    KHARMAS_SUN_SIGNS,
    NIRAYANA_MONTHS,
    RAHU_VASA,
    RASHI_NAMES,
    SAMVATSARAS,
    SHAKA_MONTHS,
    SIGN_TO_DRIK_RITU,
    MAX_ELONGATION_RATE,
    VEDIC_RITUS,
)

# Varjyam starting ghatika (out of 60) for each of 27 nakshatras (Ashwini=idx 0)
# Source: classical muhurta table. Every entry was checked against DrikPanchang
# (New Delhi, 17 Sep - 15 Oct 2026, one full lunar month) in tests/test_varjyam.py.
# Mula is the only nakshatra with two Varjyams (20 and 56).
# fmt: off
VARJYAM_GHATIKAS = [
    (50,), (24,), (30,), (40,), (14,), (21,), (30,), (20,), (32,),
    (30,), (20,), (18,), (21,), (20,), (14,), (14,), (10,), (14,),
    (20, 56), (24,), (20,), (10,), (10,), (18,), (16,), (24,), (30,),
]
# Amrit Kalam starting ghatika per nakshatra (classical Amrita ghati table,
# checked against DrikPanchang for all 27 nakshatras, same test file).
AMRIT_KALAM_GHATIKAS = [
    42, 48, 54, 52, 38, 35, 54, 44, 56,
    54, 44, 42, 45, 44, 38, 38, 34, 38,
    44, 48, 44, 34, 34, 42, 40, 48, 54,
]
# fmt: on
# Both windows last 4 ghatikas, a ghatika being 1/60 of that nakshatra's actual
# span (about 96 minutes for an average 24 h nakshatra, 90 to 108 in practice).
VARJYAM_DURATION_GHATIKAS = 4.0
AMRIT_KALAM_DURATION_GHATIKAS = 4.0

# Sarvartha Siddhi Yoga: nakshatras (0-indexed) allowed per isoweekday (1=Mon..7=Sun)
SARVARTHA_SIDDHI = {
    # Mon: Rohini(3), Mrigashira(4), Pushya(7), Anuradha(16), Shravana(21)
    1: {3, 4, 7, 16, 21},
    2: {
        0,
        2,
        8,
        25,
    },  # Tue: Ashwini(0), Krittika(2), Ashlesha(8), Uttara Bhadrapada(25)
    3: {
        0,
        2,
        3,
        4,
        12,
        16,
    },  # Wed: Ashwini, Krittika, Rohini, Mrigashira, Hasta, Anuradha
    4: {
        0,
        6,
        7,
        16,
        26,
    },  # Thu: Ashwini, Punarvasu(6), Pushya(7), Anuradha(16), Revati(26)
    5: {0, 6, 16, 21, 26},  # Fri: Ashwini, Punarvasu, Anuradha, Shravana(21), Revati
    6: {3, 14, 21},  # Sat: Rohini, Swati(14), Shravana
    7: {
        0,
        7,
        10,
        11,
        12,
        18,
        20,
        25,
    },  # Sun: Ashwini, Pushya, Purva Phalguni(10), Uttara Phalguni(11),
    #      Hasta(12), Mula(18), Uttara Ashadha(20), Uttara Bhadrapada
}

# Amrita Siddhi Yoga: exact weekday + nakshatra pair
AMRITA_SIDDHI = {
    1: {4},  # Mon + Mrigashira
    2: {0},  # Tue + Ashwini
    3: {16},  # Wed + Anuradha
    4: {7},  # Thu + Pushya
    5: {26},  # Fri + Revati
    6: {3},  # Sat + Rohini
    7: {12},  # Sun + Hasta
}

_TF = TimezoneFinder()

NAK_SPAN = 360.0 / 27

# ---- Helpers ----


def _jd_to_local(jd_ut: Optional[float], tz: pytz.BaseTzInfo) -> Optional[datetime]:
    if jd_ut is None or jd_ut <= 0:
        return None
    y, m, d, h = swe.revjul(jd_ut)
    hour = int(h)
    mfull = (h - hour) * 60
    minute = int(mfull)
    second = int(round((mfull - minute) * 60))
    if second == 60:
        second = 0
        minute += 1
    if minute == 60:
        minute = 0
        hour += 1
    dt = datetime(y, m, d, hour % 24, minute, second, tzinfo=pytz.utc)
    if hour >= 24:
        dt += timedelta(days=1)
    return dt.astimezone(tz)


def _local_midnight_jd(day: date_cls, tz: pytz.BaseTzInfo) -> float:
    """JD (UT) of 00:00 local time at the start of `day`."""
    utc = tz.localize(datetime(day.year, day.month, day.day)).astimezone(pytz.utc)
    return swe.julday(
        utc.year, utc.month, utc.day, utc.hour + utc.minute / 60 + utc.second / 3600
    )


def _iso(jd_ut: Optional[float], tz: pytz.BaseTzInfo) -> Optional[str]:
    dt = _jd_to_local(jd_ut, tz)
    return dt.isoformat() if dt else None


# DrikPanchang times moonrise / moonset by the geometric centre of the disc
# (no refraction), unlike sunrise / sunset. Verified to the minute on 12 New
# Delhi days in 2026 (tests/test_drik_delhi_2026.py).
MOON_RISE_FLAGS = swe.BIT_DISC_CENTER | swe.BIT_NO_REFRACTION


def _rise_trans(
    jd_start: float, body: int, geopos, which: int, flags: int = 0
) -> Optional[float]:
    # Default (flags=0) is Swiss Ephemeris' apparent upper-limb rise/set with
    # refraction. That matches the sunrise / sunset convention used by
    # drikpanchang and most published panchangs. Passing BIT_DISC_CENTER would
    # compute centre-of-disc rise/set, which is ~1 min off for the Sun
    # (sunrise too late, sunset too early).
    try:
        res, tret = swe.rise_trans(jd_start, body, which | flags, geopos)
        if res == 0:
            return tret[0]
    except Exception:
        pass
    return None


@lru_cache(maxsize=4096)
def _sun_moon_sid(jd: float):
    # Sidereal mode is pinned to Lahiri by the sidereal_context in
    # compute_detailed_panchang; helpers must only run inside it. That pin is
    # also what makes the lru_cache sound: results for a JD never vary. The
    # overlapping bisection searches re-query the same midpoints constantly,
    # so memoizing here removes a large share of the ephemeris calls.
    flags = swe.FLG_SIDEREAL | swe.FLG_SWIEPH
    s = swe.calc_ut(jd, swe.SUN, flags)[0][0] % 360
    m = swe.calc_ut(jd, swe.MOON, flags)[0][0] % 360
    return s, m


def _sun_trop(jd: float) -> float:
    return swe.calc_ut(jd, swe.SUN, swe.FLG_SWIEPH)[0][0] % 360


def _find_angle_time(
    ref_jd: float, target_deg: float, angle_type: str, max_days: float = 1.5
) -> Optional[float]:
    """Bisection search for JD when named angle reaches target modular value."""

    def f(jd):
        s, m = _sun_moon_sid(jd)
        if angle_type == "tithi":
            return (m - s) % 360
        if angle_type == "moon":
            return m
        if angle_type == "sun":
            return s
        if angle_type == "yoga":
            return (s + m) % 360
        return 0.0

    current = f(ref_jd)
    delta = (target_deg - current) % 360
    if delta < 1e-9:
        delta = 360
    lo, hi = ref_jd, ref_jd + max_days + 0.5
    for _ in range(40):
        mid = (lo + hi) / 2
        d = (f(mid) - current) % 360
        if d >= delta - 1e-7:
            hi = mid
        else:
            lo = mid
        if hi - lo < 1e-8:
            # ~0.9 ms in JD: far beyond the minute-level display precision,
            # and reached in roughly half the fixed 40 iterations.
            break
    return (lo + hi) / 2


def _segment_start(
    cursor_jd: float, segment_start_deg: float, angle_type: str, max_back: float
) -> Optional[float]:
    """Most recent JD (before cursor_jd) when named angle equalled segment_start_deg.

    Implemented as a forward search from `cursor_jd - max_back`. Safe as long as
    `max_back` exceeds the longest possible segment duration for this angle type
    (else the bisection wraps past cursor_jd and returns the *next* cycle's start
    rather than the current segment's true start).
    """
    return _find_angle_time(
        cursor_jd - max_back,
        segment_start_deg,
        angle_type,
        max_days=max_back + 0.5,
    )


def _ascendant_at(jd: float, lat: float, lon: float) -> float:
    """Sidereal ascendant longitude at given JD."""
    cusps, ascmc = swe.houses_ex(jd, lat, lon, b"P", swe.FLG_SIDEREAL)
    return ascmc[0] % 360


# ---- Samvat / Calendars ----


def _shaka_samvatsara(shaka_year: int) -> str:
    """Name of Prabhavadi samvatsara for a Shaka year."""
    idx = (shaka_year + 11) % 60
    return SAMVATSARAS[idx]


def _vikram_samvatsara(vikram_year: int) -> str:
    """North Indian Vikram samvatsara (matches Drik reference: Vikram 2083 -> Siddharthi)."""
    idx = (vikram_year + 9) % 60
    return SAMVATSARAS[idx]


def _national_civil_date(greg_date: date_cls):
    """Indian National (Saka) calendar date for a given Gregorian date."""
    Y = greg_date.year
    is_leap = _cal.isleap(Y)
    chaitra_start = date_cls(Y, 3, 21 if is_leap else 22)
    if greg_date < chaitra_start:
        Y -= 1
        is_leap = _cal.isleap(Y)
        chaitra_start = date_cls(Y, 3, 21 if is_leap else 22)
    days = (greg_date - chaitra_start).days
    shaka_year = Y - 78
    # Month lengths (Chaitra = 31 in leap year)
    month_lens = [31 if is_leap else 30, 31, 31, 31, 31, 31, 30, 30, 30, 30, 30, 30]
    m_idx = 0
    while m_idx < 12 and days >= month_lens[m_idx]:
        days -= month_lens[m_idx]
        m_idx += 1
    return {
        "month": SHAKA_MONTHS[m_idx][0],
        "day": days + 1,
        "shaka_year": shaka_year,
    }


def _national_nirayana_date(greg_date: date_cls):
    """National Nirayana date as DrikPanchang publishes it: a fixed civil
    calendar that starts on 14 April (Vaishakha 1), with five 31-day months,
    then 30-day months, and the leap day added to Phalguna. Pinned in
    tests/test_calendar_fields_drik.py."""
    start = date_cls(greg_date.year, 4, 14)
    if greg_date < start:
        start = date_cls(greg_date.year - 1, 4, 14)
    days = (greg_date - start).days
    month_lens = [31] * 5 + [30] * 7
    if _cal.isleap(start.year + 1):
        month_lens[10] = 31  # Phalguna holds 29 February
    m_idx = 0
    while days >= month_lens[m_idx]:
        days -= month_lens[m_idx]
        m_idx += 1
    return {
        "month": NIRAYANA_MONTHS[m_idx],
        "day": days + 1,
        "shaka_year": start.year - 78,
    }


def _last_sankranti(jd: float) -> tuple[int, float]:
    """(sign 1-12 the Sun is in at `jd`, JD at which it entered that sign)."""
    flags = swe.FLG_SIDEREAL | swe.FLG_SWIEPH
    sign_id = int((swe.calc_ut(jd, swe.SUN, flags)[0][0] % 360) // 30) + 1
    start_deg = (sign_id - 1) * 30
    # Sun moves ~1 deg/day, search back up to 40 days
    lo, hi = jd - 40, jd
    for _ in range(50):
        mid = (lo + hi) / 2
        s_mid = swe.calc_ut(mid, swe.SUN, flags)[0][0] % 360
        if start_deg <= s_mid < start_deg + 30:
            hi = mid
        else:
            lo = mid
        if hi - lo < 1e-6:
            break
    return sign_id, hi


def _nirayana_solar_date(greg_date: date_cls, tz: pytz.BaseTzInfo, geopos):
    """Sidereal (Nirayana) solar month and Pravishte / Gate day.

    Counted in civil days the way DrikPanchang does: the day on which the
    Sun enters the sign is day 1, whatever the hour. The one exception seen
    on DrikPanchang is Makara: when that sankranti falls after sunset the
    month starts the next day, like the Makar Sankranti festival itself.
    Pinned in tests/test_calendar_fields_drik.py.
    """

    def month_start(jd: float) -> tuple[int, date_cls, float]:
        sign_id, sankranti_jd = _last_sankranti(jd)
        first = _jd_to_local(sankranti_jd, tz).date()
        if sign_id == 10:
            sunset_jd = _rise_trans(
                _local_midnight_jd(first, tz), swe.SUN, geopos, swe.CALC_SET
            )
            if sunset_jd is not None and sankranti_jd > sunset_jd:
                first += timedelta(days=1)
        return sign_id, first, sankranti_jd

    end_of_day_jd = _local_midnight_jd(greg_date + timedelta(days=1), tz)
    sign_id, first, sankranti_jd = month_start(end_of_day_jd)
    if first > greg_date:
        sign_id, first, sankranti_jd = month_start(sankranti_jd - 1)
    return {
        # Mesha(1) -> Vaishakha is NIRAYANA_MONTHS[0]
        "month": NIRAYANA_MONTHS[sign_id - 1],
        "day": (greg_date - first).days + 1,
    }


# ---- Ritu / Ayana ----


def _kharmas(sunrise_jd: float, end_of_day_jd: float, tz) -> Optional[Dict[str, Any]]:
    """Kharmas (Sun in Dhanu or Meena) touching this panchang day, else None.

    `start` / `end` are the two sankrantis bounding the month. `partial` is
    True on the day the Sun enters or leaves the sign between sunrise and the
    next sunrise - muhurta treats such a day as prohibited too.
    """
    signs = [int(_sun_moon_sid(jd)[0] // 30) + 1 for jd in (sunrise_jd, end_of_day_jd)]
    in_kharmas = [sign in KHARMAS_SUN_SIGNS for sign in signs]
    if not any(in_kharmas):
        return None
    sign, at_jd = (signs[0], sunrise_jd) if in_kharmas[0] else (signs[1], end_of_day_jd)
    # A sign lasts 29-32 days, so the ingress lies inside the 32 days before.
    start_jd = _find_angle_time(at_jd - 32, (sign - 1) * 30.0, "sun", max_days=32)
    end_jd = _find_angle_time(at_jd, (sign % 12) * 30.0, "sun", max_days=32)
    return {
        "sun_sign": RASHI_NAMES[sign - 1],
        "sun_sign_index": sign,
        "start": _iso(start_jd, tz),
        "end": _iso(end_jd, tz),
        "partial": not all(in_kharmas),
    }


def _ritu_ayana(sun_sid: float, sun_trop: float, amanta_month: int):
    """Drik (tropical) and Vedic Ritu and Ayana.

    Vedic Ritu follows the amanta lunar month, two months per season starting
    with Chaitra + Vaishakha = Vasant (DrikPanchang convention).
    """
    sid_sign = int(sun_sid // 30) + 1
    trop_sign = int(sun_trop // 30) + 1

    # Ayana: Uttarayana when Sun's tropical longitude is 270-360 or 0-90
    #        (from winter solstice at tropical Capricorn 0° to summer solstice at Cancer 0°)
    drik_ayana = "Uttarayana" if (sun_trop >= 270 or sun_trop < 90) else "Dakshinayana"
    # Vedic (Nirayana) Ayana: uses sidereal; Uttarayana when Sun in Makara..Mithuna (signs 10-3)
    vedic_ayana = "Uttarayana" if sid_sign in {10, 11, 12, 1, 2, 3} else "Dakshinayana"

    return {
        "drik_ritu": SIGN_TO_DRIK_RITU.get(trop_sign, "-"),
        "vedic_ritu": VEDIC_RITUS[(amanta_month - 1) // 2],
        "drik_ayana": drik_ayana,
        "vedic_ayana": vedic_ayana,
    }


# ---- Nakshatra pada transitions within a 24h window ----


def _nakshatra_padas_in_window(start_jd: float, end_jd: float) -> List[Dict]:
    """Return list of {pada, nakshatra, ends_at_jd} intervals within [start_jd, end_jd]."""
    out = []
    cursor = start_jd
    safety = 0
    while cursor < end_jd and safety < 20:
        safety += 1
        _, m = _sun_moon_sid(cursor)
        nak_idx = int(m // NAK_SPAN)
        pada_idx = int((m - nak_idx * NAK_SPAN) // (NAK_SPAN / 4))
        pada_end_deg = nak_idx * NAK_SPAN + (pada_idx + 1) * (NAK_SPAN / 4)
        end_of_pada = _find_angle_time(cursor, pada_end_deg, "moon", max_days=2.0)
        ends = min(end_of_pada, end_jd) if end_of_pada else end_jd
        out.append(
            {
                "nakshatra": NAKSHATRAS[nak_idx],
                "pada": pada_idx + 1,
                "ends_at_jd": ends,
            }
        )
        if end_of_pada and end_of_pada < end_jd:
            cursor = end_of_pada + 1e-5
        else:
            break
    return out


def _compute_varjyam_amrit(
    nakshatras_with_starts: List[Dict], tz, day_start_jd: float, day_end_jd: float
) -> Dict:
    """For each nakshatra in window, compute Varjyam + Amrit Kalam windows.

    `nakshatras_with_starts` is a list of dicts with keys:
      - nak_idx (0-26)
      - start_jd, end_jd (JD span during which this nakshatra is active)

    Only windows that start inside the panchang day (sunrise to next sunrise)
    are returned, as on DrikPanchang; a window of a nakshatra that touches the
    day but falls before sunrise belongs to the previous day's list.
    """

    def in_day(jd: float) -> bool:
        return day_start_jd <= jd < day_end_jd

    varjyam = []
    amrit = []
    for n in nakshatras_with_starts:
        nak_span_jd = n["end_jd"] - n["start_jd"]
        if nak_span_jd <= 0:
            continue
        ghatika_jd = nak_span_jd / 60.0
        # Varjyam
        for offset in VARJYAM_GHATIKAS[n["nak_idx"]]:
            v_start = n["start_jd"] + offset * ghatika_jd
            v_end = v_start + VARJYAM_DURATION_GHATIKAS * ghatika_jd
            if not in_day(v_start):
                continue
            varjyam.append(
                {
                    "start": _iso(v_start, tz),
                    "end": _iso(min(v_end, n["end_jd"]), tz),
                    "nakshatra": NAKSHATRAS[n["nak_idx"]],
                }
            )
        # Amrit Kalam
        a_start = n["start_jd"] + AMRIT_KALAM_GHATIKAS[n["nak_idx"]] * ghatika_jd
        a_end = a_start + AMRIT_KALAM_DURATION_GHATIKAS * ghatika_jd
        if not in_day(a_start):
            continue
        amrit.append(
            {
                "start": _iso(a_start, tz),
                "end": _iso(min(a_end, n["end_jd"]), tz),
                "nakshatra": NAKSHATRAS[n["nak_idx"]],
            }
        )
    return {"varjyam": varjyam, "amrit_kalam": amrit}


def _compute_siddhi_yogas(
    nakshatras_in_window: List[Dict],
    vara_iso: int,
    tz,
    day_start_jd: float,
    day_end_jd: float,
) -> Dict:
    """Sarvartha Siddhi Yoga + Amrita Siddhi Yoga active during today.

    The yoga is a weekday + nakshatra combination, so each window is the
    nakshatra span clipped to the weekday (sunrise to next sunrise).
    """
    sarvartha = []
    amrita = []
    sarv_set = SARVARTHA_SIDDHI.get(vara_iso, set())
    amr_set = AMRITA_SIDDHI.get(vara_iso, set())
    for n in nakshatras_in_window:
        n_idx0 = n["nak_idx"]
        start_jd = max(n["start_jd"], day_start_jd)
        end_jd = min(n["end_jd"], day_end_jd)
        if end_jd <= start_jd:
            continue
        window = {
            "start": _iso(start_jd, tz),
            "end": _iso(end_jd, tz),
            "nakshatra": NAKSHATRAS[n_idx0],
        }
        if n_idx0 in sarv_set:
            sarvartha.append(dict(window))
        if n_idx0 in amr_set:
            amrita.append(dict(window))
    return {"sarvartha_siddhi": sarvartha, "amrita_siddhi": amrita}


def _nakshatras_with_bounds(start_jd: float, end_jd: float) -> List[Dict]:
    """Return nakshatras active in [start_jd, end_jd] with precise start/end JDs."""
    out = []
    cursor = start_jd
    # Find actual start of current nakshatra (which may begin before window)
    _, m0 = _sun_moon_sid(cursor)
    nak_idx0 = int(m0 // NAK_SPAN)
    nak_start_deg = nak_idx0 * NAK_SPAN
    # Search backward for when moon crossed nak_start_deg
    lo_b, hi_b = cursor - 1.5, cursor
    for _ in range(35):
        mid = (lo_b + hi_b) / 2
        _, mm = _sun_moon_sid(mid)
        # Signed distance past the boundary, so the 360 -> 0 wrap (Ashwini, and
        # Bharani when the Moon is fast) does not read as "already inside".
        if (mm - nak_start_deg + 180.0) % 360.0 - 180.0 >= 0:
            hi_b = mid
        else:
            lo_b = mid
        if hi_b - lo_b < 1e-6:
            break
    prev_nak_start_jd = hi_b

    cursor_start = prev_nak_start_jd
    safety = 0
    while cursor < end_jd and safety < 6:
        safety += 1
        _, m = _sun_moon_sid(cursor)
        nak_idx = int(m // NAK_SPAN)
        nak_end_deg = (nak_idx + 1) * NAK_SPAN
        end_jd_nak = _find_angle_time(cursor, nak_end_deg, "moon", max_days=2.0)
        out.append(
            {
                "nak_idx": nak_idx,
                "start_jd": cursor_start,
                "end_jd": end_jd_nak if end_jd_nak else end_jd,
            }
        )
        if end_jd_nak and end_jd_nak < end_jd:
            cursor = end_jd_nak + 1e-5
            cursor_start = end_jd_nak
        else:
            break
    return out


def _nakshatras_in_window(start_jd: float, end_jd: float) -> List[Dict]:
    out = []
    cursor = start_jd
    safety = 0
    seg_start: Optional[float] = None
    while cursor < end_jd and safety < 6:
        safety += 1
        _, m = _sun_moon_sid(cursor)
        nak_idx = int(m // NAK_SPAN)
        nak_end_deg = (nak_idx + 1) * NAK_SPAN
        if seg_start is None:
            seg_start = _segment_start(cursor, nak_idx * NAK_SPAN, "moon", max_back=2.0)
        end = _find_angle_time(cursor, nak_end_deg, "moon", max_days=2.0)
        # True end, not clipped to the window - keeps the displayed sequence
        # consistent with Nakshatra Tyajyam, which uses unclipped bounds.
        ends = end if end else end_jd
        out.append(
            {
                "name": NAKSHATRAS[nak_idx],
                "index": nak_idx + 1,
                "start_jd": seg_start,
                "ends_at_jd": ends,
            }
        )
        if end and end < end_jd:
            cursor = end + 1e-5
            seg_start = end
        else:
            break
    return out


def _tithis_in_window(start_jd: float, end_jd: float) -> List[Dict]:
    out = []
    cursor = start_jd
    safety = 0
    seg_start: Optional[float] = None
    while cursor < end_jd and safety < 4:
        safety += 1
        s, m = _sun_moon_sid(cursor)
        diff = (m - s) % 360
        t_idx = int(diff // 12) + 1
        t_end_deg = t_idx * 12
        if seg_start is None:
            # First segment in the window may have started before sunrise
            # (often the previous afternoon). Bisect backward to find when.
            seg_start = _segment_start(cursor, (t_idx - 1) * 12, "tithi", max_back=2.0)
        end = _find_angle_time(cursor, t_end_deg, "tithi", max_days=2.0)
        # Keep the true end even when it falls after the window: the ratio
        # based Tithi Tyajyam needs the full span, and panchang convention
        # lists real end times ("upto 09:38 AM, Jul 02"), not next sunrise.
        ends = end if end else end_jd
        out.append(
            {
                "index": t_idx,
                "name": tithi_name(t_idx),
                "paksha": "Shukla Paksha" if t_idx <= 15 else "Krishna Paksha",
                "start_jd": seg_start,
                "ends_at_jd": ends,
            }
        )
        if end and end < end_jd:
            cursor = end + 1e-5
            seg_start = end  # next segment begins exactly when this one ends
        else:
            break
    return out


def _yogas_in_window(start_jd: float, end_jd: float) -> List[Dict]:
    out = []
    cursor = start_jd
    safety = 0
    seg_start: Optional[float] = None
    while cursor < end_jd and safety < 4:
        safety += 1
        s, m = _sun_moon_sid(cursor)
        total = (s + m) % 360
        y_idx = int(total // NAK_SPAN)
        y_end_deg = (y_idx + 1) * NAK_SPAN
        if seg_start is None:
            seg_start = _segment_start(cursor, y_idx * NAK_SPAN, "yoga", max_back=2.0)
        end = _find_angle_time(cursor, y_end_deg, "yoga", max_days=2.0)
        ends = end if end else end_jd  # true end, see _tithis_in_window
        out.append(
            {
                "index": y_idx + 1,
                "name": YOGAS[y_idx],
                "start_jd": seg_start,
                "ends_at_jd": ends,
            }
        )
        if end and end < end_jd:
            cursor = end + 1e-5
            seg_start = end
        else:
            break
    return out


def _karanas_in_window(start_jd: float, end_jd: float) -> List[Dict]:
    out = []
    cursor = start_jd
    safety = 0
    seg_start: Optional[float] = None
    while cursor < end_jd and safety < 6:
        safety += 1
        s, m = _sun_moon_sid(cursor)
        diff = (m - s) % 360
        h_idx = int(diff // 6)
        h_end_deg = (h_idx + 1) * 6
        if seg_start is None:
            # Karana spans 6° of moon-sun separation (~half a tithi, max ~15h).
            # 1.5 days is comfortably longer than any karana.
            seg_start = _segment_start(cursor, h_idx * 6, "tithi", max_back=1.5)
        end = _find_angle_time(cursor, h_end_deg, "tithi", max_days=2.0)
        # True end: Karana Tyajyam and Bhadra list the karana's real end,
        # even when it falls after next sunrise.
        ends = end if end else end_jd
        out.append(
            {
                "half_index": h_idx,
                "name": karana_name(h_idx),
                "start_jd": seg_start,
                "ends_at_jd": ends,
                "is_bhadra": karana_name(h_idx) == "Vishti",
            }
        )
        if end and end < end_jd:
            cursor = end + 1e-5
            seg_start = end
        else:
            break
    return out


def _moonsigns_in_window(start_jd: float, end_jd: float) -> List[Dict]:
    out = []
    cursor = start_jd
    safety = 0
    while cursor < end_jd and safety < 4:
        safety += 1
        _, m = _sun_moon_sid(cursor)
        sid = int(m // 30)  # 0-11
        end_deg = (sid + 1) * 30
        end = _find_angle_time(cursor, end_deg, "moon", max_days=3.5)
        ends = min(end, end_jd) if end else end_jd
        out.append(
            {
                "index": sid + 1,
                "name": SIGNS[sid],
                "rashi": RASHI_NAMES[sid],
                "ends_at_jd": ends,
            }
        )
        if end and end < end_jd:
            cursor = end + 1e-5
        else:
            break
    return out


def _udaya_lagna_in_window(
    start_jd: float, end_jd: float, lat: float, lon: float
) -> List[Dict]:
    """Sign transits of the Ascendant over the window."""
    out = []
    cursor = start_jd
    safety = 0
    while cursor < end_jd and safety < 14:
        safety += 1
        asc = _ascendant_at(cursor, lat, lon)
        sign = int(asc // 30)
        end_deg = (sign + 1) * 30
        # Bisect forward up to 4h
        lo, hi = cursor, min(cursor + 4.0 / 24, end_jd + 0.5)
        for _ in range(35):
            mid = (lo + hi) / 2
            a = _ascendant_at(mid, lat, lon)
            d = (a - asc) % 360
            if d >= (end_deg - asc) % 360 - 1e-6 and d > 0:
                hi = mid
            else:
                lo = mid
            if hi - lo < 1e-6:
                break
        end = (lo + hi) / 2
        ends = min(end, end_jd)
        out.append(
            {
                "sign": SIGNS[sign],
                "rashi": RASHI_NAMES[sign],
                "start_jd": cursor,
                "end_jd": ends,
            }
        )
        if end < end_jd:
            cursor = end + 1e-5
        else:
            break
    return out


# ---- Muhurta Timings ----


def _godhuli_start(sunrise_jd: float, sunset_jd: float, geopos, sun_trop: float):
    """Start of Godhuli, which depends on the season (Sun's tropical sign):
    Sagittarius..Pisces - when the Sun's lower limb touches the horizon;
    Aries..Cancer - when the Sun is half set;
    Leo..Scorpio - at full sunset.
    Fitted to DrikPanchang (New Delhi, 23 days across every month of 2026).
    """
    trop_sign = int(sun_trop // 30) + 1
    if trop_sign >= 9:
        flags = swe.BIT_DISC_BOTTOM
    elif trop_sign <= 4:
        flags = swe.BIT_DISC_CENTER
    else:
        return sunset_jd
    return _rise_trans(sunrise_jd, swe.SUN, geopos, swe.CALC_SET, flags) or sunset_jd


def _muhurta_timings(
    sunrise_jd, sunset_jd, next_sunrise_jd, tz, vara_iso=None, godhuli_start_jd=None
):
    """Auspicious muhurtas.

    Abhijit is the middle (8th) of the 15 daytime muhurtas. On weekdays whose
    Dur Muhurtam also falls on the 8th muhurta (Wednesday), Abhijit is not
    observed - the inauspicious Dur Muhurtam overrides it - so we return it as
    None rather than reporting the same window as both auspicious and not.
    """
    if not (sunrise_jd and sunset_jd):
        return {}
    dinaman = sunset_jd - sunrise_jd
    ratriman = (next_sunrise_jd - sunset_jd) if next_sunrise_jd else (1.0 - dinaman)
    muhurta_day = dinaman / 15
    muhurta_night = ratriman / 15

    # Brahma Muhurta: 14th night muhurta (before sunrise) = sunrise - 2*muhurta_night to sunrise - muhurta_night
    brahma_start = sunrise_jd - 2 * muhurta_night
    brahma_end = sunrise_jd - 1 * muhurta_night

    # Pratah / Sayahna Sandhya last 3 night-ghatis (a tenth of the night),
    # ending at sunrise and starting at sunset respectively.
    sandhya = ratriman / 10
    pratah_start = sunrise_jd - sandhya
    pratah_end = sunrise_jd

    # Abhijit: middle of day, 1 muhurta centered on madhyahna. Suppressed on
    # weekdays where Dur Muhurtam occupies the same (8th) muhurta - e.g. Wed.
    madhyahna_jd = (sunrise_jd + sunset_jd) / 2
    abhijit_start = madhyahna_jd - muhurta_day / 2
    abhijit_end = madhyahna_jd + muhurta_day / 2
    abhijit_suppressed = (
        vara_iso is not None and ABHIJIT_MUHURTA_INDEX in DUR_MUHURTA.get(vara_iso, [])
    )

    # Vijay Muhurta: 11th muhurta of day (start = sunrise + 10*muhurta_day)
    vijay_start = sunrise_jd + 10 * muhurta_day
    vijay_end = sunrise_jd + 11 * muhurta_day

    # Godhuli Muhurta: one night-ghati from the seasonal start (_godhuli_start)
    godhuli_start = godhuli_start_jd or sunset_jd
    godhuli_end = godhuli_start + ratriman / 30

    sayahna_start = sunset_jd
    sayahna_end = sunset_jd + sandhya

    # Nishita Muhurta: 8th night muhurta = sunset + 7*muhurta_night to sunset + 8*muhurta_night
    nishita_start = sunset_jd + 7 * muhurta_night
    nishita_end = sunset_jd + 8 * muhurta_night

    return {
        "brahma_muhurta": {
            "start": _iso(brahma_start, tz),
            "end": _iso(brahma_end, tz),
        },
        "pratah_sandhya": {
            "start": _iso(pratah_start, tz),
            "end": _iso(pratah_end, tz),
        },
        "abhijit": None
        if abhijit_suppressed
        else {"start": _iso(abhijit_start, tz), "end": _iso(abhijit_end, tz)},
        "vijay_muhurta": {"start": _iso(vijay_start, tz), "end": _iso(vijay_end, tz)},
        "godhuli_muhurta": {
            "start": _iso(godhuli_start, tz),
            "end": _iso(godhuli_end, tz),
        },
        "sayahna_sandhya": {
            "start": _iso(sayahna_start, tz),
            "end": _iso(sayahna_end, tz),
        },
        "nishita_muhurta": {
            "start": _iso(nishita_start, tz),
            "end": _iso(nishita_end, tz),
        },
        "madhyahna": _iso(madhyahna_jd, tz),
    }


def _dur_muhurtam(sunrise_jd, sunset_jd, next_sunrise_jd, vara_iso, tz):
    """Dur Muhurtam windows by weekday.

    Each entry is one of the 15 muhurtas of the day (sunrise to sunset) or,
    on Tuesday, of the night (sunset to next sunrise); `period` says which
    span `muhurta_number` counts in.
    """
    if not (sunrise_jd and sunset_jd):
        return []
    spans = [("day", sunrise_jd, sunset_jd, DUR_MUHURTA)]
    if next_sunrise_jd:
        spans.append(("night", sunset_jd, next_sunrise_jd, DUR_MUHURTA_NIGHT))
    result = []
    for period, span_start, span_end, table in spans:
        muhurta = (span_end - span_start) / 15
        for idx in table.get(vara_iso, []):
            result.append(
                {
                    "muhurta_number": idx,
                    "period": period,
                    "start": _iso(span_start + (idx - 1) * muhurta, tz),
                    "end": _iso(span_start + idx * muhurta, tz),
                }
            )
    return result


# ---- Tarabalam / Chandrabalam ----


def tara_position(birth_nak_idx: int, current_nak_idx: int) -> int:
    """1-9 position of the transit nakshatra in the tara cycle counted from the
    janma nakshatra (both 0-26): 1 Janma, 2 Sampat, ... 9 Ati Mitra."""
    return (current_nak_idx - birth_nak_idx) % 9 + 1


def chandra_house(birth_sign_id: int, current_sign_id: int) -> int:
    """1-12 house of the transit Moon counted from the janma rashi (both 1-12)."""
    return (current_sign_id - birth_sign_id) % 12 + 1


def _good_tara_births(current_nak_idx: int) -> List[Dict]:
    """Birth nakshatras for which the transit nakshatra falls on a good tara."""
    return [
        {"nakshatra": NAKSHATRAS[n], "index": n + 1}
        for n in range(27)
        if tara_position(n, current_nak_idx) in GOOD_TARA_POSITIONS
    ]


def _good_chandra_births(current_sign_id: int) -> List[Dict]:
    """Birth rashis for which the transit Moon sits in a good house."""
    return [
        {"rashi": RASHI_NAMES[s - 1], "index": s}
        for s in range(1, 13)
        if chandra_house(s, current_sign_id) in GOOD_CHANDRA_HOUSES
    ]


def _tarabalam(nakshatras_iso: List[Dict]) -> Dict:
    """Good-Tarabalam list per nakshatra segment of the panchang day.

    DrikPanchang publishes one list per transit nakshatra ("till HH:MM", then
    "till next day sunrise"). `good_nakshatras` mirrors the sunrise segment for
    older clients."""
    segments = [
        {
            "nakshatra": seg["name"],
            "index": seg["index"],
            "ends_at": seg["ends_at"],
            "good_nakshatras": _good_tara_births(seg["index"] - 1),
        }
        for seg in nakshatras_iso
    ]
    return {
        "good_nakshatras": segments[0]["good_nakshatras"] if segments else [],
        "segments": segments,
    }


def _chandrabalam(moonsigns_iso: List[Dict]) -> Dict:
    """Good-Chandrabalam list per Moon-sign segment of the panchang day."""
    segments = [
        {
            "rashi": seg["rashi"],
            "index": seg["index"],
            "ends_at": seg["ends_at"],
            "good_rashis": _good_chandra_births(seg["index"]),
        }
        for seg in moonsigns_iso
    ]
    return {
        "good_rashis": segments[0]["good_rashis"] if segments else [],
        "segments": segments,
    }


# ---- Lunar month (Chaitradi) ----


def _new_moon(jd: float, forward: bool) -> float:
    """The new moon at or before `jd` (forward=False) or after it (True).

    Driven only by the true Moon - Sun elongation: step towards the new moon
    by the remaining elongation at MAX_ELONGATION_RATE (faster than the Moon
    ever gains on the Sun, so a step can never overshoot), then bisect once
    the new moon is within one tithi.
    """
    t = jd
    for _ in range(40):
        s, m = _sun_moon_sid(t)
        elong = (m - s) % 360
        gap = (360 - elong) if forward else elong
        if gap < 12.0:
            break
        t += (gap if forward else -gap) / MAX_ELONGATION_RATE
    if forward:
        return _find_angle_time(t, 0.0, "tithi", max_days=2.0)
    return _segment_start(t, 0.0, "tithi", max_back=2.0)


def _amanta_month(jd: float) -> tuple:
    """(amanta month 1 = Chaitra .. 12 = Phalguna, is_adhika) for the lunar
    month containing `jd`.

    The month runs new moon to new moon and is named after the solar ingress
    inside it: Sun entering Mesha makes it Vaishakha, and so on. A month with
    no ingress is the adhika of the month that follows. Same rule as
    festivals._build_months, which is pinned to DrikPanchang.
    """
    start = _new_moon(jd, forward=False)
    end = _new_moon(jd, forward=True)
    sign_start = int(_sun_moon_sid(start + 1e-4)[0] // 30) + 1
    sign_end = int(_sun_moon_sid(end - 1e-4)[0] // 30) + 1
    if sign_start == sign_end:
        return sign_end % 12 + 1, True
    return sign_end, False


def _chandramasa(tithi_idx: int, jd: float) -> Dict:
    """Amanta and Purnimanta lunar month names at `jd`.

    Purnimanta months end on the full moon, so in Krishna paksha the
    Purnimanta name runs one month ahead of the Amanta name (an adhika month
    keeps one name throughout).
    """
    amanta, adhika = _amanta_month(jd)
    if adhika or tithi_idx <= 15:
        purnimanta = amanta
    else:
        purnimanta = amanta % 12 + 1
    return {
        "amanta": CHANDRA_MASA[amanta - 1],
        "purnimanta": CHANDRA_MASA[purnimanta - 1],
        "amanta_index": amanta,
        "adhika": adhika,
    }


# ---- Pravishte (solar day count in current nirayana solar month) ----
# Already computed by _nirayana_solar_date["day"]


# ---- Main comprehensive function ----


def compute_detailed_panchang(
    target_date: str,
    latitude: float,
    longitude: float,
    timezone_name: Optional[str] = None,
) -> Dict[str, Any]:
    """Compute Drik-style comprehensive Panchang for given local date.

    Panchang is always computed with the Lahiri (Chitrapaksha) ayanamsa - the
    Drik Panchang standard. The sidereal_context pins that mode for the whole
    computation so a concurrent /calculate with another ayanamsa can never
    shift tithi/nakshatra boundaries or the udaya lagna mid-request.
    """
    with sidereal_context("lahiri"):
        return _compute_detailed_panchang_locked(
            target_date, latitude, longitude, timezone_name
        )


def _compute_detailed_panchang_locked(
    target_date: str,
    latitude: float,
    longitude: float,
    timezone_name: Optional[str] = None,
) -> Dict[str, Any]:
    if not timezone_name:
        timezone_name = _TF.timezone_at(lat=latitude, lng=longitude) or "UTC"
    tz = pytz.timezone(timezone_name)

    y, mo, d = [int(x) for x in target_date.split("-")]
    greg_date = date_cls(y, mo, d)

    local_midnight = tz.localize(datetime(y, mo, d, 0, 0))
    utc_midnight = local_midnight.astimezone(pytz.utc)
    jd_start = swe.julday(
        utc_midnight.year,
        utc_midnight.month,
        utc_midnight.day,
        utc_midnight.hour + utc_midnight.minute / 60,
    )

    geopos = (longitude, latitude, 0)

    # Rise / set
    sunrise_jd = _rise_trans(jd_start, swe.SUN, geopos, swe.CALC_RISE)
    sunset_jd = _rise_trans(jd_start, swe.SUN, geopos, swe.CALC_SET)
    if sunrise_jd and sunset_jd and sunset_jd < sunrise_jd:
        sunset_jd = _rise_trans(sunrise_jd, swe.SUN, geopos, swe.CALC_SET)
    next_sunrise_jd = _rise_trans(
        sunset_jd if sunset_jd else jd_start + 0.5, swe.SUN, geopos, swe.CALC_RISE
    )

    dinaman_h = (sunset_jd - sunrise_jd) * 24 if sunrise_jd and sunset_jd else None
    ratriman_h = (
        (next_sunrise_jd - sunset_jd) * 24 if next_sunrise_jd and sunset_jd else None
    )

    ref_jd = sunrise_jd if sunrise_jd else jd_start
    end_of_day_jd = next_sunrise_jd if next_sunrise_jd else ref_jd + 1.0

    # Moonrise / moonset belong to the Vedic day (sunrise to next sunrise); a
    # day the Moon does not rise or set in has none.
    moonrise_jd = _rise_trans(ref_jd, swe.MOON, geopos, swe.CALC_RISE, MOON_RISE_FLAGS)
    moonset_jd = _rise_trans(ref_jd, swe.MOON, geopos, swe.CALC_SET, MOON_RISE_FLAGS)
    if moonrise_jd and moonrise_jd >= end_of_day_jd:
        moonrise_jd = None
    if moonset_jd and moonset_jd >= end_of_day_jd:
        moonset_jd = None

    sun_sid, moon_sid = _sun_moon_sid(ref_jd)
    sun_trop = _sun_trop(ref_jd)
    sun_sign_id = int(sun_sid // 30) + 1
    moon_sign_id = int(moon_sid // 30) + 1

    # Sun Nakshatra + Pada
    sun_nak_idx = int(sun_sid // NAK_SPAN)
    sun_pada = int((sun_sid - sun_nak_idx * NAK_SPAN) // (NAK_SPAN / 4)) + 1
    # End of Sun's current pada
    sun_pada_end_deg = sun_nak_idx * NAK_SPAN + sun_pada * (NAK_SPAN / 4)
    sun_pada_end_jd = _find_angle_time(ref_jd, sun_pada_end_deg, "sun", max_days=6.0)

    # Weekday (Drik: based on sunrise)
    if sunrise_jd:
        ysr, msr, dsr, hsr = swe.revjul(sunrise_jd)
        local_sr = datetime(ysr, msr, dsr, int(hsr), tzinfo=pytz.utc).astimezone(tz)
        vara_iso = local_sr.isoweekday()
    else:
        vara_iso = greg_date.isoweekday()

    # Five limbs in the window (sunrise to next sunrise) - capture transitions
    tithis = _tithis_in_window(ref_jd, end_of_day_jd)
    nakshatras = _nakshatras_in_window(ref_jd, end_of_day_jd)
    yogas = _yogas_in_window(ref_jd, end_of_day_jd)
    karanas = _karanas_in_window(ref_jd, end_of_day_jd)
    moonsigns = _moonsigns_in_window(ref_jd, end_of_day_jd)
    padas = _nakshatra_padas_in_window(ref_jd, end_of_day_jd)
    udaya_lagnas = _udaya_lagna_in_window(ref_jd, end_of_day_jd, latitude, longitude)
    naks_with_bounds = _nakshatras_with_bounds(ref_jd, end_of_day_jd)

    # Convert JD -> ISO for the transitions
    def _attach_iso(items, jd_key="ends_at_jd"):
        out = []
        for it in items:
            cp = dict(it)
            cp["ends_at"] = _iso(it[jd_key], tz)
            cp.pop(jd_key, None)
            if "start_jd" in cp:
                cp["starts_at"] = _iso(cp["start_jd"], tz)
                cp.pop("start_jd", None)
            out.append(cp)
        return out

    tithis_iso = _attach_iso(tithis)
    nakshatras_iso = _attach_iso(nakshatras)
    yogas_iso = _attach_iso(yogas)
    karanas_iso = _attach_iso(karanas)
    moonsigns_iso = _attach_iso(moonsigns)
    padas_iso = _attach_iso(padas)
    udaya_iso = []
    for it in udaya_lagnas:
        udaya_iso.append(
            {
                "sign": it["sign"],
                "rashi": it["rashi"],
                "start": _iso(it["start_jd"], tz),
                "end": _iso(it["end_jd"], tz),
            }
        )

    # Current state (first entry of each)
    current_tithi = tithis_iso[0] if tithis_iso else None
    current_nak = nakshatras_iso[0] if nakshatras_iso else None
    current_yoga = yogas_iso[0] if yogas_iso else None
    current_karana = karanas_iso[0] if karanas_iso else None
    current_moonsign = moonsigns_iso[0] if moonsigns_iso else None

    # Inauspicious / auspicious windows
    segs = _eight_segments(sunrise_jd, sunset_jd, tz)
    rahu = segs[RAHU_KAAL_SEGMENT[vara_iso] - 1] if segs else None
    yama = segs[YAMAGANDA_SEGMENT[vara_iso] - 1] if segs else None
    gulika = segs[GULIKA_SEGMENT[vara_iso] - 1] if segs else None
    dur_muhurtas = _dur_muhurtam(sunrise_jd, sunset_jd, next_sunrise_jd, vara_iso, tz)

    godhuli_start_jd = (
        _godhuli_start(sunrise_jd, sunset_jd, geopos, sun_trop)
        if sunrise_jd and sunset_jd
        else None
    )
    aus = _muhurta_timings(
        sunrise_jd, sunset_jd, next_sunrise_jd, tz, vara_iso, godhuli_start_jd
    )

    # Varjyam + Amrit Kalam + Sarvartha/Amrita Siddhi Yoga
    va = _compute_varjyam_amrit(naks_with_bounds, tz, ref_jd, end_of_day_jd)
    siddhi = _compute_siddhi_yogas(
        naks_with_bounds, vara_iso, tz, ref_jd, end_of_day_jd
    )

    # Tyajyam (nakshatra, tithi, vara, lagna, amritadi yogam)
    tyajyam = compute_tyajyam(
        nakshatras_with_bounds=naks_with_bounds,
        tithis_in_window=tithis,
        sunrise_jd=sunrise_jd,
        next_sunrise_jd=next_sunrise_jd,
        weekday_iso=vara_iso,
        iso_fn=_iso,
        tz=tz,
    )
    tyajyam["lagna_tyajyam"] = compute_lagna_tyajyam(udaya_lagnas, _iso, tz)
    tyajyam["karana_tyajyam"] = compute_karana_tyajyam(karanas, _iso, tz)
    tyajyam["tithi_lagna_tyajyam"] = compute_tithi_lagna_tyajyam(
        tithis, udaya_lagnas, _iso, tz
    )
    tyajyam["dosha_tyajyam"] = compute_dosha_tyajyam(
        sunrise_jd, next_sunrise_jd, _iso, tz
    )

    # Bhadra (any Vishti karana period in window), clipped to the panchang
    # day: a Bhadra still running at the next sunrise belongs to that day's
    # list too. karana_sequence keeps the true end.
    bhadra = []
    prev_end_jd = ref_jd
    for k in karanas:
        if karana_name(k["half_index"]) == "Vishti" and prev_end_jd < end_of_day_jd:
            bhadra.append(
                {
                    "start": _iso(prev_end_jd, tz),
                    "end": _iso(min(k["ends_at_jd"], end_of_day_jd), tz),
                }
            )
        prev_end_jd = k["ends_at_jd"]

    kharmas = _kharmas(ref_jd, end_of_day_jd, tz)

    # Samvat / calendars
    civil = _national_civil_date(greg_date)

    # Chandramasa (Purnimanta / Amanta)
    chandramasa = _chandramasa(current_tithi["index"] if current_tithi else 1, ref_jd)
    amanta_idx = chandramasa["amanta_index"]

    # Vikram Samvat turns over on Chaitra Shukla Pratipada, which falls in
    # March or April; in those two months the lunar month decides.
    if greg_date.month in (3, 4):
        vikram_new_year_passed = amanta_idx in (1, 2, 3)
    else:
        vikram_new_year_passed = greg_date.month > 4
    vikram_year = greg_date.year + (57 if vikram_new_year_passed else 56)
    # Gujarati Samvat turns over on Kartika Shukla Pratipada, so it is one
    # behind Vikram from Chaitra through Ashwina.
    gujarati_year = vikram_year if amanta_idx >= 8 else vikram_year - 1
    # The lunar Shaka year turns over with Vikram (the fixed 22 March start
    # only applies to the national civil calendar below).
    shaka_year = vikram_year - 135

    shaka_samvatsara = _shaka_samvatsara(shaka_year)
    vikram_samvatsara = _vikram_samvatsara(vikram_year)

    # Nirayana solar date (Pravishte)
    niriyana_month = _nirayana_solar_date(greg_date, tz, geopos)
    national_nirayana = _national_nirayana_date(greg_date)

    # Ritu / Ayana
    ritu = _ritu_ayana(sun_sid, sun_trop, amanta_idx)

    # Other calendars
    KALI_START_JD = 588465.5  # Feb 18, 3102 BCE midnight
    RATA_DIE_EPOCH_JD = 1721424.5  # Jan 1, 1 CE midnight

    # JD at local noon for reporting
    noon_local = tz.localize(datetime(y, mo, d, 12, 0))
    noon_utc = noon_local.astimezone(pytz.utc)
    noon_jd = swe.julday(
        noon_utc.year,
        noon_utc.month,
        noon_utc.day,
        noon_utc.hour + noon_utc.minute / 60,
    )
    ayanamsha = swe.get_ayanamsa_ut(noon_jd)
    kali_ahargana = int(round(noon_jd - KALI_START_JD))
    # Elapsed Kali years, turning over with the lunar Shaka year (Chaitra
    # Shukla Pratipada), as DrikPanchang shows it: Shaka 1948 = Kali 5127.
    kali_year = shaka_year + 3179
    julian_day = round(noon_jd - 0.5, 2)  # conventional civil JD at midnight
    modified_jd = int(noon_jd - 2400000.5)
    rata_die = int(noon_jd - RATA_DIE_EPOCH_JD)

    # Tarabalam & Chandrabalam - one list per nakshatra / Moon-sign segment
    tara = _tarabalam(nakshatras_iso)
    chandra = _chandrabalam(moonsigns_iso)

    # Shool & Vasa
    disha_shool = DISHA_SHOOL[vara_iso]
    rahu_vasa = RAHU_VASA[vara_iso]
    chandra_vasa = CHANDRA_VASA[moon_sign_id]

    # Lookup-style yoga extras - only keeping the two whose canonical formula
    # we've verified against drikpanchang. Mantri Mandala / Homahuti /
    # Agnivāsa / Śivavāsa / Kumbha Cakra each need authoritative tables we
    # don't have and the speculative formulas disagreed with the reference.
    from panchang_extras import detect_ganda_mula, detect_ravi_yoga

    ganda = detect_ganda_mula(nakshatras, ref_jd, end_of_day_jd)
    ravi = detect_ravi_yoga(nakshatras, sun_nak_idx + 1, ref_jd, end_of_day_jd)
    extras = {
        "ganda_mula": (
            {
                "nakshatra": ganda["nakshatra"],
                "start": _iso(ganda["start_jd"], tz),
                "ends_at": _iso(ganda["end_jd"], tz),
            }
            if ganda
            else None
        ),
        "ravi_yoga": (
            {"start": _iso(ravi["start_jd"], tz), "end": _iso(ravi["end_jd"], tz)}
            if ravi
            else None
        ),
    }

    # Gowri Panchangam (Tamil/Telugu) - 8 day-segments + 8 night-segments.
    gowri = compute_gowri_panchang(
        sunrise_iso=_iso(sunrise_jd, tz),
        sunset_iso=_iso(sunset_jd, tz),
        next_sunrise_iso=_iso(next_sunrise_jd, tz),
        weekday_iso=vara_iso,
        timezone_name=timezone_name,
    )

    tyajyam["gowri_tyajyam"] = compute_gowri_tyajyam(gowri)

    # Hora - 12 day-horas + 12 night-horas, planetary cycle.
    hora = compute_hora(
        sunrise_iso=_iso(sunrise_jd, tz),
        sunset_iso=_iso(sunset_jd, tz),
        next_sunrise_iso=_iso(next_sunrise_jd, tz),
        weekday_iso=vara_iso,
        timezone_name=timezone_name,
    )

    # Nalla Neram - auspicious hora windows minus Rahu/Yama/Gulika.
    inauspicious_for_nalla = {
        "rahu_kalam": rahu,
        "yamaganda": yama,
        "gulika_kalam": gulika,
    }
    nalla = compute_nalla_neram(hora["day"], inauspicious_for_nalla) if hora else []

    # Tamil solar calendar (Nirayana) - month/date/year-cycle from sidereal Sun,
    # plus Nokku/Kari/Thaniya day classifications (sunrise nakshatra drives Nokku).
    tamil_cal = compute_tamil_calendar(
        target_date,
        timezone_name,
        nakshatra_index=int(current_nak["index"]) if current_nak else None,
    )

    tyajyam["tamil_month_avoidables"] = compute_tamil_month_avoidables(
        tamil_cal["tamil_month"]["id"] if tamil_cal else None,
        tithis,
        naks_with_bounds,
        udaya_lagnas,
        _iso,
        tz,
    )

    return {
        "date": target_date,
        "location": {
            "latitude": latitude,
            "longitude": longitude,
            "timezone": timezone_name,
        },
        "sun_moon": {
            "sunrise": _iso(sunrise_jd, tz),
            "sunset": _iso(sunset_jd, tz),
            "moonrise": _iso(moonrise_jd, tz),
            "moonset": _iso(moonset_jd, tz),
            "next_sunrise": _iso(next_sunrise_jd, tz),
            "dinaman_hours": round(dinaman_h, 4) if dinaman_h else None,
            "ratriman_hours": round(ratriman_h, 4) if ratriman_h else None,
            "madhyahna": aus.get("madhyahna"),
        },
        "vara": {
            "index": vara_iso,
            "sanskrit": VARA_NAMES[vara_iso],
            "english": VARA_ENGLISH[vara_iso],
        },
        "panchang": {
            "tithi": current_tithi,
            "tithi_sequence": tithis_iso,
            "nakshatra": current_nak,
            "nakshatra_sequence": nakshatras_iso,
            "yoga": current_yoga,
            "yoga_sequence": yogas_iso,
            "karana": current_karana,
            "karana_sequence": karanas_iso,
            "paksha": (
                "Shukla Paksha"
                if current_tithi and current_tithi["index"] <= 15
                else "Krishna Paksha"
            ),
        },
        "rashi_nakshatra": {
            "moonsign": current_moonsign,
            "moonsign_sequence": moonsigns_iso,
            "sunsign": {
                "index": sun_sign_id,
                "sign": SIGNS[sun_sign_id - 1],
                "rashi": RASHI_NAMES[sun_sign_id - 1],
                "longitude": round(sun_sid, 4),
            },
            "surya_nakshatra": {
                "index": sun_nak_idx + 1,
                "name": NAKSHATRAS[sun_nak_idx],
                "pada": sun_pada,
                "ends_at": _iso(sun_pada_end_jd, tz) if sun_pada_end_jd else None,
            },
            "moon_nakshatra_padas": padas_iso,
        },
        "lunar_month": {
            "samvatsara_shaka": shaka_samvatsara,
            "samvatsara_vikram": vikram_samvatsara,
            "vikram_samvat": vikram_year,
            "shaka_samvat": shaka_year,
            "gujarati_samvat": gujarati_year,
            "chandramasa_amanta": chandramasa["amanta"],
            "chandramasa_purnimanta": chandramasa["purnimanta"],
            "chandramasa_adhika": chandramasa["adhika"],
            "paksha": (
                "Shukla Paksha"
                if current_tithi and current_tithi["index"] <= 15
                else "Krishna Paksha"
            ),
            "pravishte_day": niriyana_month["day"],
            "nirayana_solar_month": niriyana_month["month"],
        },
        "ritu_ayana": ritu,
        "auspicious_timings": {
            "brahma_muhurta": aus.get("brahma_muhurta"),
            "pratah_sandhya": aus.get("pratah_sandhya"),
            "abhijit": aus.get("abhijit"),
            "vijay_muhurta": aus.get("vijay_muhurta"),
            "godhuli_muhurta": aus.get("godhuli_muhurta"),
            "sayahna_sandhya": aus.get("sayahna_sandhya"),
            "nishita_muhurta": aus.get("nishita_muhurta"),
            "amrit_kalam": va["amrit_kalam"],
            "sarvartha_siddhi_yoga": siddhi["sarvartha_siddhi"],
            "amrita_siddhi_yoga": siddhi["amrita_siddhi"],
        },
        "inauspicious_timings": {
            "rahu_kalam": rahu,
            "yamaganda": yama,
            "gulika_kalam": gulika,
            "dur_muhurtam": dur_muhurtas,
            "bhadra": bhadra,
            "varjyam": va["varjyam"],
        },
        "udaya_lagna": udaya_iso,
        "chandrabalam": chandra,
        "tarabalam": tara,
        "shool_vasa": {
            "disha_shool": disha_shool,
            "rahu_vasa": rahu_vasa,
            "chandra_vasa": chandra_vasa,
        },
        "yogas_extra": {
            "ganda_mula": extras["ganda_mula"],
            "ravi_yoga": extras["ravi_yoga"],
        },
        "kharmas": kharmas,
        "gowri_panchang": gowri,
        "hora": hora,
        "tyajyam": tyajyam,
        "nalla_neram": nalla,
        "tamil_calendar": tamil_cal,
        "calendars": {
            "kali_year": kali_year,
            "kali_ahargana_days": kali_ahargana,
            "julian_day": julian_day,
            "modified_julian_day": modified_jd,
            "rata_die": rata_die,
            "ayanamsha_lahiri": round(ayanamsha, 6),
            "national_civil_date": {
                "month": civil["month"],
                "day": civil["day"],
                "shaka_year": civil["shaka_year"],
            },
            "national_nirayana_date": {
                "month": national_nirayana["month"],
                "day": national_nirayana["day"],
                "shaka_year": national_nirayana["shaka_year"],
            },
        },
    }


def _eight_segments(sunrise_jd, sunset_jd, tz):
    if not (sunrise_jd and sunset_jd):
        return None
    seg = (sunset_jd - sunrise_jd) / 8
    out = []
    for i in range(8):
        s = sunrise_jd + i * seg
        e = s + seg
        out.append({"start": _iso(s, tz), "end": _iso(e, tz)})
    return out

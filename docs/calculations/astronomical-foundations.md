# Astronomical foundations

Everything on the site is derived from four raw quantities that come from the
Swiss Ephemeris: ecliptic longitudes (and speeds) of the bodies, rise / set
instants, the sidereal ascendant, and eclipse instants. This page documents how
those are requested and the shared helpers every other page builds on.

Legend used across these pages for the **kind** of a rule:

- **Astronomical** - computed from the ephemeris; a different engine with the
  same settings should agree to the stated tolerance.
- **Convention** - a traditional rule applied to astronomical inputs (how a day
  is divided, which instant is the reference, which orb is used).
- **Lookup** - a fixed table keyed by weekday, nakshatra, tithi or sign.

## Ephemeris engine

| Item | Value | Where |
| --- | --- | --- |
| Library | PySwissEph (`swisseph`) | every calculation module |
| Data files | `backend/ephe/*.se1` (Swiss Ephemeris, JPL DE431 based) | `calculator.py`, `swe.set_ephe_path(EPHE_PATH)` at import |
| Position flag | `swe.FLG_SWIEPH` (+ `FLG_SIDEREAL`, + `FLG_SPEED` where speed is needed) | `calculator.compute_chart`, `advanced_panchang._sun_moon_sid`, `transits._state` |
| Reference frame | Geocentric, apparent (light-time, aberration, nutation applied - the Swiss Ephemeris default) | no `FLG_TOPOCTR`, `FLG_TRUEPOS` or `FLG_HELCTR` is passed anywhere |
| Time scale | Universal Time: `swe.julday(...)` + `swe.calc_ut(...)`; Delta T is applied inside Swiss Ephemeris | all modules |

Notes and edge cases:

- **Geocentric, not topocentric.** The Moon's topocentric parallax (up to about
  1 degree) is not applied. This matches the convention of published panchangas
  (tithi and nakshatra are geocentric), but it is a convention, not a law.
- If the `.se1` files are missing, Swiss Ephemeris silently falls back to the
  lower-precision Moshier model. Results stay plausible but drift by arc-seconds;
  never delete or move `backend/ephe/`.
- **The ephemeris path is process-global and set only by `calculator.py` and
  `transits.py`.** `advanced_panchang.py`, `festivals.py` and `muhurta.py` do
  not call `swe.set_ephe_path` themselves. The API server imports `calculator`
  first, so production always uses the `.se1` files. A script or test that
  imports only the panchang module gets Moshier positions instead: for
  2026-09-17 the Moon differs by 0.00008 degree and Moon-based end times by
  1 to 3 seconds. All numbers in these pages are the Swiss Ephemeris
  (production) values. To reproduce them from a Python shell,
  `import calculator` before calling the panchang functions.
- The observer's position is used only for rise / set, the ascendant, and the
  time zone lookup. Elevation is always 0 m.

## Julian Day and time zones

**Kind:** astronomical (time scale conversion).

- Birth charts (`calculator.compute_chart`): the local wall-clock time is
  localized with `pytz` (`tz.localize(naive)`), converted to UTC, and turned into
  a Julian Day with
  `swe.julday(Y, M, D, hour + minute/60 + second/3600)` (Gregorian calendar, UT).
  Birth time is accepted to the minute (`HH:MM`); there is no seconds field.
- Panchang (`advanced_panchang.compute_detailed_panchang`): the Julian Day of
  **local midnight** of the requested civil date is the search start; all
  results are converted back to the local zone by `_jd_to_local`, which rounds
  to the nearest second.
- Time zone: an explicit IANA name (`timezone` / `tz` request field) wins;
  otherwise `timezonefinder` resolves it from latitude / longitude. DST and
  historical offsets come from the IANA database via `pytz`.

Edge cases:

- `tz.localize` is called with the pytz default (`is_dst=False`), so an
  ambiguous wall-clock time (the repeated hour when DST ends) resolves to
  standard time, and a non-existent time (the skipped hour) is also read with
  the standard-time offset. Neither case raises or is **surfaced to the
  user** - see the open questions in
  [`../calculation-reference.md`](../calculation-reference.md).
- Local Mean Time before a zone was standardised is whatever the IANA database
  records for that zone (for example `Asia/Kolkata` before 1906).

Worked example (see `tests/test_docs_examples.py`): 1990-01-01 12:00
`Asia/Kolkata` = 1990-01-01 06:30 UTC = JD 2447892.7708333.

## Ayanamsa (sidereal zodiac)

**Kind:** astronomical value, selected by convention. Source: `ayanamsa.py`.

Sidereal longitude = tropical longitude - ayanamsa. Swiss Ephemeris does the
subtraction when `FLG_SIDEREAL` is set and a sidereal mode is selected.

| `ayanamsa` id | Swiss Ephemeris mode | Notes |
| --- | --- | --- |
| `lahiri` (default) | `SIDM_LAHIRI` | N.C. Lahiri / Chitrapaksha |
| `kp_new` | `SIDM_KRISHNAMURTI_VP291` | KP New |
| `kp_old` | `SIDM_KRISHNAMURTI` | KP Old |
| `raman` | `SIDM_RAMAN` | B.V. Raman |
| `kp_khullar` | `SIDM_TRUE_CITRA` | KP Khullar - mapped to True Chitra |
| `manoj` | `SIDM_LAHIRI_ICRC` | Lahiri ICRC |
| `sayan` | none (flag 0) | Tropical zodiac |

- `sidereal_context(ayanamsa_id)` takes a process-wide re-entrant lock, calls
  `swe.set_sid_mode`, and yields `(flag, label)`. All sidereal math must run
  inside it because the sidereal mode is global to the process and the API
  handlers run on a thread pool.
- An unknown id falls back to Lahiri (no error).
- **Only the birth chart (`/api/calculate`, `/api/print-pdf`) honours the
  selector.** Panchang, Muhurta, Transits, Festivals, the Tamil calendar and
  Sade Sati are always Lahiri.
- The reported `birth.ayanamsa` is `swe.get_ayanamsa_ut(jd)` for the birth
  instant; the panchang reports `calendars.ayanamsha_lahiri` at local noon.

Worked example: Lahiri ayanamsa at 1990-01-01 06:30 UTC = 23.717417 degrees;
at sunrise in New Delhi on 2026-09-17 = 24.230211 degrees.

## Sun, Moon and planet longitudes

**Kind:** astronomical.

| Use | Function | Flags |
| --- | --- | --- |
| Chart bodies | `calculator.compute_chart` | `sidereal_flag \| FLG_SWIEPH \| FLG_SPEED` |
| Panchang Sun / Moon | `advanced_panchang._sun_moon_sid(jd)` (memoised) | `FLG_SIDEREAL \| FLG_SWIEPH` |
| Tropical Sun (ritu, ayana) | `advanced_panchang._sun_trop(jd)` | `FLG_SWIEPH` |
| Transit state | `transits._state(jd, planet)` | `FLG_SWIEPH \| FLG_SIDEREAL \| FLG_SPEED` |

Derived quantities (`calculator.py`):

- Sign: `sign = floor(lon / 30) + 1` (1 = Aries ... 12 = Pisces).
- Degree in sign: `lon mod 30`, formatted `DD° MM' SS"` by `format_dms`
  (seconds rounded to the nearest whole second).
- Nakshatra: `index = floor(lon / (360/27))` (0 = Ashwini), pada =
  `floor((lon mod 13.3333) / 3.3333) + 1`, lord =
  `NAKSHATRA_LORDS[index mod 9]` (Ketu, Venus, Sun, Moon, Mars, Rahu, Jupiter,
  Saturn, Mercury).
- Rahu is the **mean** lunar node (`swe.MEAN_NODE`); Ketu = Rahu + 180 degrees.
  The true node is not offered.
- Uranus, Neptune and Pluto are computed and placed but take no part in
  dashas, ashtakavarga, karakas or friendship tables.

## Root finding for boundary instants

Every "ends at" time (tithi, nakshatra, yoga, karana, sign ingress, lagna
change, sankranti) is the root of an angle function of time.

| Helper | Method | Stop condition | Precision |
| --- | --- | --- | --- |
| `advanced_panchang._find_angle_time` | bisection on a wrapped angle difference | 40 iterations or bracket < 1e-8 day | about 1 ms before the 1 s output rounding |
| `advanced_panchang._segment_start` | same, searching backwards for the start of the running segment | same | same |
| `transits._refine_boundary` | bisection between two daily (Moon: 6-hourly) samples | 28 iterations | well under 1 s |
| `transits._refine_zero_speed` | bisection on the sign of the longitudinal speed | 28 iterations | station time to under 1 s |
| `sade_sati._refine_boundary` | bisection between daily samples | 20 iterations | under 1 s; output is a date |
| `muhurta._elongation_crossing`, `_sankranti_jd` | Newton steps on the mean rate | 8 / 10 steps or residual < 1e-4 degrees | under 1 minute |
| `advanced_panchang._nirayana_solar_date` | bisection over the previous 40 days | bracket < 1e-5 day | under 1 s |

Rounding: `_jd_to_local` rounds to the nearest second, so two boundaries that
are equal in JD always print the same second. Hora and Gowri segment times are
computed with `datetime` arithmetic on the already rounded sunrise / sunset and
may carry fractional seconds in the API output.

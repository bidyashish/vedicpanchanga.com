# Sunrise, sunset and the panchang day

Source: `advanced_panchang.py` (`_rise_trans`, `_compute_detailed_panchang_locked`).
The same helper is reused by `festivals.py`.

## Sunrise / sunset / moonrise / moonset

**Kind:** astronomical, with a convention for which rim of the disc counts.

| Item | Value |
| --- | --- |
| Call | `swe.rise_trans(jd_start, body, CALC_RISE or CALC_SET, (lon, lat, 0))` |
| Disc reference (Sun) | **Upper limb** (Swiss Ephemeris default; `BIT_DISC_CENTER` is not passed) |
| Refraction (Sun) | Applied, standard atmosphere (default pressure and temperature) |
| Moon | **Centre of the disc, no refraction** (`BIT_DISC_CENTER \| BIT_NO_REFRACTION`, `MOON_RISE_FLAGS`). This is the DrikPanchang convention; pinned to the minute in `test_drik_delhi_2026.py` |
| Observer elevation | 0 m, no horizon dip |
| Inputs | latitude and longitude in decimal degrees (north / east positive), civil date |
| Output | ISO 8601 local time, rounded to the second |

Algorithm:

1. `jd_start` = Julian Day (UT) of local midnight of the requested date.
2. Sunrise = first rise after `jd_start`; sunset = first set after `jd_start`.
3. If that sunset is before the sunrise (possible when local midnight falls in
   daylight at high latitude or with unusual zone offsets), sunset is searched
   again starting from sunrise.
4. Next sunrise = first rise after sunset.
5. Moonrise and moonset = first rise / set of the Moon after **sunrise**, kept
   only if it falls before the next sunrise (the panchang day). They are
   independent searches, so moonset can be earlier than moonrise. Roughly once
   a lunation the Moon does not rise (or set) inside the panchang day; the
   field is then `null`.

Derived values:

- `dinaman_hours` = sunset - sunrise; `ratriman_hours` = next sunrise - sunset.
- `madhyahna` = midpoint of sunrise and sunset (not the Sun's meridian transit).

Edge cases:

- **Polar day / night.** When the Sun does not rise or set, `swe.rise_trans`
  returns a non-zero status and `_rise_trans` returns `None`. Everything that
  divides the day (Rahu Kalam, muhurtas, hora, Gowri) is then omitted. There is
  no fallback convention for latitudes above the polar circles.
- Upper limb with refraction makes sunrise about 1 minute earlier (and sunset
  later) than the disc-centre geometric definition some Indian almanacs use.
  DrikPanchang uses the upper-limb convention; that is the oracle this project
  is pinned against.

## The panchang day and the reference instant

**Kind:** convention.

- The panchang day runs from **local sunrise to the next local sunrise**.
- The tithi, nakshatra, yoga and karana "of the day" are the ones running at
  **sunrise** (udaya). The `*_sequence` lists give every element that occurs
  between sunrise and next sunrise, each with its true start and end instants.
- End instants are **not clipped** to the next sunrise: an element that runs
  past the following sunrise reports its real end on the following civil day.
- Vara (weekday) is the ISO weekday of the civil date of the local sunrise
  (1 = Monday ... 7 = Sunday). A birth or event between midnight and sunrise
  therefore belongs to the previous vara in panchang terms; the birth-chart
  endpoint does not report vara.

## Worked example

New Delhi (28.6139 N, 77.2090 E, `Asia/Kolkata`), 2026-09-17. Values produced by
the code and pinned in `backend/tests/test_docs_examples.py`:

| Quantity | Result |
| --- | --- |
| Sunrise | 06:06:47 |
| Sunset | 18:24:17 |
| Next sunrise | 06:07:16 (18 Sep) |
| Moonrise / moonset | 12:01:09 / 22:03:15 |
| Dinaman | 12.2916 h (12 h 17 m 30 s) |
| Ratriman | 11.7166 h |
| Madhyahna | 12:15:32 |
| Vara | Guruvara (Thursday, ISO 4) |

Tolerance: 1 second against this implementation. Against DrikPanchang the
sunrise / sunset agree to the displayed minute (see `tests/test_balam.py` and
`tests/test_panchang_detailed.py` for the Drik-pinned cases).

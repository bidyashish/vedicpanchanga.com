# Validation and test cases

How the calculations are checked, what each check proves, and what is still
unverified. Run everything with `make test` (or `cd backend && pytest tests/`).

## Three levels of evidence

| Level | Meaning | Where |
| --- | --- | --- |
| **External reference** | expected values were taken from DrikPanchang (drikpanchang.com) for a named place and date | `test_panchang_detailed.py` (Kelowna, BC, 2026-04-20), `test_balam.py` (New Delhi, 17-19 Sep 2026), `test_festivals.py` (New Delhi 2026 and 2027, fixture `fixtures/drikpanchang_festivals_delhi.json`), `test_dur_muhurtam.py` (Dur Muhurtam and Abhijit, New Delhi, Feb / Jun / Oct 2026, 2 minute tolerance), `test_muhurta_vetoes.py` (2026 blackout dates), `test_drik_delhi_2026.py` (lunar month, samvat years, Vedic ritu, vasas, moonrise / moonset, Sandhya, Godhuli, Ganda Mula, Ravi Yoga; New Delhi, 23 days of 2026, fixture `fixtures/drikpanchang_days_delhi_2026.json`, 1 to 2 minute tolerance), `test_varjyam.py` (Varjyam, Amrit Kalam, Sarvartha / Amrita Siddhi, New Delhi, 35 days of 2026, fixture `fixtures/drikpanchang_varjyam_delhi.json`, 2 minute tolerance) |
| **Source table** | a lookup table is compared cell by cell with its published source | `test_tyajyam.py::test_amritadi_table_matches_source` (table from issue #48), `test_tamil_calendar.py` (feature-spec example date) |
| **Self-consistency / regression** | the rule is applied to hand-picked inputs, or output of the current code is pinned so it cannot change unnoticed | `test_vargas.py`, `test_hora.py`, `test_gowri_panchang.py`, `test_dasha_extras.py`, `test_jaimini.py`, `test_relationships.py`, `test_kalsarpa.py`, `test_transits.py`, `test_docs_examples.py` |

Only the first level says the result agrees with an independent panchang. The
third level proves the code does what the documentation says, not that the
convention is the right one.

## Reference source

DrikPanchang is the oracle for panchang, balam and festival output: it uses
the same family of conventions (Swiss-Ephemeris-grade positions, Lahiri
ayanamsa, upper-limb sunrise with refraction, sunrise-to-sunrise day).
Agreement is expected to the displayed minute. A difference of up to a minute
can come from rounding and from the atmospheric model; a larger difference
indicates a different convention, not noise.

No printed regional almanac, and no second software package, has been used as
a reference. Birth-chart output (positions, vargas, dashas) has not been
pinned against an external program; it rests on Swiss Ephemeris for positions
and on self-consistency tests for the rules.

## Test suites by calculation

| Area | Suite (tests) | Level |
| --- | --- | --- |
| Ayanamsa selection and thread safety | `test_ayanamsa.py` (7) | self-consistency |
| Sunrise, five limbs, sequences, calendar fields | `test_panchang_detailed.py` (24) | external (Kelowna) + shape |
| Chandrabalam / Tarabalam | `test_balam.py` (17) | external |
| Dur Muhurtam, Abhijit, Vijaya | `test_dur_muhurtam.py` (6) | external |
| Varjyam, Amrit Kalam, Siddhi yogas | `test_varjyam.py` (8) | external |
| Ganda Mula, Ravi Yoga | `test_panchang_extras.py` (18), `test_drik_delhi_2026.py` | external |
| Lunar month, samvat years, Vedic ritu, Rahu / Chandra Vasa, moonrise / moonset, Sandhya, Godhuli | `test_drik_delhi_2026.py` (23 days) | external |
| Hora | `test_hora.py` (9) | self-consistency |
| Gowri Panchangam | `test_gowri_panchang.py` (9) | self-consistency |
| Tyajyam (ten types) | `test_tyajyam.py` (32) | source table + self-consistency |
| Tamil calendar | `test_tamil_calendar.py` (15) | spec example + self-consistency |
| Festivals | `test_festivals.py` (20) | external |
| Muhurta scoring and vetoes | `test_muhurta.py` (12), `test_muhurta_vetoes.py` (8), `test_muhurta_api.py` (6) | self-consistency; vetoes external |
| Birth chart API | `test_vedic_api.py` (23) | shape + self-consistency |
| Vargas | `test_vargas.py` (27) | self-consistency (rule by rule) |
| Dasha sub-periods | `test_dasha_extras.py` (8) | self-consistency |
| Jaimini | `test_jaimini.py` (6) | self-consistency |
| Friendship tables | `test_relationships.py` (7) | self-consistency |
| Kalsarpa | `test_kalsarpa.py` (6) | self-consistency |
| Transits | `test_transits.py` (15) | self-consistency (ingress dates as day ranges) |
| Worked examples in these docs | `test_docs_examples.py` (15) | regression |

## Worked examples

Two reference cases are used throughout the documentation and pinned in
`backend/tests/test_docs_examples.py`.

### Case A: panchang, New Delhi, 2026-09-17

Input: `compute_detailed_panchang("2026-09-17", 28.6139, 77.2090,
"Asia/Kolkata")`. Tolerance 1 second.

| Quantity | Intermediate values | Result |
| --- | --- | --- |
| Sunrise / sunset | `swe.rise_trans`, upper limb, refraction | 06:06:47 / 18:24:17 |
| Sun, Moon (sidereal, at sunrise) | JD 2461300.52554, ayanamsa 24.2302 | 149.92808 / 219.76229 |
| Tithi | elongation 69.83421 / 12 = 5.82 | Shukla Shashthi, ends 10:48:23 |
| Nakshatra | 219.76229 / 13.3333 = 16.48 | Anuradha, ends 19:53:54 |
| Yoga | sum 9.69037 / 13.3333 = 0.73 | Vishkumbha, ends 12:49:44 |
| Karana | 69.83421 / 6 = 11.64 | Taitila, ends 10:48:23 |
| Rahu Kalam | day 12 h 17 m 30 s / 8 = 1 h 32 m 11 s; Thursday = 6th part | 13:47:43 to 15:19:54 |
| Yamaganda | Thursday = 1st part | 06:06:47 to 07:38:58 |
| Gulika | Thursday = 3rd part | 09:11:09 to 10:43:21 |
| Abhijit | day / 15 = 49 m 10 s; 8th muhurta | 11:50:57 to 12:40:07 |
| First hora | day / 12 = 61 m 27.5 s; Thursday lord | Jupiter, 06:06:47 to 07:08:14 |

External cross-check: the Chandrabalam / Tarabalam lists for this day (and the
two following days) match DrikPanchang (`test_balam.py`), and the Abhijit /
Dur Muhurtam rules match DrikPanchang on other 2026 dates
(`test_dur_muhurtam.py`). Varjyam and Amrit Kalam for this day match
DrikPanchang (`test_varjyam.py`). The Rahu Kalam, Yamaganda and Gulika times
above have not been compared with an external source by a test.

### Case B: birth chart, New Delhi, 1990-01-01 12:00 IST

Input: `compute_chart(1990, 1, 1, 12, 0, 28.6139, 77.2090, "Asia/Kolkata")`,
Lahiri. Tolerance 1e-4 degree, 1 second for dasha dates.

| Quantity | Intermediate values | Result |
| --- | --- | --- |
| Julian Day (UT) | 06:30 UT | 2447892.7708333 |
| Ayanamsa | Lahiri | 23.717417 |
| Ascendant | `swe.houses_ex` | 343.92264, Pisces 13 deg 55' 22" |
| Sun | sidereal 256.859923 | Sagittarius, house 10, D9 Virgo, D30 Sagittarius |
| Moon | sidereal 306.465258 | Aquarius, Dhanishta pada 4 |
| Vimshottari balance | fraction of Dhanishta elapsed 0.98489 | Mars 0.106 y, ends 1990-02-08 21:24:46 UTC |
| Sarvashtakavarga | `BAV_RULES` | 29, 31, 30, 24, 27, 31, 30, 29, 32, 25, 19, 30 |
| Atmakaraka | highest degree in sign 21.9097 | Saturn |

The full planet table is in [planetary-calculations.md](planetary-calculations.md).

### Case C: externally verified

- Kelowna, BC (49.8871 N, 119.4960 W), 2026-04-20: sunrise, tithi, nakshatra,
  yoga, karana and timings versus DrikPanchang (`test_panchang_detailed.py`).
  These expected values must not be changed without re-checking the source.
- New Delhi festivals 2026-2027: every listed festival date versus
  DrikPanchang (`test_festivals.py`).

## Expected precision

| Quantity | Resolution in the output | Realistic accuracy |
| --- | --- | --- |
| Planet longitudes | 1e-6 degree | Swiss Ephemeris (sub-arcsecond) with the bundled `.se1` files; depends on the ayanamsa definition |
| Sunrise / sunset | 1 second | tens of seconds: real refraction and horizon vary; elevation is assumed 0 |
| Tithi / nakshatra / yoga / karana end times | 1 second | a few seconds (bisection to about 1e-8 day; the Moon moves 1 arcsecond in about 2 s) |
| Ascendant | 1e-6 degree | limited by the birth time (1 minute = about 0.25 degree) |
| Dasha dates | microseconds in the string | limited by the Moon longitude and the year-length convention; treat as day-level |

## What is not tested

See the open questions in
[`../calculation-reference.md`](../calculation-reference.md#unverified-or-ambiguous-rules).
In short: the Rahu Kalam / Yamaganda / Gulika weekday tables, the Sarvartha /
Amrita Siddhi cells that did not occur on the sampled days, the Hora / Gowri
tables, combustion orbs, high-latitude behaviour and ambiguous DST birth times have no
external reference test.

## Adding a reference case

1. Pick a place and date and record the source (site, page, date accessed) in
   the test docstring.
2. Assert to the precision the source displays (usually 1 minute), not to the
   second.
3. Mark the test as an external reference in its docstring and add it to the
   table above.

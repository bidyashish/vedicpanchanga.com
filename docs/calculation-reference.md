# Calculation reference

Technical documentation of every Panchanga and astrology calculation in
VedicPanchanga (#106). It is written for developers, astrologers and
researchers who want to audit a result or reproduce it by hand.

## How to read these pages

Every rule is tagged with what kind of thing it is:

- **Astronomical** - a quantity computed from the ephemeris (a longitude, a
  rise time, the instant an angle reaches a boundary). It can be checked
  against any astronomical source.
- **Convention** - a traditional choice among several (which ayanamsa, which
  limb of the Sun counts as sunrise, how a day is divided, which year length a
  dasha uses). Other panchangas can legitimately differ.
- **Lookup** - a fixed table (which eighth of the day is Rahu Kalam on a
  Tuesday, which nakshatras are Ganda Mula). The code constant holding the
  table is named; small tables are reproduced in the page.

Angles are degrees, sidereal Lahiri unless stated. Times are ISO 8601 in the
location's time zone. Sign, tithi and weekday numbers are 1-based in the API;
nakshatra is 1-based in the panchang response.

## Pages

| Page | Covers |
| --- | --- |
| [astronomical-foundations.md](calculations/astronomical-foundations.md) | Swiss Ephemeris configuration, geocentric vs topocentric, Julian Day, time zones and DST, ayanamsa options, longitude helpers, root finding |
| [sunrise-and-sunset.md](calculations/sunrise-and-sunset.md) | sunrise / sunset / moonrise definition, the panchang day, vara |
| [panchanga.md](calculations/panchanga.md) | tithi, paksha, nakshatra and pada, yoga, karana, end times, Chandrabalam / Tarabalam, Udaya Lagna, lunar month, samvat and calendar fields |
| [auspicious-and-inauspicious-periods.md](calculations/auspicious-and-inauspicious-periods.md) | Rahu Kalam, Yamaganda, Gulika, Abhijit and the other muhurtas, Dur Muhurtam, Varjyam, Amrit Kalam, Siddhi yogas, Bhadra, Ganda Mula, Ravi Yoga, Hora, Gowri, Nalla Neram, Tyajyam |
| [planetary-calculations.md](calculations/planetary-calculations.md) | positions, retrograde, combustion, dignities and special placements, drishti, friendships, Kalsarpa, Mangal Dosha, Sade Sati, transits |
| [charts-and-dashas.md](calculations/charts-and-dashas.md) | lagna, houses, the 17 divisional charts, Vimshottari Dasha (five levels), Ashtakavarga, Jaimini karakas |
| [muhurta-and-festivals.md](calculations/muhurta-and-festivals.md) | Muhurta finder scoring and vetoes, festival rule engine, Tamil calendar |
| [validation-and-test-cases.md](calculations/validation-and-test-cases.md) | worked examples, reference sources, test suites, expected precision |

## Module inventory

All paths are under `backend/`. "Tests" are files in `backend/tests/`.

| Calculation | Module and function | Kind | Endpoint / response key | Tests | Page |
| --- | --- | --- | --- | --- | --- |
| Ayanamsa selection, sidereal mode lock | `ayanamsa.sidereal_context`, `AYANAMSA_OPTIONS` | convention | `GET /api/ayanamsa-options` | `test_ayanamsa` | foundations |
| Julian Day, time zone resolution | `calculator.compute_chart`, `advanced_panchang._jd_to_local` | astronomical | all | `test_vedic_api` | foundations |
| Sunrise, sunset, moonrise, moonset | `advanced_panchang._rise_trans` | astronomical + convention | `sun_moon` | `test_panchang_detailed` | sunrise |
| Tithi, nakshatra, yoga, karana and sequences | `advanced_panchang._tithis_in_window`, `_nakshatras_in_window`, `_yogas_in_window`, `_karanas_in_window`, `_find_angle_time`, `constants.karana_name` | astronomical | `panchang` | `test_panchang_detailed`, `test_docs_examples` | panchanga |
| Moon sign, Sun sign, padas | `_moonsigns_in_window`, `_nakshatra_padas_in_window` | astronomical | `rashi_nakshatra` | `test_panchang_detailed` | panchanga |
| Chandrabalam, Tarabalam | `_chandrabalam`, `_tarabalam`, `chandra_house`, `tara_position` | lookup | `chandrabalam`, `tarabalam` | `test_balam` | panchanga |
| Udaya Lagna | `_udaya_lagna_in_window`, `_ascendant_at` | astronomical | `udaya_lagna` | `test_panchang_detailed` | panchanga |
| Lunar month, samvat, samvatsara | `_chandramasa`, `_shaka_samvatsara`, `_vikram_samvatsara`, `_national_civil_date`, `_nirayana_solar_date` | approximation | `lunar_month`, `calendars` | `test_panchang_detailed`, `test_docs_examples` | panchanga |
| Ritu, ayana | `_ritu_ayana` | astronomical + lookup | `ritu_ayana` | `test_panchang_detailed` | panchanga |
| Rahu Kalam, Yamaganda, Gulika | `_eight_segments`, `constants.RAHU_KAAL_SEGMENT` etc. | convention + lookup | `inauspicious_timings` | `test_docs_examples` | periods |
| Abhijit, Vijaya, Brahma, Nishita, Godhuli, Sandhya | `_muhurta_timings` | convention | `auspicious_timings` | `test_dur_muhurtam`, `test_docs_examples` | periods |
| Dur Muhurtam | `_dur_muhurtam` | lookup | `inauspicious_timings.dur_muhurtam` | `test_dur_muhurtam` | periods |
| Varjyam, Amrit Kalam | `_compute_varjyam_amrit` | lookup scaled by span | `varjyam`, `amrit_kalam` | `test_varjyam` (DrikPanchang), `test_docs_examples` | periods |
| Sarvartha / Amrita Siddhi Yoga | `_compute_siddhi_yogas` | lookup | `auspicious_timings` | `test_varjyam` (DrikPanchang, sampled days) | periods |
| Ganda Mula, Ravi Yoga | `panchang_extras.detect_ganda_mula`, `detect_ravi_yoga` | lookup | `yogas_extra` | `test_panchang_extras` | periods |
| Hora | `hora.compute_hora` | convention + lookup | `hora` | `test_hora` | periods |
| Gowri Panchangam | `gowri_panchang.compute_gowri_panchang` | convention + lookup | `gowri_panchang` | `test_gowri_panchang` | periods |
| Tyajyam (ten types) | `tyajyam.compute_tyajyam` and `compute_*_tyajyam` | lookup + astronomical | `tyajyam` | `test_tyajyam` | periods |
| Tamil calendar | `tamil_calendar.compute_tamil_calendar` | astronomical + lookup | `tamil_calendar` | `test_tamil_calendar` | muhurta-and-festivals |
| Planet positions, retrograde, combustion | `calculator.compute_chart` | astronomical | `POST /api/calculate` `planets_data` | `test_vedic_api`, `test_docs_examples` | planetary |
| Special placements | `placements.compute_special_placements` | lookup | planet flags | `test_vedic_api` | planetary |
| Drishti | `drishti.compute_aspects` | convention | `drishti` | `test_vedic_api` | planetary |
| Friendship tables | `relationships.compute_friendship_tables` | lookup + convention | `friendships` | `test_relationships` | planetary |
| Kalsarpa | `kalsarpa.analyse_kalsarpa` | convention | `kalsarpa` | `test_kalsarpa` | planetary |
| Mangal Dosha, Sade Sati | `mangal.analyse`, `sade_sati.compute_sade_sati` | convention | PDF report only | `test_pdf_render` (renders only) | planetary |
| Transits | `transits.compute_transits` | astronomical | `GET /api/transits` | `test_transits` | planetary |
| Lagna, whole-sign houses | `calculator.compute_chart` | astronomical + convention | `ascendant`, `d1_chart` | `test_vedic_api`, `test_docs_examples` | charts |
| Divisional charts D1-D60 | `vargas.varga_sign`, `varga_degree_in_sign` | convention | `vargas` | `test_vargas` | charts |
| Vimshottari Mahadasha | `calculator.compute_vimshottari_dasha` | convention | `dasha` | `test_vedic_api`, `test_docs_examples` | charts |
| Antardasha, Pratyantar, benefit houses | `dasha_extras.compute_antardashas`, `compute_pratyantars`, `compute_benefit_houses`; levels 3-5 in `frontend/src/lib/dasha.ts` | convention | `dasha_antar`, `dasha_benefit_houses` | `test_dasha_extras` | charts |
| Ashtakavarga | `calculator.compute_ashtakavarga` | lookup | `ashtakavarga` | `test_vedic_api`, `test_docs_examples` | charts |
| Jaimini karakas, Karakamsa, Swamsa | `jaimini.compute_chara_karakas`, `compute_karakamsa_swamsa` | convention | `karakas`, `karakamsa`, `swamsa` | `test_jaimini` | charts |
| Muhurta finder | `muhurta.find_muhurtas`, `score_day` | lookup + astronomical | `POST /api/find-muhurta` | `test_muhurta`, `test_muhurta_vetoes`, `test_muhurta_api` | muhurta-and-festivals |
| Festival calendar | `festivals.compute_festivals` | rule table + astronomical | `GET /api/festivals` | `test_festivals` | muhurta-and-festivals |

Constants and lookup tables live in `constants.py`, `panchang_constants.py`
and at the top of the module that uses them (`tyajyam.py`, `muhurta.py`,
`festivals.py`, `placements.py`, `vargas.py`, `tamil_calendar.py`).

## Global assumptions

| Topic | What the code does |
| --- | --- |
| Ephemeris | Swiss Ephemeris (`pyswisseph`) with the `.se1` files in `backend/ephe/` |
| Frame | geocentric apparent positions; **no topocentric correction** (the Moon can differ by up to about 1 degree of parallax from a topocentric panchang, which shifts tithi / nakshatra end times by up to about 2 hours relative to such software; mainstream panchangas are geocentric) |
| Zodiac | sidereal; Lahiri everywhere except the birth chart, which honours the `ayanamsa` request field |
| Nodes | mean node (Rahu); Ketu = Rahu + 180 |
| Sunrise | upper limb, standard refraction, elevation 0 |
| Day | sunrise to next sunrise; limbs "of the day" are those at sunrise |
| Houses | whole sign |
| Dasha year | 365.25 days |
| Time zone | IANA zone from the request, else looked up from the coordinates; historical offsets come from the tz database |

## Unverified or ambiguous rules

These are the places where the implementation is an approximation, differs
from a commonly cited rule, or has no external reference test. Each is
described in the linked page; they are listed so they can be confirmed or
corrected one by one.

Resolved (November 2026, #106):

- **Varjyam and Amrit Kalam.** Both now last 4 ghatikas of the nakshatra span
  (was 1.6), Mula has its second Varjyam, and Amrit Kalam uses its own start
  table (was "Varjyam + 26.67"). All 27 nakshatras match DrikPanchang to the
  minute.
- **Sarvartha Siddhi, Monday set** is Rohini, Mrigashira, Pushya, Anuradha,
  Shravana (held Jyeshtha, lacked Shravana); confirmed on DrikPanchang.
- **Nakshatra start bound.** The start of a nakshatra running at sunrise was
  wrong across 360 -> 0 (Ashwini, sometimes Bharani), which moved that day's
  Varjyam, Amrit Kalam, Nakshatra Tyajyam and Siddhi-yoga start by hours.
- **Temporal friendship, same sign** is now temporary enemy.
- **Ephemeris path** is pinned in `ayanamsa.py`, so no import order falls back
  to Moshier.

Differences from DrikPanchang found while fixing the above (not changed):

1. **Varjyam / Amrit Kalam lists are not limited to the panchang day.** A
   window of a nakshatra that touches the day is listed even when it falls
   before sunrise or after the next sunrise; DrikPanchang lists only windows
   starting inside the day.
   [periods](calculations/auspicious-and-inauspicious-periods.md#varjyam-and-amrit-kalam)
2. **Sarvartha / Amrita Siddhi windows are whole nakshatra spans**, not
   clipped to the weekday (sunrise to next sunrise) as on DrikPanchang.
   [periods](calculations/auspicious-and-inauspicious-periods.md#sarvartha-siddhi-and-amrita-siddhi-yoga)
3. **Nakshatra Tyajyam** keeps a fixed 96 minutes where Varjyam (the same
   window) is 4 ghatikas of the actual span.

Approximations:

4. **Exaltation / debilitation** are by sign only; **drishti strength** is a
   display heuristic; **Neecha Bhanga** checks two of the classical conditions.
5. **Lunar month in the daily panchang** is inferred from the Sun's sign, with
   no Adhika detection; `festivals.py` has an exact scan that the daily
   panchang does not use. Vikram, Gujarati and Kali years switch on civil
   dates rather than on the traditional new year.
   [panchanga](calculations/panchanga.md#lunar-month-samvat-and-other-calendar-fields)
6. **Ganda Mula and Ravi Yoga** are evaluated for the sunrise nakshatra only.
7. **Eclipses** in the festival list and Dosha Tyajyam are global, not
   filtered for local visibility.
8. **Tamil month start** uses "ingress before local midnight"; the Tamil Nadu
   rule is "before sunset".
   [muhurta-and-festivals](calculations/muhurta-and-festivals.md#tamil-calendar)

Inconsistent conventions inside the code base:

9. **Combustion** has three definitions: flat 5 degrees in the birth chart
    (#80), 11 / 10 / 8 degrees in Dosha Tyajyam, 11 / 6 / 8 degrees in the
    Muhurta veto.
10. **Ayanamsa selector** applies to the birth chart and PDF only; panchang,
    muhurta, transits and festivals are always Lahiri.

Optional traditions where the code picks one:

11. Rahu / Ketu aspects (5th and 9th) and dignities (Taurus / Scorpio); the
    Rahu / Ketu rows of the natural friendship table.
12. Seven Chara Karakas (no eight-karaka option); the Karakamsa / Swamsa
    construction.
13. D2, D3, D11, D24 and D60 variants (Parashari forms only).
14. Mangal Dosha counts houses 1, 2, 4, 7, 8, 12 from Lagna and Moon, not
    Venus.

No external reference:

15. Rahu Kalam / Yamaganda / Gulika weekday tables, Hora and Gowri tables,
    Nalla Neram, nine of the ten Tyajyam types (Amritadi is pinned to its
    source table).
16. Birth-chart output (positions, vargas, dashas, ashtakavarga) has not been
    compared with another program.
17. Latitudes above about 60 degrees (no polar fallback; Udaya Lagna bracket
    assumes mid-latitudes) and ambiguous or non-existent local times at DST
    transitions (resolved silently to standard time).
18. Kshaya (lost) lunar months in the festival engine.

## Keeping this in sync

- A change to a formula, constant or convention should update the matching
  page in the same commit.
- The worked examples are pinned by `backend/tests/test_docs_examples.py`; if
  that test fails, either the change was unintended or the page needs the new
  numbers.
- Expected values taken from DrikPanchang must not be edited without
  re-checking the source.

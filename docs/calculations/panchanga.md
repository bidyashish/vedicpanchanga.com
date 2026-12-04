# Panchanga: the five limbs and the calendar fields

Source: `advanced_panchang.py`, entry point
`compute_detailed_panchang(target_date, latitude, longitude, timezone_name=None)`,
served by `GET /api/get-panchang?date=YYYY-MM-DD&lat=..&lon=..&tz=..`.

Inputs: civil date (`YYYY-MM-DD`), latitude / longitude in decimal degrees,
optional IANA time zone. Ayanamsa is always Lahiri. All angles below are
**sidereal geocentric apparent** longitudes of the Sun (`S`) and Moon (`M`) in
degrees, evaluated at local sunrise for the "of the day" value. See
[astronomical-foundations.md](astronomical-foundations.md) and
[sunrise-and-sunset.md](sunrise-and-sunset.md).

Name tables live in `constants.py` (`TITHI_BASE`, `NAKSHATRAS`, `YOGAS`,
`MOVABLE_KARANAS`, `VARA_NAMES`) and `panchang_constants.py`.

## Formulas

| Limb | Formula | Range | Kind |
| --- | --- | --- | --- |
| Tithi | `floor(((M - S) mod 360) / 12) + 1` | 1-30 (1-15 Shukla, 15 Purnima, 16-30 Krishna, 30 Amavasya) | astronomical |
| Paksha | Shukla when tithi <= 15, else Krishna | | convention |
| Nakshatra | `floor(M / (360/27))` | 0-26 internally, 1-27 in the API (`index`) | astronomical |
| Nakshatra pada | `floor((M mod 13.3333) / 3.3333) + 1` | 1-4 | astronomical |
| Yoga | `floor(((S + M) mod 360) / (360/27))` | 1-27 in the API (1 = Vishkumbha) | astronomical |
| Karana | half index `k = floor(((M - S) mod 360) / 6)` | 0-59 | astronomical + lookup |
| Vara | ISO weekday of the local sunrise date | 1 = Mon ... 7 = Sun | convention |
| Moon sign | `floor(M / 30) + 1` | 1-12 | astronomical |
| Sun sign | `floor(S / 30) + 1` | 1-12 | astronomical |

Karana name from the half index `k` (`karana_name`):

- `k = 0` Kimstughna (first half of Shukla Pratipada)
- `k = 1..56` the seven movable karanas in order - Bava, Balava, Kaulava,
  Taitila, Gara, Vanija, Vishti - `MOVABLE_KARANAS[(k - 1) mod 7]`
- `k = 57` Shakuni, `k = 58` Chatushpada, `k = 59` Naga

`is_bhadra` is true for Vishti.

Note that the tithi and karana depend only on the Moon-Sun elongation, so they
are the same in the sidereal and tropical zodiacs; nakshatra, yoga and the
signs depend on the ayanamsa.

## End times and sequences

**Kind:** astronomical.

For each limb the next boundary is the instant where its angle function reaches
the next multiple of the step (12 degrees for tithi, 6 for karana, 13 degrees
20 minutes for nakshatra and yoga, 3 degrees 20 minutes for pada, 30 for signs).

1. Evaluate the angle at the reference instant, take the next boundary value.
2. `_find_angle_time` brackets the crossing and bisects (40 iterations, stops
   when the bracket is under 1e-8 day).
3. `_segment_start` does the same backwards for the start of the running
   element.
4. `_tithis_in_window`, `_nakshatras_in_window`, `_yogas_in_window`,
   `_karanas_in_window`, `_moonsigns_in_window` repeat this from sunrise until
   the next sunrise, producing `tithi_sequence`, `nakshatra_sequence`,
   `yoga_sequence`, `karana_sequence`, `moonsign_sequence`.

Output per element: `index`, `name`, `starts_at`, `ends_at` (ISO local time,
1 second resolution), plus `paksha` (tithi) or `is_bhadra` (karana).

Edge cases:

- **Kshaya tithi** (a tithi that starts after one sunrise and ends before the
  next) appears as a middle entry of `tithi_sequence` and is never the tithi of
  any day. **Vriddhi** (a tithi present at two sunrises) is the day's tithi on
  both days. No flag marks either case; they are implied by the sequences.
- A boundary that coincides with sunrise to the second belongs to the element
  that starts there (the comparison is on raw Julian Day before rounding).
- `moon_nakshatra_padas` lists each pada change within the day;
  `surya_nakshatra` gives the Sun's nakshatra, pada and the end of that pada.

## Chandrabalam and Tarabalam

**Kind:** lookup on astronomical inputs. Functions `chandra_house`,
`tara_position`, `_chandrabalam`, `_tarabalam`.

- Tara = `((current_nakshatra - birth_nakshatra) mod 9) + 1`. Names (1-9):
  Janma, Sampat, Vipat, Kshema, Pratyari, Sadhaka, Vadha, Mitra, Ati Mitra.
  Good: `GOOD_TARA_POSITIONS = {2, 4, 6, 8, 9}`. Janma is not good.
- Chandra house = `((current_moon_sign - birth_sign) mod 12) + 1`.
  Good: `GOOD_CHANDRA_HOUSES = {1, 3, 6, 7, 10, 11}`.
- The panchang lists, for every nakshatra span (Tarabalam) and Moon-sign span
  (Chandrabalam) of the day, which birth nakshatras / rashis are favoured, with
  `ends_at`. The top-level `good_*` fields mirror the first segment.
- Reference: DrikPanchang New Delhi 17-19 Sep 2026, pinned in
  `tests/test_balam.py`.

## Udaya Lagna (rising sign through the day)

**Kind:** astronomical. Function `_udaya_lagna_in_window`.

The sidereal ascendant is `swe.houses_ex(jd, lat, lon, b"P", FLG_SIDEREAL)`
`ascmc[0]`. Starting at sunrise, the instant the ascendant reaches the next
30-degree boundary is bisected (35 iterations, bracket of at most 4 hours,
1e-6 day) and the process repeats until the next sunrise (at most 14 signs).
The next sign starts 1e-5 day (about 0.9 s) after the previous end, which is
why consecutive entries differ by one second in the output.

Edge case: at high latitudes some signs rise in a few minutes or not at all;
the 4-hour bracket assumes mid-latitude behaviour and is not validated above
about 60 degrees.

## Lunar month, samvat and other calendar fields

These are the least rigorous part of the panchang response. Each row states
how the value is derived.

| Field | Rule | Kind | Status |
| --- | --- | --- | --- |
| `chandramasa_amanta` | the lunar month from the new moon before sunrise to the next new moon (`_amanta_month`), named after the Sun's sidereal sign at the closing new moon (Sun in Aries -> Vaishakha ... Pisces -> Chaitra). If the Sun stays in one sign for the whole month it is the Adhika of the following month and `chandramasa_adhika` is `true` | astronomical + convention | matches DrikPanchang (`test_drik_delhi_2026.py`); same rule as `festivals._build_months` |
| `chandramasa_purnimanta` | same as amanta in Shukla paksha and throughout an Adhika month, next month in Krishna paksha | convention | matches DrikPanchang |
| `shaka_samvat` | Vikram - 135, so it turns over at Chaitra Shukla Pratipada | convention | matches DrikPanchang. The civil Saka year (22 March start) is reported separately in `national_civil_date` |
| `vikram_samvat` | Gregorian year + 57 once the amanta month Chaitra has begun, else + 56 (decided by the lunar month in March / April, by the calendar month otherwise) | convention | matches DrikPanchang |
| `gujarati_samvat` | Vikram for amanta Kartika .. Phalguna, Vikram - 1 for Chaitra .. Ashwin (the year changes at Kartika Shukla Pratipada, after Diwali) | convention | matches DrikPanchang |
| `samvatsara_shaka` / `samvatsara_vikram` | `SAMVATSARAS[(shaka + 11) mod 60]` / `SAMVATSARAS[(vikram + 9) mod 60]` | lookup | |
| `nirayana_solar_month`, `pravishte_day` | sidereal Sun sign at the end of the civil day -> `NIRAYANA_MONTHS`; the civil day on which the Sun enters the sign is day 1, whatever the hour (`_nirayana_solar_date`). Makara only: a sankranti after sunset starts the month the next day | astronomical + convention | matches DrikPanchang (`test_calendar_fields_drik.py`). On the evening-sankranti day of Makara DrikPanchang prints 0 where we print day 30 of the old month |
| `national_civil_date` | Indian national (Saka) calendar date | convention (civil) | exact |
| `national_nirayana_date` | fixed civil calendar starting 14 April (Vaishakha 1): five 31-day months, then 30-day months, the leap day in Phalguna; Shaka year = Gregorian year - 78 from 14 April (`_national_nirayana_date`) | convention (civil) | matches DrikPanchang (`test_calendar_fields_drik.py`) |
| `drik_ritu` / `drik_ayana` | from the Sun's **tropical** sign; Uttarayana when tropical longitude is in [270, 360) or [0, 90) | astronomical + lookup | |
| `vedic_ritu` | from the **amanta lunar month**, two months per season: Chaitra + Vaishakha = Vasant, then Grishma, Varsha, Sharad, Hemant, Shishir | convention | matches DrikPanchang |
| `vedic_ayana` | from the Sun's **sidereal** sign; Uttarayana for Makara..Mithuna | astronomical + lookup | |
| `kali_ahargana_days` | `round(JD_local_noon - 588465.5)` | astronomical constant | epoch 18 Feb 3102 BCE (proleptic Julian) midnight |
| `kali_year` | `shaka_samvat` + 3179 (elapsed Kali years; turns over at Chaitra Shukla Pratipada) | convention | matches DrikPanchang (`test_calendar_fields_drik.py`) |
| `julian_day`, `modified_julian_day`, `rata_die` | day counts taken from the Julian Day of local noon (`rata_die` epoch JD 1721424.5) | astronomical | |
| `ayanamsha_lahiri` | `swe.get_ayanamsa_ut` at local noon | astronomical | |

The new moons are found from the true Moon - Sun elongation (`_new_moon`); no
mean lunation length is used. `festivals.py` applies the same month rule over
a whole year.

## Disha Shool, Rahu Vasa, Chandra Vasa

**Kind:** lookup (`panchang_constants.py`).

| ISO weekday | Disha Shool | Rahu Vasa |
| --- | --- | --- |
| 1 Mon | East | North-West |
| 2 Tue | North | West |
| 3 Wed | North | South-West |
| 4 Thu | South | South |
| 5 Fri | West | South-East |
| 6 Sat | East | East |
| 7 Sun | West | North |

Chandra Vasa by Moon sign (at sunrise): East for the fire signs (Aries, Leo,
Sagittarius), South for earth (Taurus, Virgo, Capricorn), West for air
(Gemini, Libra, Aquarius), North for water (Cancer, Scorpio, Pisces). Both
tables match DrikPanchang (`test_drik_delhi_2026.py`).

## Worked example

New Delhi (28.6139 N, 77.2090 E), 2026-09-17, sunrise 06:06:47 IST =
JD 2461300.52554.

| Step | Value |
| --- | --- |
| Sidereal Sun `S` | 149.92808 (Leo 29 deg 55 min) |
| Sidereal Moon `M` | 219.76229 (Scorpio 9 deg 45 min) |
| `(M - S) mod 360` | 69.83421 |
| Tithi | floor(69.83421 / 12) + 1 = 6 -> Shukla Shashthi, ends 10:48:23 |
| Karana | floor(69.83421 / 6) = 11 -> `MOVABLE_KARANAS[(11 - 1) mod 7]` = Taitila, ends 10:48:23 |
| Nakshatra | 219.76229 / 13.33333 = 16.482 -> index 16 (API 17) Anuradha, ends 19:53:54 |
| Pada | fraction 0.482 of the nakshatra -> pada 2, ends 06:35:09 |
| Yoga | (149.92808 + 219.76229) mod 360 = 9.69037; / 13.33333 = 0.727 -> Vishkumbha (1), ends 12:49:44 |
| Vara | Thursday (Guruvara) |
| Moon sign / Sun sign | Vrishchika (8) / Simha (5) |
| Tara for a Rohini native | ((16 - 3) mod 9) + 1 = 5 Pratyari -> not good |

These values are pinned in `backend/tests/test_docs_examples.py` (longitudes to
1e-4 degree, times to 1 second). The same day is checked against DrikPanchang
for Chandrabalam / Tarabalam in `tests/test_balam.py`.

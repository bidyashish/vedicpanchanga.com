# Auspicious and inauspicious periods

All windows on this page are part of the `GET /api/get-panchang` response and
are computed for the panchang day of the requested date and place. Inputs are
the sunrise, sunset and next-sunrise instants
([sunrise-and-sunset.md](sunrise-and-sunset.md)), the ISO weekday of the
sunrise date (1 = Monday ... 7 = Sunday) and the day's tithi / nakshatra /
karana spans ([panchanga.md](panchanga.md)).

Common rules:

- "Day" = sunrise to sunset; "night" = sunset to next sunrise. Lengths vary
  with season and latitude; nothing here uses fixed clock hours unless stated.
- Start / end are ISO local times. Values that come through `_iso` are rounded
  to the second; Hora and Gowri segments are cut with `datetime` arithmetic and
  can carry fractional seconds.
- A segment's end equals the next segment's start (half-open intervals).
- If the Sun does not rise or set that day, the day-division windows are
  omitted.

## Rahu Kalam, Yamaganda, Gulika Kalam

**Kind:** convention (division of the day) + lookup (which eighth).
Source: `advanced_panchang._eight_segments`, tables in `constants.py`.

Formula: `segment = (sunset - sunrise) / 8`; window number `n` (1-8) runs from
`sunrise + (n - 1) * segment` to `sunrise + n * segment`.

| ISO weekday | Rahu Kalam (`RAHU_KAAL_SEGMENT`) | Yamaganda (`YAMAGANDA_SEGMENT`) | Gulika (`GULIKA_SEGMENT`) |
| --- | --- | --- | --- |
| 1 Mon | 2 | 4 | 6 |
| 2 Tue | 7 | 3 | 5 |
| 3 Wed | 5 | 2 | 4 |
| 4 Thu | 6 | 1 | 3 |
| 5 Fri | 4 | 7 | 2 |
| 6 Sat | 3 | 6 | 1 |
| 7 Sun | 8 | 5 | 7 |

Only the daytime windows are computed (no night Rahu Kalam / Gulika).

These three tables are traditional lookups. They are exercised by the API
shape tests but are not pinned value-by-value against an external almanac.

## Muhurta-based windows

**Kind:** convention. Source: `advanced_panchang._muhurta_timings`.

`day_muhurta = (sunset - sunrise) / 15`, `night_muhurta = (next_sunrise - sunset) / 15`.

| Window | Rule |
| --- | --- |
| Brahma Muhurta | `sunrise - 2 * night_muhurta` to `sunrise - 1 * night_muhurta` (14th night muhurta; uses the coming night's length) |
| Pratah Sandhya | 3 night ghatis (`ratriman / 10`) ending at sunrise |
| Abhijit | one day muhurta centred on madhyahna (the 8th of 15). **Returned as `null` on Wednesday**, where the 8th muhurta is Dur Muhurtam |
| Vijay Muhurta | 11th day muhurta: `sunrise + 10 * day_muhurta` to `+ 11 *` |
| Godhuli Muhurta | 1 night ghati (`ratriman / 30`) from the seasonal start below |
| Sayahna Sandhya | 3 night ghatis (`ratriman / 10`) starting at sunset |
| Nishita Muhurta | 8th night muhurta: `sunset + 7 * night_muhurta` to `+ 8 *` |

`ratriman` is the coming night (sunset to next sunrise) for all three.

Godhuli starts at a different phase of sunset depending on the season, taken
from the Sun's **tropical** sign (`_godhuli_start`):

| Sun's tropical sign | Godhuli starts |
| --- | --- |
| Sagittarius .. Pisces | when the Sun's lower limb touches the horizon (`BIT_DISC_BOTTOM`) |
| Aries .. Cancer | when the Sun is half set (`BIT_DISC_CENTER`) |
| Leo .. Scorpio | at sunset (upper limb) |

The Sandhya lengths, the Godhuli length and this three-way split are fitted to
DrikPanchang (New Delhi, 23 days across every month of 2026,
`test_drik_delhi_2026.py`), within one minute.

### Dur Muhurtam

**Kind:** lookup. Source: `_dur_muhurtam`, `panchang_constants.DUR_MUHURTA`.

Muhurta number `n` of the day runs from `sunrise + (n - 1) * day_muhurta`.

| ISO weekday | Day muhurtas | Night muhurtas (`DUR_MUHURTA_NIGHT`) |
| --- | --- | --- |
| 1 Mon | 9, 12 | |
| 2 Tue | 4 | 7 |
| 3 Wed | 8 | |
| 4 Thu | 6, 12 | |
| 5 Fri | 4, 9 | |
| 6 Sat | 1, 2 | |
| 7 Sun | 14 | |

Reference: DrikPanchang New Delhi, Feb / Jun / Oct 2026
(`tests/test_dur_muhurtam.py`).

## Varjyam and Amrit Kalam

**Kind:** lookup scaled by an astronomical span.
Source: `advanced_panchang._compute_varjyam_amrit`, tables `VARJYAM_GHATIKAS`
and `AMRIT_KALAM_GHATIKAS`.

For every nakshatra that touches the day, with true span `T = end - start`:

- `ghatika = T / 60`
- Varjyam starts at `start + VARJYAM_GHATIKAS[nakshatra] * ghatika`
- Amrit Kalam starts at `start + AMRIT_KALAM_GHATIKAS[nakshatra] * ghatika`
- both last `4 * ghatika` (96 minutes for a 24-hour nakshatra; 90 to 108
  minutes in practice because the span varies from about 22.4 to 27 hours)

Start ghatikas, Ashwini..Revati:

| | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Varjyam, Ashwini..Ashlesha | 50 | 24 | 30 | 40 | 14 | 21 | 30 | 20 | 32 |
| Varjyam, Magha..Jyeshtha | 30 | 20 | 18 | 21 | 20 | 14 | 14 | 10 | 14 |
| Varjyam, Mula..Revati | 20 and 56 | 24 | 20 | 10 | 10 | 18 | 16 | 24 | 30 |
| Amrit Kalam, Ashwini..Ashlesha | 42 | 48 | 54 | 52 | 38 | 35 | 54 | 44 | 56 |
| Amrit Kalam, Magha..Jyeshtha | 54 | 44 | 42 | 45 | 44 | 38 | 38 | 34 | 38 |
| Amrit Kalam, Mula..Revati | 44 | 48 | 44 | 34 | 34 | 42 | 40 | 48 | 54 |

Mula is the only nakshatra with two Varjyams; the second one ends exactly at
the end of the nakshatra.

Verified: every row of both tables, and the 4-ghatika length, against
DrikPanchang for New Delhi, 17 Sep to 15 Oct 2026 (one full lunar month), to
the displayed minute (`tests/test_varjyam.py`). Until November 2026 the code
used 1.6 ghatikas (about 42 minutes, a unit mix-up with 1.6 hours), had only
the second Mula entry, and derived Amrit Kalam as "Varjyam + 26.67 ghatikas".

Only windows that start inside the panchang day (sunrise to next sunrise) are
listed, as on DrikPanchang. A nakshatra that touches the day can therefore
contribute no window (its Varjyam fell before sunrise), and some days have no
Varjyam at all (New Delhi, 18 Sep 2026).

`tyajyam.compute_nakshatra_tyajyam` (the Nakshatra Tyajyam row of the Tyajyam
section) is the same window: same start ghatikas, written as ratios of the
span, and the same 4-ghatika length. It lists the window of every nakshatra
touching the day, without the sunrise filter.
`test_nakshatra_tyajyam_equals_varjyam` keeps the two tables in step.

## Sarvartha Siddhi and Amrita Siddhi Yoga

**Kind:** lookup. Source: `_compute_siddhi_yogas`, tables `SARVARTHA_SIDDHI`
and `AMRITA_SIDDHI` in `advanced_panchang.py`.

A window is reported for each nakshatra span of the day whose nakshatra is in
the weekday's set, clipped to the weekday (sunrise to next sunrise), because
the yoga needs both the weekday and the nakshatra. Two qualifying nakshatras
in a row give two adjacent windows (DrikPanchang prints them merged).

Sarvartha Siddhi sets:

| Weekday | Nakshatras |
| --- | --- |
| Monday | Rohini, Mrigashira, Pushya, Anuradha, Shravana |
| Tuesday | Ashwini, Krittika, Ashlesha, Uttara Bhadrapada |
| Wednesday | Ashwini, Krittika, Rohini, Mrigashira, Hasta, Anuradha |
| Thursday | Ashwini, Punarvasu, Pushya, Anuradha, Revati |
| Friday | Ashwini, Punarvasu, Anuradha, Shravana, Revati |
| Saturday | Rohini, Swati, Shravana |
| Sunday | Ashwini, Pushya, Purva Phalguni, Uttara Phalguni, Hasta, Mula, Uttara Ashadha, Uttara Bhadrapada |

Verified against DrikPanchang (New Delhi) in `tests/test_varjyam.py`: on 35
days the yoga is present on exactly the days DrikPanchang shows it, with the
same start and end. The Monday
set was confirmed on seven Mondays of 2026 (19 Jan Shravana, 23 Mar Rohini,
6 Apr and 4 May Anuradha ending when Jyeshtha begins, 20 Apr and 18 May Rohini
/ Mrigashira, 5 Oct Pushya); until November 2026 it wrongly held Jyeshtha
instead of Anuradha and lacked Shravana. Not every weekday / nakshatra cell has
been observed; cells outside the sampled days still rest on the classical
list.

## Kharmas (Malmas)

**Kind:** astronomical + convention. While the sidereal Sun is in Dhanu or
Meena the response carries `kharmas = {sun_sign, sun_sign_index, start, end,
partial}`, where `start` / `end` are the two sankrantis bounding the month and
`partial` is true on a day the Sun enters or leaves the sign between sunrise
and the next sunrise. Otherwise `kharmas` is null. Example (New Delhi): on
2026-12-16 the Sun enters Dhanu at 10:25:03, so `partial` is true; the month
ends at 21:10:26 on 2027-01-14.

## Bhadra (Vishti)

**Kind:** astronomical span of a lookup-named karana. Every Vishti karana in
`karana_sequence` is listed under `inauspicious_timings.bhadra`, clipped at the
next sunrise as on DrikPanchang (the remainder appears on the next day;
`karana_sequence` keeps the true end). Bhadra's mukha / puccha subdivision and its loka (heaven / earth
/ underworld by Moon sign) are not computed in the daily panchang
(`festivals.py` uses a proportional puccha split for Holika Dahan only).

## Ganda Mula and Ravi Yoga

**Kind:** lookup. Source: `panchang_extras.py`.

- Ganda Mula: the Moon is in Ashwini, Ashlesha, Magha, Jyeshtha, Mula or
  Revati.
- Ravi Yoga: `offset = ((moon_nakshatra - sun_nakshatra) mod 27) + 1` is in
  `{4, 6, 9, 10, 13, 20}` (Sun's nakshatra taken at sunrise).

Each is a window inside the panchang day (sunrise to next sunrise): it starts
when a qualifying nakshatra begins, which may be mid-day, or at sunrise if one
is already running, and ends when the nakshatra ends or at the next sunrise.
Consecutive qualifying nakshatras (Ashlesha then Magha) form one window. Only
the first window of the day is returned. Pinned to DrikPanchang in
`test_drik_delhi_2026.py`.

## Hora

**Kind:** convention + lookup. Source: `hora.py` (`compute_hora`).

- 12 equal day horas (sunrise to sunset) and 12 equal night horas (sunset to
  next sunrise).
- Lords follow `HORA_CYCLE` = Sun, Venus, Mercury, Moon, Saturn, Jupiter, Mars.
- The first day hora belongs to the weekday lord (`HORA_DAY_START`); the night
  continues the same cycle (the first night hora is 12 mod 7 = 5 places on).
- `auspicious` is true for Jupiter, Venus, Mercury, Moon.

## Gowri Panchangam

**Kind:** convention + lookup. Source: `gowri_panchang.py`.

- 8 equal day segments and 8 equal night segments.
- Names cycle through Soram, Uthi, Visham, Amridha, Rogam, Labam, Dhanam,
  Sugam. First day segment by weekday (`GOWRI_DAY_START`): Mon Amridha,
  Tue Rogam, Wed Labam, Thu Sugam, Fri Visham, Sat Soram, Sun Uthi.
- The night starts 5 names after the day's first (`GOWRI_NIGHT_START`).
- Auspicious: Amridha, Sugam, Labam, Dhanam, Uthi.

Regional almanacs disagree on the night rotation; change the two tables if
your source differs.

## Nalla Neram

**Kind:** derived. Source: `nalla_neram.compute_nalla_neram`.

Take the auspicious day horas (Jupiter, Venus, Mercury, Moon), subtract Rahu
Kalam, Yamaganda and Gulika Kalam, and drop any remainder shorter than 5
minutes. This is this project's definition; printed Tamil almanacs publish
fixed Nalla Neram tables per weekday that will not match minute for minute.

## Tyajyam

Source: `tyajyam.py` (`compute_tyajyam` assembles all ten into
`panchang["tyajyam"]`).

| Type | Rule | Kind |
| --- | --- | --- |
| Nakshatra Tyajyam | start = nakshatra start + span * num / den from `NAKSHATRA_TYAJYAM_RATIO` (27 rows, plus a second window for Mula); lasts span / 15 (4 ghatikas). Same window as Varjyam | lookup scaled by span |
| Tithi Tyajyam | start = tithi start + span * num / den from `_TITHI_TYAJYAM_BASE` (same table for both pakshas; Purnima 29/60, Amavasya 1/10); fixed 96 minutes. The span is the **true** tithi span, not clipped to the next sunrise | lookup scaled by span |
| Vara Tyajyam | start = sunrise + N nazhigai (1 nazhigai = 24 minutes), N = Mon 42, Tue 31, Wed 42, Thu 31, Fri 21, Sat 14, Sun 32; fixed 90 minutes | lookup |
| Amritadi Yogam | weekday x nakshatra table `_AMRITADI_TABLE` (27 x 7) -> Amrita / Siddha / Marana / Prabalarishta | lookup |
| Lagna Tyajyam | the defective tenth of each rising sign: at the beginning for Aries, Taurus, Virgo, Sagittarius; middle for Gemini, Leo, Libra, Aquarius; end for Cancer, Scorpio, Capricorn, Pisces | convention on Udaya Lagna spans |
| Karana Tyajyam | the spans of Vishti, Chatushpada and Naga karanas | lookup |
| Gowri Tyajyam | the inauspicious Gowri segments (Soram, Visham, Rogam) | lookup |
| Dosha Tyajyam | solar / lunar eclipses intersecting the local day (`swe.sol_eclipse_when_glob`, `swe.lun_eclipse_when`, global circumstances, not filtered for local visibility) and Guru / Sukra Asthamanam: tropical elongation from the Sun at mid-day within 11 degrees (Jupiter), 10 degrees (Venus direct) or 8 degrees (Venus retrograde) | astronomical + convention |
| Tamil Month Avoidables | per Tamil solar month lists of tithis, nakshatras and lagnas to avoid (`TAMIL_MONTH_AVOIDABLES`), intersected with the day's spans | lookup |
| Tithi-Lagna Tyajyam | for each tithi of the day, the spans where a lagna from `TITHI_AVOIDABLE_LAGNAS` is rising | lookup |

The Amritadi table is pinned cell by cell in
`tests/test_tyajyam.py::test_amritadi_table_matches_source`. Sources for the
ratio tables are Tamil panchangam conventions transcribed into the module;
they are not cross-checked against a second almanac.

## Worked example

New Delhi, Thursday 2026-09-17: sunrise 06:06:47, sunset 18:24:17, next sunrise
06:07:16. Day length 12 h 17 m 30 s = 737.5 minutes.

| Window | Working | Result |
| --- | --- | --- |
| Rahu Kalam | 737.5 / 8 = 92.1875 min; Thursday = 6th eighth; 06:06:47 + 5 x 92.1875 min | 13:47:43 - 15:19:54 |
| Yamaganda | Thursday = 1st eighth | 06:06:47 - 07:38:58 |
| Gulika Kalam | Thursday = 3rd eighth | 09:11:09 - 10:43:21 |
| Abhijit | day muhurta 737.5 / 15 = 49.1667 min; madhyahna 12:15:32 +/- 24 m 35 s | 11:50:57 - 12:40:07 |
| Vijay Muhurta | 06:06:47 + 10 x 49.1667 min | 14:18:27 - 15:07:37 |
| Dur Muhurtam | Thursday = day muhurtas 6 and 12 | 10:12:37 - 11:01:47, 15:07:37 - 15:56:47 |
| Brahma Muhurta | night muhurta 702.98 / 15 = 46.87 min; sunrise - 2 x to - 1 x | 04:33:03 - 05:19:55 |
| Nishita Muhurta | sunset + 7 x 46.87 min | 23:52:21 - 00:39:12 |
| First day hora | Thursday -> Jupiter; 737.5 / 12 = 61.458 min | 06:06:47 - 07:08:14.5 |
| First Gowri | Thursday -> Sugam | 06:06:47 - 07:38:58.25 |
| Varjyam (Jyeshtha) | span 17 Sep 19:53:54 to 18 Sep 22:44:56 = 1611.03 min; ghatika 26.85 min; start + 14 ghatika; length 4 ghatika = 107.40 min (DrikPanchang: 02:09 - 03:57). Anuradha's Varjyam fell on 16 Sep, before sunrise, so it is not listed | 18 Sep 02:09:49 - 03:57:13 |
| Amrit Kalam (Anuradha) | same span; start + 34 ghatika; length 4 ghatika (DrikPanchang: 08:24 - 10:10) | 17 Sep 08:24:25 - 10:10:29 |
| Nakshatra Tyajyam (Anuradha) | span 16 Sep 17:22:46 to 17 Sep 19:53:54 = 1591.13 min; start + 1/6 of the span; length span / 15 = 106.08 min | 16 Sep 21:47:57 - 23:34:02 |
| Sarvartha Siddhi (Thursday + Anuradha) | nakshatra span clipped to sunrise (DrikPanchang: 06:07 - 19:53) | 17 Sep 06:06:47 - 19:53:54 |

Pinned in `backend/tests/test_docs_examples.py` (1 second tolerance).

# Muhurta finder, festival calendar and Tamil calendar

These three modules are rule engines layered on the panchang primitives in
[panchanga.md](panchanga.md) and [sunrise-and-sunset.md](sunrise-and-sunset.md).
All of them are Lahiri sidereal.

## Muhurta finder

Source: `muhurta.find_muhurtas(purpose, start_date, end_date, latitude,
longitude, timezone_name=None, birth_rashi_id=None, birth_nakshatra_id=None,
min_score=60, limit=30)`, served by `POST /api/find-muhurta`
(`GET /api/muhurta-purposes` lists the purposes).
**Kind:** lookup tables scored on astronomical inputs. The score is a ranking
aid of this project, not a classical quantity.

Inputs: purpose id, ISO date range (at most 120 days), latitude / longitude,
optional time zone, optional birth rashi (1-12) and birth nakshatra (1-27).

### Scoring (`score_day`)

Each day starts at 50. The day's panchang is computed, the best window is
chosen (see below), and the tithi / nakshatra used for scoring are the ones in
force in that window.

| Factor | Points |
| --- | --- |
| Tithi in the purpose's good list | +15 |
| Tithi in the purpose's bad list | -25 |
| Nakshatra in the good list | +20 |
| Nakshatra in the bad list | -25 |
| Weekday in the good list | +10 |
| Weekday in the bad list | -20 |
| Bhadra (Vishti karana) leaves less than 30 minutes of the window | -15 |
| Chandrabalam (only with a birth rashi): good house (1, 3, 6, 7, 10, 11) | +10 |
| Chandrabalam: neutral house (2, 5, 9) | 0 |
| Chandrabalam: weak house (4, 8, 12) | -10 |
| Tarabalam (only with a birth nakshatra): good tara (2, 4, 6, 8, 9) | +10 |
| Tarabalam: other tara | -10 |

The result is clamped to 0-100. Every factor that fired is returned in
`reasons` (positive) or `cautions` (negative) so the score is explainable.
Results at or above `min_score` are returned best first, capped at `limit`;
`all_days` carries every scanned day.

### Window selection (`_best_window`)

Every (tithi, nakshatra) pair that overlaps between sunrise and the next
sunrise is a candidate window (the overlap of the two spans). Candidates are
ranked by their tithi + nakshatra points, plus Tarabalam and Chandrabalam when
birth data is given; the highest wins and the earliest wins a tie. Vishti
(Bhadra) spans are then cut out of the winning window; if less than 30 minutes
remain the window is kept and the Bhadra penalty applies. Chandrabalam is
judged on the Moon sign at the window start (`_moonsign_at`), not the sunrise
Moon sign. The window is not restricted to daylight and does not avoid Rahu
Kalam; those are returned alongside for the reader.

### Strict window for marriage (`_strict_window`)

Marriage does not use the ranking above. Its `window_rules` reproduce
DrikPanchang's Vivaha list (New Delhi 2026-2027: 729 of 730 days agree, and
every published start / end time is within 3 minutes). **Kind:** convention
fitted to an external source.

1. Take the day's nakshatras from sunrise to the next sunrise and keep the
   eleven marriage stars: Rohini, Mrigashira, Magha, Uttara Phalguni, Hasta,
   Swati, Anuradha, Mula, Uttara Ashadha, Uttara Bhadrapada, Revati.
2. Drop the gandanta quarters: the first pada of Magha and Mula and the last
   pada of Revati (a pada is a quarter of the nakshatra's time span).
3. Cut out the nine prohibited yogas (Vishkumbha, Atiganda, Shula, Ganda,
   Vyaghata, Vajra, Vyatipata, Parigha, Vaidhriti).
4. Cut out Vishti (Bhadra) and the four fixed karanas (Shakuni, Chatushpada,
   Naga, Kimstughna). The fixed karanas also remove the end of Krishna
   Chaturdashi, Amavasya and the start of Shukla Pratipada.
5. The first span that is left is the muhurta window. No minimum length is
   applied (Drik publishes windows as short as 7 minutes).

When nothing is left the day gets a caution ("No auspicious nakshatra is
available", "A prohibited yoga covers the auspicious nakshatra", ...) and its
score is capped at 40, below the listing threshold. Tithi and weekday never
remove a day; favourable ones only raise the score.

Two details are empirical, copied from what Drik does rather than from a text:
only the first two nakshatras and the first two yogas of the panchang day are
considered (a third nakshatra shortly before the next sunrise never opens a
window, a third yoga never closes one), and the window shown is the first
span, not the longest. One known difference remains: 8 May 2027, where Drik
rejects a 16-minute span of Rohini before Atiganda.

Tests: `tests/test_marriage_drik.py` (fixture
`tests/fixtures/drikpanchang_marriage_delhi_2026_2027.json`).

### Strict window for Griha Pravesh

Griha Pravesh uses the same function with different rules, fitted to
DrikPanchang's Griha Pravesh list (New Delhi 2026-2027: all 730 days agree,
every published start / end time within 3 minutes). **Kind:** convention
fitted to an external source.

1. The day is blocked outright (see Vetoes) when the amanta lunar month at
   sunrise is not Magha, Phalguna, Vaishakha, Jyeshtha, Kartika or
   Margashirsha, on a Sunday or Tuesday, in an Adhika month, or while Jupiter
   or Venus is combust.
2. Keep the eight house-entry stars: Rohini, Mrigashira, Uttara Phalguni,
   Chitra, Anuradha, Uttara Ashadha, Uttara Bhadrapada, Revati.
3. Keep only the part inside an accepted tithi: Shukla 2, 3, 5, 7, 10, 11, 13
   and Krishna 1, 2, 3, 5, 7, 10, 11. Shukla Pratipada, both Dwadashis and
   Krishna Trayodashi are rejected. Only the first two tithis of the panchang
   day count (empirical, like the nakshatra depth).
4. The first span that is left is the window. Yogas and karanas (Bhadra
   included) do not cut it.

Drik does not apply Kharmas or Chaturmas to house entry: it lists days while
the Sun is in Dhanu or Meena (18 Dec 2026, 15 Mar - 1 Apr 2027) and in Kartika
before Devutthana Ekadashi (11 Nov 2026). We follow it, and days inside
Kharmas carry a caution so a reader who avoids that month can skip them.

Tests: `tests/test_griha_pravesh_drik.py` (fixture
`tests/fixtures/drikpanchang_griha_pravesh_delhi_2026_2027.json`).

### Vetoes

A veto forces the score to 0 and sets `vetoed: true`. Which vetoes apply is
part of each purpose definition.

| Veto | Rule | Kind |
| --- | --- | --- |
| `combust` | Jupiter within 11 degrees of the Sun, or Venus within 8 degrees (retrograde) / 6.3 degrees (direct), tested on the day and 3 days either side (Vriddha / Balya tara) | astronomical + convention |
| `chaturmas` | from the start of the Devshayani Ekadashi tithi (Ashadha Shukla 11) to the start of the Devutthana Ekadashi tithi (Kartika Shukla 11), found by `_chaturmas_span`; a day (sunrise to next sunrise) that overlaps the period at all is blocked | astronomical + convention |
| `kharmas` | Sun in sidereal Dhanu or Meena at any time between sunrise and the next sunrise, so the two sankranti days are blocked too (the panchang's `kharmas` field) | astronomical + convention |
| `adhika` | sunrise or the next sunrise lies in an intercalary lunar month (`_is_adhika_at`: no sankranti between the bounding new moons), so the days the month begins and ends in are blocked too | astronomical + convention |
| `lunar_month` | the amanta lunar month at sunrise is not in the purpose's `good_lunar_months` (Griha Pravesh only) | convention |
| `weekday` | the weekday is in the purpose's `avoid_weekdays` (Griha Pravesh only; elsewhere those weekdays only lower the score) | convention |

Note on the Venus orb: the 6.3 degree direct orb is deliberately tighter than
the classical 10 degrees (which the Dosha Tyajyam panel in `tyajyam.py` uses);
it was chosen to match DrikPanchang's 2026-2027 udaya / asta dates (real heliacal dates move by about a day around any fixed orb). See the open questions in
[`../calculation-reference.md`](../calculation-reference.md).

### Purpose tables

`PURPOSES` defines 13 purposes: marriage, engagement, griha_pravesh,
bhoomi_pujan, property_purchase, vehicle, gold_purchase, business, travel,
education, namakarana, annaprashana, medical. Each has good / bad tithis,
good / bad nakshatras, good / bad weekdays and its veto list. Rikta tithis
(4, 9, 14 of both pakshas) and Amavasya are bad for every purpose except
marriage (see the strict window above). The other tables
follow the Muhurta Chintamani lists as published by mainstream panchangas; they
are not pinned to one external source cell by cell; only marriage and
griha_pravesh are.

Out of scope (not computed): lagna shuddhi (choosing the rising sign and
navamsa for the event), Panchaka, Vedha / Latta / Ekargala and the other
marriage doshas, planetary strength of the event chart, and regional
exceptions. The finder is a first filter on panchang shuddhi, not a complete
muhurta.

Tests: `tests/test_muhurta.py`, `tests/test_muhurta_vetoes.py`,
`tests/test_muhurta_api.py`, `tests/test_marriage_drik.py`,
`tests/test_griha_pravesh_drik.py`.

### Worked example

Marriage, New Delhi, 2026-11-20 to 2026-12-05, no birth data.

| Day | Working | Score |
| --- | --- | --- |
| Fri 20 Nov | Shukla Dashami, Uttara Bhadrapada and Friday are all favourable, but the day is still inside Chaturmas (2026-07-25 to 2026-11-20) | 0 (vetoed) |
| Sat 21 Nov | 50 + 15 (Shukla Dwadashi) + 20 (Uttara Bhadrapada); Saturday is neutral; no Bhadra in the window | 85 |

## Festival calendar

Source: `festivals.compute_festivals(year, latitude, longitude,
timezone_name=None)`, served by `GET /api/festivals`. Years 1900-2100.
**Kind:** rule table (`TITHI_RULES`, `NAKSHATRA_RULES`, `SANKRANTI_EXTRAS`,
`EKADASHI_NAMES`) applied to astronomical instants. No dates are hardcoded.

### Lunar months

1. All new moons around the year are found (elongation = 0).
2. An amanta month runs from one new moon to the next and is named after the
   sign the Sun is in at its end (Mesha -> Chaitra ... Meena -> Phalguna).
3. A month with **no** Sun ingress is **Adhika** and takes the name of the
   following month. A month with two ingresses (Kshaya masa, very rare) is not
   specially handled and is untested.
4. Rules are written in the **Purnimanta** convention: Shukla paksha keeps the
   amanta name, Krishna paksha takes the next month's name. An Adhika month
   keeps its own name for both pakshas and hosts only its Ekadashis, Purnima
   and Amavasya (exception: Ganga Dussehra stays in the first, adhika, Jyeshtha,
   following DrikPanchang).

### From a tithi to a civil day (`kala`)

Daylight is split into five equal parts (pratah, sangava, madhyahna, aparahna,
sayahna). A rule names the part of the day the tithi must cover:

| `kala` | Window | Example |
| --- | --- | --- |
| `udaya` (default) | tithi at sunrise; a kshaya tithi falls back to the day it starts and ends in | most festivals |
| `madhyahna` | third fifth of the day | Rama Navami, Ganesh Chaturthi |
| `purvahna` | sunrise to midday; the earlier day keeps it unless the next covers one muhurta (48 min) more | Akshaya Tritiya |
| `aparahna` | fourth fifth of the day | Vijayadashami, all Shraddha tithis |
| `sayahna` | last fifth of the day | Narasimha Jayanti |
| `pradosh` | first fifth of the night after sunset | Diwali, Dhanteras |
| `nishita` | 48 minutes centred on the midpoint of the night | Maha Shivaratri, Kali Puja |
| `moonrise` | tithi at local moonrise | Karwa Chauth, Sakat Chauth |
| `arunodaya` | 1 h 36 m before sunrise | Narak Chaturdashi |

When both candidate days qualify, the day whose window the tithi covers more
wins; `mode="full"` requires the whole window.

### Special rules

- **Ekadashi (Smarta):** the last day Ekadashi prevails at sunrise; moved one
  day earlier if Dwadashi would be absent at the following sunrise. Parana =
  first fifth of the next day, after Hari Vasara (first quarter of Dwadashi)
  and before Dwadashi ends. Vaishnava (Gauna) Ekadashi is not listed.
- **Krishna Janmashtami:** the night on which Ashtami and Rohini both cover
  nishita; else the last day with Ashtami at sunrise; else the night Ashtami
  covers midnight.
- **Holika Dahan / Raksha Bandhan:** Bhadra-avoidance cascades fitted to
  DrikPanchang's published muhurta pages (see the module docstring for the
  exact order). Bhadra Puccha uses a proportional split of the Bhadra span.
- **Sankranti:** the civil day of the Sun's ingress; an ingress after sunset
  into Mithuna, Kanya, Dhanu, Makara or Meena (`_SANKRANTI_PUNYA_AFTER`) moves
  to the next day.
- **Nakshatra festivals:** Onam (Shravana at sunrise with the Sun in Simha),
  Saraswati Avahan / Puja, Maha Bharani, Magha Shraddha (nakshatra through
  aparahna in the right paksha).
- **Eclipses:** `swe.sol_eclipse_when_glob` and `swe.lun_eclipse_when`; times
  are **global** and are not filtered for visibility at the location.
- **Periods:** Adhika Masa, Chaitra / Sharad Navratri, Chaturmas, Pitru Paksha
  and Durga Puja are spans between the corresponding events.

Rules marked empirical in the code (Holika Dahan / Raksha Bandhan Bhadra
handling, the Akshaya Tritiya margin) reproduce DrikPanchang for the pinned
years; they are conventions of that publisher rather than a single classical
citation.

Not modelled: Vaishnava / ISKCON dates, Tamil / Malayalam / Bengali regional
calendars, sect-specific observance differences.

Reference and tests: `tests/test_festivals.py` pins New Delhi 2026 and 2027
against DrikPanchang (fixture
`tests/fixtures/drikpanchang_festivals_delhi.json`).

### Worked example

Diwali (Lakshmi Puja) 2026, New Delhi. Rule: Kartika Krishna Amavasya,
`pradosh`.

| Step | Value |
| --- | --- |
| Amavasya (Purnimanta Kartika) | 2026-11-08 11:28:23 to 2026-11-09 12:32:07 IST |
| Sunset 8 Nov / next sunrise | 17:31:34 / about 06:38 |
| Pradosh 8 Nov (first fifth of the night) | 17:31:34 to 20:08:59, fully inside Amavasya |
| Pradosh 9 Nov | starts about 17:31, after Amavasya has ended |
| Result | **8 November 2026** |

Other 2026 New Delhi results from the same run: Maha Shivaratri 15 Feb
(nishita 00:11:01 to 00:59:01 on the 16th), Nirjala Ekadashi 25 Jun (parana
26 Jun 05:24:58 to 08:12:34), Adhika Jyeshtha 17 May to 15 Jun, Chaturmas
25 Jul to 20 Nov.

## Tamil calendar

Source: `tamil_calendar.compute_tamil_calendar(date_iso, timezone_name,
nakshatra_index)`; exposed as `panchang["tamil_calendar"]`.

| Field | Rule | Kind |
| --- | --- | --- |
| Tamil month | sidereal sign of the Sun at the **end of the local civil day** (23:59:59): Mesha = Chithirai ... Meena = Panguni | astronomical + convention |
| Tamil date | local civil days since the day of that sankranti, plus 1 | convention |
| Tamil year | 60-year cycle, `((year - 1987) mod 60) + 1` with Prabhava = the year starting April 1987; the year changes on the local date of Mesha Sankranti | lookup |
| Nokku Naal | Mel / Keezh / Sama by the day's nakshatra (three fixed sets of nine) | lookup |
| Kari Naal | fixed Tamil dates per month (`_KARI_NAAL`) | lookup |
| Thaniya Naal | two fixed Tamil dates per month (`_THANIYA_NAAL`; variants exist for Aippasi and Thai) | lookup |

Convention note: the month-start rule used here is "the sankranti day itself
is day 1 whenever the ingress happens before local midnight". The traditional
Tamil Nadu rule starts the month on the same day only when the sankranti
occurs before sunset, otherwise on the next day; Kerala uses an aparahna rule.
Dates can therefore differ by one day from printed Tamil panchangams when the
ingress falls between sunset and midnight. The function docstring says "local
noon" while the code samples the end of the day.

Worked example: 2026-09-17, `Asia/Kolkata`. The Sun is at 149.928 (Simha) at
sunrise and enters Kanya later that day, so the day is **Purattasi 1**, year
Parabhava (40th of the cycle); with Anuradha (17) it is a Sama Nokku Naal.

Tests: `tests/test_tamil_calendar.py`.

# Charts and dashas

Entry point: `calculator.compute_chart(year, month, day, hour, minute,
latitude, longitude, timezone_name=None, ayanamsa="lahiri")`, served by
`POST /api/calculate` (`birth_date` `YYYY-MM-DD`, `birth_time` `HH:MM` 24 h,
`latitude`, `longitude`, optional `timezone`, optional `ayanamsa`).

## Lagna (ascendant)

**Kind:** astronomical.

`swe.houses_ex(jd_ut, latitude, longitude, b"P", sidereal_flag)` and take
`ascmc[0]`. The house-system letter (`P`, Placidus) is irrelevant to the result
because only the ascendant is used; no Placidus cusps are read.

Edge cases: the ascendant moves about 1 degree every 4 minutes, so a birth time
known only to the minute leaves about +/- 0.125 degrees of uncertainty; near a
sign boundary this can change every house. Above the polar circles the
ascendant is still defined but can jump; no special handling exists.

## Houses

**Kind:** convention (whole-sign houses).

`house = ((planet_sign - ascendant_sign) mod 12) + 1`. The sign containing the
ascendant is the whole first house. No other house system (Sripati, Placidus,
KP cusps, Bhava Chalit) is implemented, even when a KP ayanamsa is selected.

## Divisional charts (vargas)

Source: `vargas.varga_sign(longitude, n)` and `varga_degree_in_sign`.
**Kind:** convention (Parashari rules). Rendered order `VARGA_ORDER` =
D1, 2, 3, 4, 7, 9, 10, 11, 12, 16, 20, 24, 27, 30, 40, 45, 60.

Let `sign` be the D1 sign (1-12), `d` the degree in sign (0-30),
`part = floor(d / (30 / n))` counted from 0. "From X" means the varga sign is
X advanced by `part` signs.

| Varga | Rule |
| --- | --- |
| D1 Rashi | the sign itself |
| D2 Hora | odd sign: 0-15 Leo, 15-30 Cancer; even sign: 0-15 Cancer, 15-30 Leo |
| D3 Drekkana | parts of 10 degrees: same sign, 5th, 9th |
| D4 Chaturthamsa | parts of 7.5 degrees: same sign, 4th, 7th, 10th |
| D7 Saptamsa | odd sign from the same sign; even sign from the 7th |
| D9 Navamsa | `floor(((longitude * 9) mod 360) / 30) + 1` |
| D10 Dashamsa | odd sign from the same sign; even sign from the 9th |
| D11 Rudramsa | start sign = count the sign's number backwards from Aries (Aries -> Aries, Taurus -> Pisces, Gemini -> Aquarius ...), then forward by `part`; no odd / even distinction |
| D12 Dvadashamsa | from the same sign |
| D16 Shodashamsa | movable signs from Aries, fixed from Leo, dual from Sagittarius |
| D20 Vimshamsa | movable from Aries, fixed from Sagittarius, dual from Leo |
| D24 Chaturvimshamsa | odd signs from Leo, even from Cancer |
| D27 Bhamsa | fire signs from Aries, earth from Cancer, air from Libra, water from Capricorn |
| D30 Trimshamsa | uneven, see below |
| D40 Khavedamsa | odd signs from Aries, even from Libra |
| D45 Akshavedamsa | movable from Aries, fixed from Leo, dual from Sagittarius |
| D60 Shashtyamsa | from the same sign (parts of 0.5 degrees) |

D30 Trimshamsa (five unequal parts ruled by the five non-luminaries):

| Odd signs | Sign | Even signs | Sign |
| --- | --- | --- | --- |
| 0-5 | Aries (Mars) | 0-5 | Taurus (Venus) |
| 5-10 | Aquarius (Saturn) | 5-12 | Virgo (Mercury) |
| 10-18 | Sagittarius (Jupiter) | 12-20 | Pisces (Jupiter) |
| 18-25 | Gemini (Mercury) | 20-25 | Capricorn (Saturn) |
| 25-30 | Libra (Venus) | 25-30 | Scorpio (Mars) |

Degree inside the varga sign: `(d * n) mod 30`; for D30 the position inside the
uneven part is scaled linearly to 0-30.

Conventions and alternatives not implemented: only the Parashari Hora (Sun /
Moon) is offered for D2; D3 is the Parashari Drekkana (not Jagannatha or
Somanatha); D11 and D24 have competing definitions in the literature; D60 uses
the cyclic "from the same sign" rule. Boundaries are half-open: a planet
exactly on a division boundary belongs to the later part. Each varga's
ascendant is the varga sign of the ascendant longitude, and houses in a varga
are whole-sign from that.

Tests: `tests/test_vargas.py` (27 tests, one class per varga including
`TestD30Trimshamsha`).

## Vimshottari Dasha

Source: `calculator.compute_vimshottari_dasha(moon_longitude, birth_dt_utc)`,
`dasha_extras.py`, and `frontend/src/lib/dasha.ts` for levels 3 to 5.
**Kind:** convention on an astronomical input (the Moon's sidereal longitude).

Constants: order Ketu 7, Venus 20, Sun 6, Moon 10, Mars 7, Rahu 18,
Jupiter 16, Saturn 19, Mercury 17 (total 120 years).

Algorithm:

1. `n = floor(M / 13.3333)`; first lord = `NAKSHATRA_LORDS[n mod 9]`.
2. `fraction_elapsed = (M - n * 13.3333) / 13.3333`.
3. Balance of the first Mahadasha = `years(lord) * (1 - fraction_elapsed)`.
4. First Mahadasha runs from birth to birth + balance; the following eight
   lords follow in order with their full spans (9 periods are returned,
   covering up to 120 years from the conceptual start).
5. A year is **365.25 days** (`_add_years`); dates are UTC timestamps.
6. Antardasha (level 2): inside a Mahadasha of lord L the nine sub-periods
   start with L and follow the same order; length =
   `MD_years * AD_years / 120`. For the first Mahadasha the conceptual start
   (`end - full span`) is used so all nine Antardashas, including the ones
   that ended before birth, are listed.
7. Pratyantar (3), Sukshma (4) and Prana (5) repeat the same proportional
   split one level down: `parent_years * lord_years / 120`.

Output: `dasha` (Mahadashas with `lord`, `start`, `end`, `years`) and
`dasha_antar` (the same with nested `antardashas`). The first Mahadasha's
`years` is the balance rounded to 3 decimals; its `start` is the birth instant.

Conventions to be aware of:

- The 365.25-day year is one of several in use (others: 360-day savana year,
  365.2422 tropical, true solar return). Over a 120-year cycle the choice moves
  late periods by weeks to years relative to 360-day software.
- The Moon's longitude depends on the selected ayanamsa, so the dasha balance
  changes with the ayanamsa selector.
- `dasha_benefit_houses` (`dasha_extras.compute_benefit_houses`) is a
  star-lord-first reading used by the UI: houses occupied and owned by the
  lord's nakshatra lord, then by the lord itself (whole-sign, duplicates
  dropped; Rahu / Ketu own no sign). It is an interpretive convention, not a
  classical formula.

## Ashtakavarga

Source: `calculator.compute_ashtakavarga`, table `BAV_RULES`.
**Kind:** lookup.

For each of the seven planets, `BAV_RULES[planet][contributor]` lists the
houses (counted from the contributor's sign, 1 = same sign) that receive a
point. Contributors are the seven planets and the Ascendant.
`target_sign = (contributor_sign - 1 + house - 1) mod 12`. The
Sarvashtakavarga is the sum of the seven Bhinnashtakavarga rows per sign.
With the standard Parashari table the SAV total is always 337 (Sun 48,
Moon 49, Mars 39, Mercury 54, Jupiter 56, Venus 52, Saturn 39). No reductions
(Trikona / Ekadhipatya shodhana) are applied.

## Jaimini

Source: `jaimini.py`. **Kind:** convention.

- Chara Karakas: the seven planets Sun..Saturn ranked by degree in sign,
  highest first: Atma, Amatya, Bhratru, Matru, Putra, Gnati, Dara. The 7-karaka
  scheme is used (Rahu is excluded; no 8-karaka option). Ties are not handled
  specially.
- Karakamsa: the chart drawn with the D9 sign of the Atmakaraka as lagna.
- Swamsa: the chart drawn with the D9 sign of the ascendant as lagna.

Naming note: authors differ on what "Karakamsa" and "Swamsa" denote (navamsa
positions on the rasi chart versus the navamsa chart itself). The module
places navamsa positions around the lagna described above.

## Worked example

Birth 1990-01-01 12:00 `Asia/Kolkata`, New Delhi, Lahiri (the `delhi_chart`
fixture in `tests/conftest.py`).

Ascendant and houses:

- Ascendant 343.92264 -> sign floor(343.92264 / 30) + 1 = 12 (Pisces),
  13 deg 55' 22".
- Sun in Sagittarius (9): house ((9 - 12) mod 12) + 1 = 10.

Vargas of the Sun (256.859923 = Sagittarius 16.859923, odd, dual, fire):

| Varga | Working | Sign |
| --- | --- | --- |
| D2 | odd sign, 16.86 >= 15 | Cancer (4) |
| D9 | 256.859923 x 9 = 2311.739; mod 360 = 151.739; / 30 = 5.06 | Virgo (6) |
| D11 | Sagittarius is 9th -> start Leo; part floor(16.86 / 2.7273) = 6 | Aquarius (11) |
| D30 | odd sign, 10-18 | Sagittarius (9) |

Vimshottari:

| Step | Value |
| --- | --- |
| Moon | 306.465258 |
| Nakshatra | 306.465258 / 13.333333 = 22.98489 -> index 22 Dhanishta, lord Mars (7 years) |
| Fraction elapsed | 0.98489 |
| Balance | 7 x (1 - 0.98489) = 0.1057 years = 38.62 days |
| Mars Mahadasha ends | 1990-02-08 21:24:46 UTC |
| Rahu Mahadasha | 1990-02-08 to 2008-02-09 (18 x 365.25 days) |
| Rahu-Rahu Antardasha | 18 x 18 / 120 = 2.7 years, ends 1992-10-22 01:36:46 UTC |
| Rahu-Jupiter Antardasha | 18 x 16 / 120 = 2.4 years, ends 1995-03-17 16:00:46 UTC |

Ashtakavarga: SAV by sign (Aries..Pisces) =
29, 31, 30, 24, 27, 31, 30, 29, 32, 25, 19, 30 (sum 337).

Jaimini: Atmakaraka Saturn (21.9097 in sign), Amatyakaraka Sun (16.8599),
Bhratrukaraka Mars (16.1181); Karakamsa lagna = D9 sign of Saturn = Libra (7);
Swamsa lagna = D9 sign of the ascendant = Scorpio (8).

Pinned in `backend/tests/test_docs_examples.py`.

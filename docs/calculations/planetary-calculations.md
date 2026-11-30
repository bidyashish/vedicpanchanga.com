# Planetary calculations

Positions come from `calculator.compute_chart` (birth chart, any supported
ayanamsa) and `transits.py` (Lahiri). Everything else on this page is a rule
applied to those positions. See
[astronomical-foundations.md](astronomical-foundations.md) for flags and frames.

## Positions, retrograde and combustion

Source: `calculator.py` (`compute_chart`, `_planet_entry`, `_is_combust`).

| Quantity | Rule | Kind |
| --- | --- | --- |
| Longitude | `swe.calc_ut(jd, body, sidereal_flag \| FLG_SWIEPH \| FLG_SPEED)`, degrees 0-360, rounded to 6 decimals in the response | astronomical |
| Bodies | Sun, Moon, Mars, Mercury, Jupiter, Venus, Saturn, Rahu (mean node), Ketu (Rahu + 180), Uranus, Neptune, Pluto | |
| Retrograde | longitudinal speed < 0. Never set for the Sun, Moon, Rahu or Ketu (the nodes are always retrograde in the mean; the flag is suppressed by convention) | astronomical |
| Combust | angular separation from the Sun <= 5 degrees, for Moon, Mars, Mercury, Jupiter, Venus, Saturn | **simplified convention** |
| Sign, degree, nakshatra, pada, lords | see astronomical-foundations.md | |
| House | whole-sign from the ascendant, see [charts-and-dashas.md](charts-and-dashas.md) | convention |

Combustion note: the flat 5 degree orb replaced the classical per-planet orbs
(Moon 12, Mars 17, Mercury 14 / 12 retrograde, Jupiter 11, Venus 10 / 8
retrograde, Saturn 15) on purpose (issue #80). It will disagree with software
that uses the classical orbs. The Dosha Tyajyam and Muhurta veto code use their
own orbs for Jupiter and Venus - three different combustion definitions exist
in the code base (see the open questions in
[`../calculation-reference.md`](../calculation-reference.md)).

## Special placements (dignity and sensitive degrees)

Source: `placements.compute_special_placements` annotates each planet in place.

| Flag | Rule | Kind |
| --- | --- | --- |
| `exalted` / `debilitated` | by **sign only**: exaltation Sun Aries, Moon Taurus, Mars Capricorn, Mercury Virgo, Jupiter Cancer, Venus Pisces, Saturn Libra, Rahu Taurus, Ketu Scorpio; debilitation is the opposite sign | lookup |
| `own_sign` | planet is the lord of the sign it occupies | lookup |
| `moolatrikona` | Sun Leo 0-20, Moon Taurus 4-20, Mars Aries 0-12, Mercury Virgo 16-20, Jupiter Sagittarius 0-10, Venus Libra 0-15, Saturn Aquarius 0-20 (lower bound inclusive, upper exclusive) | lookup |
| `vargottama` | D1 sign = D9 sign | derived |
| `digbala` | Jupiter and Mercury in house 1, Sun and Mars in 10, Moon and Venus in 4, Saturn in 7 (whole house, no graded strength) | lookup |
| `pushkara_bhaga` | within 1 degree of the sign's Pushkara degree; Aries..Pisces: 21, 14, 18, 9, 19, 24, 21, 14, 18, 9, 19, 24 (`PUSHKARA_BHAGA`) | lookup |
| `pushkara_navamsa` | D9 sign in `PUSHKARA_NAVAMSA[D1 sign]` | lookup |
| `mrityu_bhaga` | within 1 degree of the planet's Mrityu degree for that sign (`MRITYU_BHAGA`, Sun..Saturn) | lookup |
| `gandanta` | last 3 deg 20 min of a water sign or first 3 deg 20 min of a fire sign | convention |
| `neecha_bhanga` | a debilitated planet whose debilitation-sign lord, or the planet exalted in that sign, is in a kendra (1, 4, 7, 10) from the lagna or from the Moon | convention (2 of the classical conditions) |
| `parivartana` | two planets each occupying a sign owned by the other | derived |
| `graha_yuddha` | two of Mars, Mercury, Jupiter, Venus, Saturn within 1 degree of longitude | convention |

Known simplifications:

- Exaltation / debilitation ignore the exact degree of deepest exaltation, and
  when the exaltation sign is also the planet's own sign or moolatrikona (for
  example Mercury in Virgo) several flags are true together; the UI chooses
  which to show.
- Rahu / Ketu dignities (Taurus / Scorpio) are one of several traditions.
- Neecha Bhanga implements two conditions; other classical cancellations
  (exchange, aspect by the dispositor, exalted navamsa) are not checked.
- Graha Yuddha does not name a winner and ignores latitude.

## Drishti (aspects)

Source: `drishti.compute_aspects`. **Kind:** convention.

- Every planet aspects the 7th sign from itself.
- Special aspects: Mars 4th and 8th, Jupiter 5th and 9th, Saturn 3rd and 10th,
  Rahu and Ketu 5th and 9th (an optional tradition).
- Aspects are sign to sign (rashi drishti of the graha, not degree orbs).
  `offset = ((to_sign - from_sign) mod 12) + 1`.
- `strength` is a display heuristic, not Sphuta Drishti: the angle between the
  planet and the midpoint of the aspected sign is compared with the nearest
  multiple of 30 degrees; deviation < 1 -> 100, < 5 -> 90, < 10 -> 75,
  < 15 -> 60, else 50.
- `benefic` is true for Jupiter, Venus, Moon, Mercury (natural benefics,
  regardless of the Moon's phase or Mercury's associations).
- Mutual aspects are pairs that aspect each other's signs.

## Friendship tables

Source: `relationships.compute_friendship_tables`.

- **Natural** (`NATURAL_FRIENDSHIP`): the standard Parashari friend / neutral /
  enemy table for the seven planets, extended with Rahu and Ketu rows (the
  extension is a convention; classical texts differ). Kind: lookup.
- **Temporal**: planet A is a temporary friend of B when A is in house 2, 3, 4,
  10, 11 or 12 counted from B's sign, otherwise an enemy. Kind: convention.
- **Composite (five-fold)**: friend + friend = Great Friend, friend + enemy =
  Neutral, neutral + friend = Friend, neutral + enemy = Enemy,
  enemy + friend = Neutral, enemy + enemy = Great Enemy.

Unverified point: `_temporal` returns **Friend** when two planets share a sign.
The classical rule lists houses 2, 3, 4, 10, 11, 12 as temporary friends and
the rest - including the 1st (same sign) - as temporary enemies. No test pins
the same-sign case.

## Kalsarpa Yoga

Source: `kalsarpa.analyse_kalsarpa`. **Kind:** convention.

Present when all seven visible planets (Sun..Saturn) lie on one side of the
Rahu-Ketu axis (all on the arc from Rahu to Ketu, or all on the arc from Ketu
to Rahu). The variant name is taken from Rahu's house (`KALSARPA_TYPES`, 12
names from Anant to Sheshnag) and the direction says which arc is occupied.
A planet conjunct a node within the arc boundary counts as inside; partial
Kalsarpa is not reported.

## Mangal Dosha

Source: `mangal.analyse` (PDF report only). **Kind:** convention.

Mars in house 1, 2, 4, 7, 8 or 12 counted from the Lagna or from the Moon. The
module also reports a list of commonly cited cancellations. The count from
Venus is not included. Traditions disagree on whether the 2nd house counts.

## Sade Sati

Source: `sade_sati.compute_sade_sati` (PDF report only).
**Kind:** astronomical ingress dates + convention.

1. Saturn's sidereal sign is sampled daily over 120 years from birth
   (365.2422 days per year).
2. Each sign change is refined by 20 bisection steps.
3. Relative to the natal Moon sign: house 12 = Sade Sati Rising, 1 = Peak,
   2 = Setting; houses 4 and 8 = Small Panoti (Dhaiya).

Retrograde re-entries produce separate segments. Output precision is the date.

## Transits

Source: `transits.compute_transits(start_date, end_date, latitude, longitude,
timezone_name, include_signs, include_nakshatras, include_retrograde,
include_moon, moon_nakshatras)`, served by `GET /api/transits`.
**Kind:** astronomical.

- Lahiri sidereal, geocentric. Latitude / longitude are used only to resolve
  the time zone.
- Each planet is sampled once per local day (the Moon every 6 hours).
- **Sign ingress** and **nakshatra ingress**: when the sign / nakshatra index
  differs between two samples the crossing is bisected (28 iterations).
- **Stations**: when the longitudinal speed changes sign between samples the
  zero of the speed is bisected; reported as retrograde or direct station.
- Rahu is the mean node and Ketu its antipode; the nodes get ingress events but
  no stations.

Edge case: two boundary crossings of the same kind between consecutive samples
(only plausible for a planet that crosses a boundary and returns within one
day near a station) would be reported as none. This has not been observed in
the tested ranges (`tests/test_transits.py`).

## Worked example

Birth 1990-01-01 12:00 `Asia/Kolkata`, New Delhi (28.6139 N, 77.2090 E), Lahiri.
JD (UT) 2447892.7708333, ayanamsa 23.717417.

| Body | Longitude | Sign and degree | Nakshatra (pada, lord) | House | Flags |
| --- | --- | --- | --- | --- | --- |
| Ascendant | 343.92264 | Pisces 13 deg 55' 22" | Uttara Bhadrapada (4, Saturn) | 1 | |
| Sun | 256.859923 | Sagittarius 16 deg 51' 36" | Purva Ashadha (2, Venus) | 10 | digbala |
| Moon | 306.465258 | Aquarius 06 deg 27' 55" | Dhanishta (4, Mars) | 12 | |
| Mars | 226.118116 | Scorpio 16 deg 07' 05" | Anuradha (4, Saturn) | 9 | own sign, vargottama |
| Mercury | 272.014436 | Capricorn 02 deg 00' 52" | Uttara Ashadha (2, Sun) | 11 | retrograde, vargottama |
| Jupiter | 71.458920 | Gemini 11 deg 27' 32" | Ardra (2, Rahu) | 4 | retrograde, mrityu bhaga |
| Venus | 282.530007 | Capricorn 12 deg 31' 48" | Shravana (1, Moon) | 11 | retrograde, mrityu bhaga |
| Saturn | 261.909691 | Sagittarius 21 deg 54' 35" | Purva Ashadha (3, Venus) | 10 | not combust (5.05 deg from the Sun) |
| Rahu | 294.726414 | Capricorn 24 deg 43' 35" | Dhanishta (1, Mars) | 11 | |
| Ketu | 114.726414 | Cancer 24 deg 43' 35" | Ashlesha (3, Mercury) | 5 | |

Checks you can do by hand:

- Sun sign: floor(256.859923 / 30) + 1 = 9 (Sagittarius); degree 16.859923.
- Sun house: ((9 - 12) mod 12) + 1 = 10.
- Saturn-Sun separation: 261.909691 - 256.859923 = 5.049768 > 5, so Saturn is
  not combust under the 5 degree rule (it would be under the classical 15).
- Kalsarpa: Rahu 294.73 -> Ketu 114.73. Jupiter (71.46) is on the Rahu-to-Ketu
  arc, the Sun (256.86) on the other, so Kalsarpa is not present.

Pinned in `backend/tests/test_docs_examples.py` (longitudes to 1e-4 degree).

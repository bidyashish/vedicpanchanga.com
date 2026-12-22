# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Versions track
`frontend/package.json` and the
[GitHub Releases](https://github.com/bidyashish/vedicpanchanga.com/releases) page.

## [Unreleased]

### Added

- **Native iOS app** (`ios/`, SwiftUI, iOS 26 or later). Panchang, Calendar, Kundali (charts, planets, five-level dasha, vargas, ashtakavarga, drishti, Jaimini, PDF), Festivals, Muhurta, Transits, Frequency, the Learn articles and Account, in all 15 languages with right-to-left layout for Arabic, Persian and Hebrew. It calls the same API as the website (with its own API key) and does no astronomy of its own. Translations are generated from the web locale files (`make ios-i18n`). Ad positions are in place but switched off. Not yet on the App Store; see `ios/README.md` for the setup that is still open.
- **Sign in with Apple and App Store subscriptions on the backend** (for the iOS app). `POST /api/auth/apple` verifies the identity token against Apple's keys; `POST /api/billing/apple/transaction` and `POST /api/billing/apple/notifications` verify App Store-signed data against the bundled Apple Root CA G3 and write the same Premium state Stripe does, so Premium bought in either place counts in both. Off until `APPLE_BUNDLE_ID` is set. `GOOGLE_CLIENT_IDS` lists extra accepted Google audiences (the iOS client id). Adds three nullable columns to `users` through the first `PRAGMA user_version` migration (applied automatically, mirrored to D1).
- **Sign in with Apple on the website, and sign-in up front in the iOS app.** The sign-in dialog gets a "Continue with Apple" button above the Google one (Apple's script loads only when it is pressed). Off until `APPLE_SERVICES_ID` is set; Apple needs the domain and the Return URL `https://vedicpanchanga.com/account` registered on that Services ID and does not allow localhost. In the iOS app the account block moved from the bottom of the More tab to the top: signed out it shows Continue with Apple / Google / email directly, signed in it shows the profile.
- **A URL per language.** Every page now also lives under a language prefix: `/hi/`, `/ta/kundali`, `/bn/festivals/diwali-2027` and so on for the 13 languages besides English (English stays at the root). Each copy is written into static HTML at build time in that language, with a translated title and description, its own canonical URL, `<html lang>` (and `dir="rtl"` for Arabic and Hebrew) and `hreflang` links to all the others, and is listed in the sitemap (about 1,400 URLs). The language switcher changes the URL; a saved language moves an unprefixed URL under its prefix; a language in the URL wins over the saved one for that visit. Privacy and Terms stay English text with the English canonical.
- **Landing pages for common searches.** `/marriage-muhurat-<year>` and `/griha-pravesh-muhurat-<year>` list every auspicious day of the year month by month with the muhurat window, nakshatra and tithi; `/ekadashi-<year>` lists all Ekadashi fasts with tithi and Parana times; `/festivals/<festival>-<year>` (Diwali, Holi, Maha Shivaratri and about 40 more) gives the date, tithi span and puja time plus the dates in the neighbouring years. All are computed for New Delhi by the same backend rules that are pinned to DrikPanchang, written into static HTML at build time for this year and the next (87 pages), added to the sitemap, linked from the footer and the festivals page, and translated in all 15 languages.
- **Today's panchang in the home page HTML.** The build asks the backend for today's panchang for the default city (Ujjain) and writes the whole page into `index.html` under a proper `<h1>` (about 2,700 words instead of an empty shell), so search engines see real content. The same data is embedded in the page, so the panchang appears at once instead of after the first request. The 6-hourly update job rebuilds the page when the date changes.
- **Per-route static HTML for search engines.** `npm run build` now prerenders every public route to `dist/<route>.html` with its own title, description, canonical URL, social tags and page content (the `/learn/*` articles in full). Before, every URL returned the same empty shell carrying the home page's title and canonical link. Needs the one-line nginx change in `infra/setup-vps.sh` (`try_files $uri $uri.html $uri/ /index.html`).
- **Kharmas on the daily panchang.** While the Sun is in Dhanu or Meena the Inauspicious section shows a Kharmas (Malmas) band with the two sankranti times; the API returns it as `kharmas`.
- **Two fixed ad positions** (`AdSlot`): mid-page on the panchang and above the footer, each active only when `VITE_ADSENSE_SLOT_IN_CONTENT` / `VITE_ADSENSE_SLOT_FOOTER` is set. Never shown to Premium users.
- **Calculation reference** (#106). `docs/calculation-reference.md` and eight pages under `docs/calculations/` document every Panchanga and chart calculation: source function, inputs and units, formula, algorithm, constants and lookup tables, output, edge cases, and whether each rule is astronomical, a convention or a lookup. Includes worked examples (New Delhi 2026-09-17 panchang, 1990-01-01 birth chart), a map of which tests are pinned to DrikPanchang versus self-consistency, and a list of 20 unverified or ambiguous rules. No calculation was changed.
- `backend/tests/test_docs_examples.py` pins the documented worked examples (15 tests) so the docs cannot drift from the code.
- **Daily and monthly calendar at `/calendar`** (#108). One page with a date selector (previous / next day, Today), a Sunday-to-Saturday month grid and the day's Panchangam. Each cell shows the Gregorian and Tamil date, the tithi and nakshatra at sunrise and symbols for Amavasya, Purnima, Ekadashi, Pradosham, monthly Shivaratri, Sankatahara Chaturthi, Shashti, Krittikai, Thiruvathirai, Ashtami, Navami and festivals. The grid is keyboard navigable (arrows, Page Up / Down). The day view adds Tamil month / date / year, Shaka year, paksha, moon sign, nakshatra pada, Chandrashtama, Sun and Moon times, the five limbs with end times, Rahu Kalam, Yamagandam, Gulikai, Abhijit, Dur Muhurtam and Saturn hora. A side column lists the month's observances, the symbol legend, the calculation settings and Chandrabalam / Chandrashtama for all twelve birth signs. Translated in all 15 languages.
- **Tamil wall-calendar layout at `/ta/calendar`** (#108). In Tamil the calendar page gets its own look: bilingual (Tamil • English) headings, a tinted Sunday column, the Tamil date in green with a month badge on day 1, tithi, nakshatra and observance names in each cell, festival pictures contributed by the reporter, and filter pills for wedding muhurtham, vratham and Kari Naal days. The side column lists the month's wedding-muhurtham days split into Valarpirai / Theipirai (the same marriage scan as the muhurat landing pages, for the chosen place), the vratham and festival days, the Kari Naal days and a legend. The other 14 languages keep the existing layout. `GET /api/month-calendar` now also returns `tamil.kari_naal` per day.
- `GET /api/month-calendar` (`backend/month_calendar.py`) returns the whole month grid in one call, built on the festival engine's cached sky. The Pradosham, Sankatahara Chaturthi, monthly Shivaratri, Shashti and Krittikai dates are pinned to DrikPanchang New Delhi 2026 in `backend/tests/test_month_calendar.py`.

### Fixed

- **iOS app: Islamic dates in Arabic, and Moon strength always "Ordinary".** In Arabic the panchang, calendar and festival dates were shown in the Islamic calendar (13 Rajab 1448 instead of 22 December 2026); every language now uses Gregorian dates. In all languages the calendar's "Moon strength by birth sign" card marked every sign as ordinary and the Chandrashtama row was missing, because the app compared the server's Sanskrit sign names with English ones. The website was not affected.
- **Word order in Hindi, Nepali, Bangla, Tamil and Japanese.** Phrases such as "until 07:26 PM", "Moon in Rohini" and "enters Leo" were built in English order ("तक 07:26 PM"). They are full sentences with a placeholder now, in all 15 languages, on the website and in the iOS app; German, Russian, Arabic and Persian transit lines read correctly as well.
- **Arabic, Hebrew and Persian: line order and arrows.** In the iOS app, lines that start with a time or a number were laid out left to right. "From - to" arrows now point in reading direction in the app and on the website. On the website, degrees no longer print backwards, switch knobs stay inside their track, the coloured edge of the time cards is on the reading side, and a time no longer breaks before AM / PM.
- **PDF in Arabic, Hebrew and Persian.** Lines mixing right-to-left words with numbers or Latin words were printed in the wrong order. In the Tamil PDF the Ashtakavarga planet names no longer overlap the first column.
- **iOS app: Ashtakavarga total and North Indian chart.** The Total column was hidden off-screen on most phones with no hint to scroll. In the narrow side houses of the chart, two longer planet names (Tamil) ran into the house number.
- **iOS app: "Continue with email" needed a second tap.** On an iPhone the sign-in sheet did not open on the first tap after a fresh start. On the panchang, a moonset after midnight no longer loses the end of its date in German, Arabic, Japanese and other languages.
- **Arabic: wrong word for Kundali.** The Kundali tab, its button and the Lagna chart title said "Kundalini"; they now use the same word as the rest of the Arabic text.
- **Births from November 2026 in western and central Canada were an hour off.** British Columbia, Alberta and Manitoba, among others, stop changing clocks, and the bundled time zone data (`pytz` 2026.1) did not know that yet, so the Lagna and every time of day could be wrong. `pytz` is now 2026.6; Havana and Casablanca are corrected as well. Births before the change are not affected. Guarded by `backend/tests/test_timezone_data.py`.
- **Premium bought in the iOS app could not follow the buyer to another account.** Someone who subscribed and later signed in a different way was told the subscription belongs to another account, even with Restore purchases. A running App Store subscription now moves to the account that restores it, and the previous account goes back to Free. The D1 backup handles such a move.
- **iOS app crash during animations** (1.0 build 2). The theme colours were resolved by a main-actor closure that SwiftUI also calls on its background render thread, so any animated screen (first seen on the festivals year arrows) could stop the app. The tone generator's audio callback had the same flaw. The sign-in sheet is also redesigned, and return submits it.
- **Names left in English in other languages.** Checked every page type on production in all 14 languages. Nakshatra names were in Latin letters in Chinese, Japanese, Russian, Arabic, Persian and Hebrew; tithi, yoga, karana, lunar month, Gowri and karaka names as well in Chinese and Japanese. The Muhurta purpose list, its birth-sign and birth-star pickers, the planet filter on Transits, the cookie notice and the "Home" link on the learn pages were English in every language. All are translated now (22 new keys per locale plus the `astro.ts` name tables).
- **One `<h1>` on the tool pages.** Muhurta, Transits, Festivals, Calendar and Frequency used an `<h2>` for the page title and had no `<h1>`.
- **Pravishte, National Nirayana date and Kali year.** Checked against DrikPanchang on 27 dates from 2021 to 2030: Pravishte / Gate was one day behind (the sankranti day is now day 1), the National Nirayana date was one to two days off (it is a fixed civil calendar starting 14 April, not a count from the sankranti), and the Kali year was one ahead and changed on 1 March instead of with the Shaka year. Pinned in `backend/tests/test_calendar_fields_drik.py`.
- `/api/health` now also reports `ephemeris_source` (`swiss` or `moshier`): the data files being present did not show whether Swiss Ephemeris could actually read them.
- **Build on a key-protected server.** With `API_KEYS` set, the prerender step got 401 from the backend and quietly wrote an empty home page and no landing pages. It now sends the site's `Origin` (override with `PRERENDER_ORIGIN`, or send a key with `PRERENDER_API_KEY`), so `npm run build` and the update cron work unchanged.
- **Griha Pravesh muhurat dates now match DrikPanchang.** The finder listed about three times as many days as Drik. House entry now needs one of eight nakshatras (Rohini, Mrigashira, Uttara Phalguni, Chitra, Anuradha, Uttara Ashadha, Uttara Bhadrapada, Revati) overlapping an accepted tithi, in an accepted lunar month (Magha, Phalguna, Vaishakha, Jyeshtha, Kartika, Margashirsha), never on a Sunday or Tuesday. As on Drik, Kharmas and Chaturmas no longer block house entry (the lunar month does); days inside Kharmas carry a caution. All 730 days of 2026-2027 for New Delhi agree, with every start / end time within 3 minutes (`tests/test_griha_pravesh_drik.py`).
- **Marriage muhurat dates now match DrikPanchang.** The finder listed far too many days because any good tithi + nakshatra + weekday mix scored high. Marriage now needs a real window: one of the eleven marriage nakshatras (Shravana is not one), minus the first quarter of Magha / Mula and the last quarter of Revati, minus the nine prohibited yogas, Bhadra and the fixed karanas. Tithi and weekday no longer remove a day. Checked against Drik's New Delhi list for 2026 and 2027: all 155 marriage days and their start / end times agree, 729 of 730 days overall (`backend/tests/test_marriage_drik.py`).
- **Blackout periods include the days they begin and end in.** The day Chaturmas starts (13 Jul 2027) and the first day of an Adhika month (16-17 May 2026) are now prohibited, Chaturmas ends when the Devutthana Ekadashi tithi begins (10 Nov 2027 is free), and the Venus combustion orb moved from 6 to 6.3 degrees (4 Feb 2026).
- **Marriage and other muhurtas are blocked on the Kharmas sankranti days.** The day the Sun enters or leaves Dhanu / Meena after sunrise (16 Dec 2026, 14 Jan 2027, 15 Mar 2027) was treated as free because only the sunrise Sun sign was checked; it is now vetoed as "day partially overlaps the prohibited solar month", as on DrikPanchang.
- **Bhadra stops at the next sunrise** on the daily panchang, as on DrikPanchang (the part after sunrise is listed on the next day).
- **Times no longer get a wrong date suffix when the browser is in a different timezone from the chosen place.** Viewing a city west of your own timezone (for example New York from a browser set to Tokyo) appended the date to every same-day time on the Panchang, Calendar and Festivals pages, and dropped it from the times that really fall on the next day. `formatTimeWithDate` now compares against the location's calendar day directly.
- **Varjyam and Amrit Kalam now match DrikPanchang** (#106). Both windows last 4 ghatikas of the nakshatra's actual span (about 90 to 108 minutes) instead of 1.6 ghatikas (about 42 minutes). Amrit Kalam uses the classical start table instead of a "Varjyam + 26.67 ghatikas" approximation, so its start moves by up to several hours. Mula gets its second Varjyam. All 27 nakshatras are pinned to DrikPanchang New Delhi (17 Sep - 15 Oct 2026) in `backend/tests/test_varjyam.py`.
- **Varjyam, Amrit Kalam and the Siddhi yogas follow the panchang day** (#106). Varjyam and Amrit Kalam list only windows that start between sunrise and the next sunrise (a window from the evening before is no longer shown), and Sarvartha / Amrita Siddhi Yoga windows are clipped to the weekday instead of spanning the whole nakshatra. Checked against DrikPanchang on 35 days.
- **Nakshatra Tyajyam is the same window as Varjyam** (#106): it lasts 4 ghatikas of the nakshatra span instead of a fixed 96 minutes, Chitra starts at ghatika 20 (was 56), Hasta at 21 (was 22), and Mula gets its second window. The UI description no longer says "96-min".
- **Sarvartha Siddhi Yoga on Mondays** (#106): the set is Rohini, Mrigashira, Pushya, Anuradha, Shravana. It held Jyeshtha instead of Anuradha and lacked Shravana. Confirmed on seven Mondays of 2026 on DrikPanchang.
- **Nakshatra start time across 0 degrees Aries** (#106): on a day whose sunrise fell in Ashwini (sometimes Bharani) the nakshatra was taken to start 1.5 days before sunrise, which moved that day's Varjyam, Amrit Kalam, Nakshatra Tyajyam and Siddhi-yoga start by hours.
- **Temporal friendship for planets in the same sign** (#106) is now temporary enemy (classical rule: only houses 2, 3, 4, 10, 11, 12 are temporary friends). The composite friendship of conjunct planets drops one step accordingly in the Kundali tables and the PDF.
- **Ephemeris path** (#106) is pinned in `ayanamsa.py`, so the panchang, festival and muhurta modules use the Swiss Ephemeris files whatever the import order (previously scripts and some tests fell back to Moshier, 1 to 3 seconds off). Production output is unchanged.
- **Lunar month, samvat years and Vedic Ritu on the daily panchang now match DrikPanchang.** The Amanta / Purnimanta month is the true new-moon-to-new-moon month (it was inferred from the Sun's sign and was a month ahead for roughly half of every lunation), Adhika months are flagged, the Vikram and Shaka years turn over at Chaitra Shukla Pratipada, the Gujarati year at Kartika Shukla Pratipada, and Vedic Ritu follows the lunar month.
- **Rahu Vasa and Chandra Vasa tables** corrected (Rahu Vasa was wrong on five weekdays, Chandra Vasa on seven signs).
- **Ganda Mula and Ravi Yoga** now start when the qualifying nakshatra begins, even mid-day, and stop at the next sunrise. Before, only the nakshatra running at sunrise was checked, so a window starting later in the day was missed. `yogas_extra.ganda_mula` gains a `start` field.
- **Moonrise and moonset** use DrikPanchang's convention (centre of the disc, no refraction, about 4 minutes from the old values) and belong to the sunrise-to-sunrise day; a day without one returns `null` and shows "-".
- **Pratah / Sayahna Sandhya and Godhuli** follow the night length (3 night ghatis and 1 night ghati) instead of a fixed 60 and 24 minutes, with Godhuli's seasonal start.
- All of the above are pinned to 23 DrikPanchang day pages for New Delhi, at least one per month of 2026 (`tests/test_drik_delhi_2026.py`).

### Changed

- **Auspicious Time Heatmap: grouped timeline and exclusion-based Good Time** (#92). The Detailed Timeline is now split into five headed groups: Panchangam & Lagna (Lagna plus the full Tithi, Nakshatra, Yoga and Karana sequences), Auspicious Windows, Inauspicious Windows, Tyajyam Avoidables and Special Avoidables. The adverse Amritadi yogams (Marana, Prabalarishta) form the "Yoga Tyajyam" row. **Favourable timings** is now computed by exclusion only: Good Time = the whole day (sunrise to next sunrise) minus the Inauspicious Windows, Tyajyam Avoidables and Special Avoidables, worked on the exact window timestamps with overlapping exclusions merged. Continuous windows of 30 minutes or more are cut where the rising Lagna or the Nakshatra changes, each row names its Lagna and Nakshatra, and rows are ranked by their favourable indicators (sampled every 5 minutes), which are listed under the row. Malefic Hora and Unfavourable Gowri count as Inauspicious Windows, so the list is much stricter than before and many days have no Good Time span. The 5-minute strip and its grading rules are unchanged. The Muhurta page's favourable timings use the same list.
- **Home page shows today first.** Sun & Moon, the five limbs, auspicious and inauspicious timings and Rashi & Nakshatra now come before the Lagna Kundali chart and its planet table, so a first-time visitor sees today's panchang without scrolling past a birth chart.
- **"On this page" jump strip on the Panchang page.** A sticky row of chips under the top bar scrolls to any section; it lists only the sections the day and location actually have. Translated in all 15 languages.
- **Vimshottari Dasha rebuilt as a five-level viewer** (#107). The single
  drill-down table became three linked parts: a Mahadasha list (sidebar when
  there is room, horizontal selector on narrow screens), a "Current Dasha
  Position" strip of five cards (Mahadasha to Prana) for an "As on" reference
  date, and an expandable hierarchy with From / To / Duration / Benefit
  Bhavas / Status (Completed, Running, Current, Next, Upcoming). The running
  branch opens automatically and rows you open stay open while you switch
  Mahadashas. Benefit Bhavas now come from the chart engine
  (`dasha_benefit_houses` in the `/api/calculate` response) instead of being
  derived in the UI. Dates are shown as DD/MM/YYYY in the chart's timezone;
  Sukshma and Prana rows add the clock time. All labels, statuses and
  duration units are translated in the 15 locales, and status is conveyed by
  text and icon as well as colour. The "Age at Start" column and the
  nakshatra lord shown beside each Mahadasha lord were dropped.

- **Dasha viewer follow-up** (#107). The five levels are labelled Maha,
  Bhukti, Antar, Sukshma and Prana in English and Tamil (other languages keep
  their existing names). The planet symbol icons are gone; each dasha lord is
  followed by the lord of the Nakshatra it occupies in the chart, as in
  "Rahu (Moon)". The hierarchy has an "Age at Start" column again ("-" for
  sub-periods of the first Mahadasha that began before birth). With seven
  columns the table needs about 900px, so narrower layouts use the stacked
  rows.

- **Kundali tables made easier to read and to use without a mouse** (#107
  follow-up). Graha Positions, Jaimini Karakas and Ashtakavarga share the
  Dasha viewer's plain column headers (no forced uppercase or letter
  spacing, which hurt Indic, CJK and RTL scripts), carry captions and
  row / column headers for screen readers, and keep their first column
  pinned while the rest scrolls sideways. Each planet name in Graha
  Positions is now a real button, so the detail dialog opens from the
  keyboard.

- **Site-wide readability and right-to-left pass.** Small labels no longer
  use forced uppercase and letter spacing in Hindi, Nepali, Tamil, Bengali,
  Chinese, Japanese, Arabic, Persian and Hebrew (it broke Arabic joins and
  Indic conjuncts) and are a step larger there. The Hora, Gowri, Nalla Neram,
  aspect and saved-chart tables use the plain column headers with proper
  row / column headers. Remaining left / right-only spacing, borders and
  alignment were switched to logical properties so they mirror in RTL. City
  search results and the planet rows in the aspects table can be reached and
  chosen from the keyboard, and the city field is tied to its label.
  `PanchangPage.tsx` lost four self-contained sections to their own
  components (Sun and Moon, the five limbs, Calendars, Tamil calendar).
- The Chinese names for dasha levels 4 and 5 now continue the site's own
  scheme (大运, 子运, 孙运, 曾孙运, 玄孙运).

- **Auspicious Time Heatmap: 5-minute blocks, more categories, favourable
  timings per Lagna** (#92 follow-up). Slots shrank from 15 to 5 minutes so
  short favourable spans are no longer swallowed by a neighbouring block. New
  rows and rules: the running Nakshatra, Tithi, Karana and Yoga tilt clean
  slots by their classical quality (Mixed limbs stay silent), Amritadi Yogam
  lifts (Amrita, Siddha) or weighs down (Marana) and Prabalarishta caps at
  Inauspicious, Dosha Tyajyam (eclipses, Guru / Sukra Asthamanam) blocks,
  Tamil-month avoidables cap at Inauspicious, and every Tyajyam, Hora and
  Gowri row now names the Nakshatra / Tithi / Karana / Lagna / planet it
  comes from. The single "best window" became a **Favourable timings** list:
  every span of 30 minutes or more graded Favourable or better, split by
  rising Lagna (tap a row to jump the timeline there). The same list appears
  on each Muhurta result card (first card auto-loads, others on demand) so a
  found muhurta can be checked against the day's favourable spans.
- **Auspicious Time Heatmap rebuilt as a rule-based planner** (#92). Blocking
  periods now override favourable yogas instead of being averaged against
  them: a 15-minute slot inside Rahu Kalam, Yamagandam, Gulika, Durmuhurtam or
  Varjyam / Nakshatra Tyajyam is always *Highly Inauspicious* (dark red), a
  slot inside Bhadra or another Tyajyam portion is capped at *Inauspicious*
  (orange), and only clean slots are graded Neutral / Auspicious / Highly
  Auspicious from the positive windows and the running Hora. Each slot now
  carries the active Udaya Lagna. The card gained an hour axis, a five-tier
  legend with per-tier durations and percentages, a detailed Gantt timeline
  (Lagna row plus one row per window type including benefic and malefic
  Hora), a slot-by-slot table with favourable / unfavourable events, result
  and recommendation, and the best window of the day with its Lagna. The
  night strip now ends at the real next sunrise (`sun_moon.next_sunrise`).
- **Date pickers reach 10 years ahead.** The year dropdown on the Transits,
  Panchang and Muhurta date fields stopped at next year; it now offers the
  current year plus ten (`FUTURE_YEARS` in `ui/date-picker.tsx`, raise it to
  go further; the ephemeris covers up to 2399). The Kundali birth-date field
  still caps at next year.

### Added

- **"Now" shortcut on the Kundali form.** A small button beside "Date of
  Birth" fills in the current date and time at once and, when the browser
  allows it, the visitor's own position via reverse geocoding. Handy for
  horary / prashna charts and for checking the sky right now.

- **Accounts, saved charts and Premium.** Optional sign-in with Google or
  email + password (`backend/accounts/`, SQLite via stdlib `sqlite3`, scrypt
  password hashes, HttpOnly `vp_session` cookie). Signed-in users save birth
  details from the Kundali page and reopen them from the new `/account` page
  (10 charts free, 200 on Premium). **Premium** is a Stripe subscription
  (monthly or yearly) that removes AdSense and raises the chart limit; the
  Stripe webhook is the only writer of Premium status and billing is managed
  through the Stripe customer portal. Password reset by email (Resend), account
  deletion that also cancels the subscription, per-IP rate limits. The local
  SQLite file stays the only database the API reads; `panchanga-backup.timer`
  mirrors it row by row into Cloudflare D1 every 15 minutes
  (`python -m accounts.backup sync | status | restore`) so a lost server
  costs at most 15 minutes of account data. The whole feature is a flag: with `SESSION_SECRET` unset the
  site behaves exactly as before. New endpoints `GET /api/auth/config`,
  `/api/auth/*`, `/api/charts`, `/api/billing/*`; 84 new UI strings in all
  15 locales; `backend/tests/test_accounts.py` (32 tests, Stripe / Google /
  Resend stubbed, D1 faked). `infra/setup-vps.sh` now seeds `backend/.env.local` once
  with a generated `SESSION_SECRET`, creates `backend/data/` and installs the
  backup timer. Design notes in `plan/accounts-subscriptions.md`.

- **Hindu festivals page** (`/festivals`) computed from the ephemeris for the
  visitor's own city, in all 15 languages. A new `backend/festivals.py` engine
  and `GET /api/festivals?year&latitude&longitude` return ~125 festivals, vrats,
  the 26 Ekadashis, 12 Sankrantis, solar / lunar eclipses and every Pitru Paksha
  Shraddha tithi for any year 1900-2100, each with its local sunrise / sunset,
  tithi or nakshatra span, puja window (pradosh, nishita, aparahna, moonrise,
  ...), parana and exact sankranti / eclipse instant. Special periods (Adhika
  Masa, Chaturmas, Pitru Paksha, both Navratris, Durga Puja) sit at the top
  with a day counter. Major festivals (Holi, Diwali, Durga Puja, Kali Puja,
  Chhath, Rama Navami, Janmashtami, ...) render as themed hero cards. Festival
  names are localized in every locale (`fest_<id>` keys). The page reuses the
  location chosen on the panchang page. Pinned against the DrikPanchang New
  Delhi calendar for 2026-2027 (304 entries, `backend/tests/test_festivals.py`).

### Changed

- **"No signup / no login required" wording removed** from `index.html`
  meta descriptions and JSON-LD, `public/index.md` and `public/llms.txt`;
  they now say the calculators are free and an optional account saves charts.
  `/account` is disallowed in `robots.txt` and marked noindex.
- **Privacy Policy and Terms of Use rewritten** (dated October 2026) to
  cover account data, the session cookie, Stripe payments, the D1 replica,
  refunds and cancellation, saved-chart limits and the age requirement.
- **AdSense loader is gated on auth state:** it waits for the session check
  and is never injected for Premium users or on `/account`.
- **Nginx request logging** (`infra/setup-vps.sh`): every request for the
  vhost, including static assets and the direct-IP `444` catch-all, is logged
  as JSON (`security` log format) to `/var/log/nginx/vedicpanchanga/access.log`
  with client and edge IP, `CF-Ray`, request ID (forwarded upstream as
  `X-Request-ID`), timings, upstream status, TLS details and an
  `api_key_present` flag. Retained 365 days via logrotate. Vhost errors move to
  `/var/log/nginx/vedicpanchanga/error.log`.

### Removed

- Dead code: three unused locale keys in all 15 languages (`jyotisha`,
  `language`, `festivals_ongoing`), three unused CSS classes, five unused
  backend definitions and the unused `birth_dt_utc` argument of
  `compute_antardashas`.

### Fixed

- Phone layout: the home page no longer scrolls sideways (the heatmap Day / Night toggle now wraps), and the Kundali page no longer scrolls sideways by a full screen (a screen-reader-only label in the Mahadasha strip escaped its scroll box).
- **First Mahadasha sub-periods ended hours early.** Its Antardashas were
  anchored on birth plus a balance rounded to three decimals, so they (and
  every Pratyantar, Sukshma and Prana under them) ran up to about 4 hours
  ahead of the Mahadasha boundary. They are now anchored on the exact end.
- **Clock times and time ranges read correctly in Arabic, Persian and
  Hebrew.** A range such as 06:50 AM - 07:44 AM was reordered by the browser
  into "AM - 07:44 AM 06:50"; each time is now kept intact.
- **Dasha period boundaries no longer shift with the browser's timezone.**
  The backend sends dasha timestamps as UTC without an offset and the UI
  parsed them as browser-local time, moving every boundary by the viewer's
  UTC offset (#107).
- **Tarabalam** no longer lists the native's own (Janma) nakshatra as good.
  Only Sampat, Kshema, Sadhaka, Mitra and Ati Mitra count, which yields the
  same 15 nakshatras DrikPanchang shows (users had reported the Chandrabalam /
  Tarabalam lists as wrong).
- **Chandrabalam / Tarabalam per segment**: `/api/get-panchang` now returns
  `segments` with one list per nakshatra and per Moon-sign span of the day and
  its end time ("upto 07:53 PM", then "until next sunrise"), matching
  DrikPanchang instead of a single sunrise-only list. The legacy `good_rashis`
  / `good_nakshatras` fields still mirror the sunrise segment. Pinned against
  DrikPanchang New Delhi 17-19 Sep 2026 in `backend/tests/test_balam.py`.
- **Muhurta scorer**: Chandrabalam is judged on the Moon sign during the chosen
  window rather than at sunrise, Janma tara scores as inauspicious instead of
  "mixed", the window picker weighs the native's Tarabalam / Chandrabalam, and
  the reasons name the tara ("Sampat tara") and the house ("Moon in house 8
  from native's rashi (Chandrashtama)").
- **Tamil PDF chart labels** (#86): Moon and Saturn were both abbreviated to
  the bare letter "ச" in the printed charts, so a Tamil report could not tell
  them apart. The PDF now uses the same chart abbreviations as the web UI
  (சந், குரு, சுக், சனி), and a test guards every PDF locale against two
  bodies sharing a label.
- **Dur Muhurtam windows** (#97): the weekday table was missing the second
  Thursday window (12th muhurta) and the second Friday window (9th muhurta),
  and Tuesday's night Dur Muhurtam (7th muhurta of the night, roughly 23:00
  to midnight) was not computed at all. Each entry now carries
  `period: "day" | "night"`, the night window is counted from sunset to the
  real next sunrise, and the panchang page labels it "Night Dur Muhurtam".
  On Wednesday the Abhijit card now explains why it is empty (the 8th muhurta
  is Dur Muhurtam) instead of showing a bare "-". All seven weekdays plus the
  Tuesday night window are pinned to DrikPanchang New Delhi for 14 days in
  Feb / Jun / Oct 2026 in `backend/tests/test_dur_muhurtam.py`, including the
  invariant that no Dur Muhurtam ever coincides with Abhijit or Vijaya.

## [1.2.0] - 2026-09-17

### Added

- **Optional API-key auth** (`backend/auth.py`): set `API_KEYS` to require
  `Authorization: Bearer <key>` or `X-API-Key` from third-party clients while
  the site's own origin stays keyless (`AUTH_EXEMPT_ORIGINS`). `/api/` and
  `/api/health` remain open for monitoring. Secrets live in `backend/.env.local`,
  which the deploy script never rewrites.
- **Special planetary placements** (`backend/placements.py`): exaltation,
  debilitation, own sign, moolatrikona, vargottama, digbala, combustion,
  Pushkara Bhaga / Navamsa, Neecha Bhanga, Parivartana, Mrityu Bhaga, Gandanta
  and Graha Yuddha, surfaced in the planets table and a tappable
  `PlanetDetailModal` with guide copy (`PlanetGuide`).
- **Muhurta vetoes**: Guru / Shukra asta, Chaturmas, Kharmas and Adhika masa
  blackouts, cross-checked against DrikPanchang 2026 dates. Dur Muhurtam
  windows per weekday, including the Wednesday Abhijit suppression.
- **Panchang page**: auspiciousness heat strip for the day
  (`AuspiciousHeatmap`), Tyajyam section, info tooltips.
- **Frequency Generator** page (`/frequency`): Solfeggio, chakra, Navagraha
  and noise presets.
- **Learn section**: seven long-form articles under `/learn/*` (Kundali,
  nine planets, Panchang, Dasha, Nakshatras, Rashi, divisional charts) with a
  shared `ArticleLayout`.
- **AI-crawler discovery**: `llms.txt`, `index.md` and
  `.well-known/api-catalog` in `frontend/public/`.
- **i18n guardrail**: `npm run i18n:check` enforces locale key parity and
  rejects bare Latin words in the ten non-Latin locales; wired into
  `make check` and CI.
- **Observability**: reproducible Prometheus + Node Exporter + Blackbox +
  Grafana stack under `infra/grafana/`, all bound to localhost and provisioned
  from version-controlled config.
- **Workflow**: `keep-issues-open.yml` reopens issues that a PR merge
  auto-closes, so reporters verify fixes before closure.
- `CHANGELOG.md` (this file).

### Changed

- **Tests run in-process.** API tests use FastAPI's `TestClient` by default,
  so the whole suite (306 tests) runs in about 5 seconds with nothing skipped.
  Set `BACKEND_URL` to point the same tests at a live server. Previously the
  80 HTTP tests skipped unless a server happened to be running.
- `test_iteration3.py` and `test_iteration4_vargas.py` renamed to
  `test_ayanamsa.py` and `test_vargas.py`; duplicated regression tests folded
  into `test_vedic_api.py`; per-test `timeout=` and `sys.path` hacks removed.
- **Panchang page split**: the auspicious / inauspicious timing sections and
  the `TransitList`, `KeyValueGrid`, `TimeCard` and `LimbCol` helpers moved
  into `frontend/src/components/panchang/`. The page shrinks from 1358 to
  about 1060 lines with no behaviour change.
- Em dashes in code comments and docstrings replaced with hyphens, matching
  the repo style rule.
- READMEs (root, backend, frontend, tests) rewritten to match the code:
  Makefile-first workflow, complete API table (`/api/health`, `/api/transits`,
  `/api/suggest-lang`, `/api/geo-ip`), correct CORS default, localhost-only
  monitoring posture, 13 muhurta purposes, 15 PDF locales, Vite 8.
- Deploy scripts consolidated: `setup-cron.sh`, `setup-monitoring.sh` and
  `update-deploy.sh` replaced by `auto-update-cron.sh` and
  `infra/grafana/install.sh`; the firewall step now removes any public allow
  on the monitoring ports.
- `AGENTS.md` retired; `CLAUDE.md` and the code comments that pointed at it
  now reference `CONTRIBUTING.md`, the READMEs and module docstrings.

### Fixed

- `test_muhurta_purposes_list` asserted 12 purposes while the API returns 13,
  a latent failure hidden by the skipped HTTP tests.
- `WesternChart`: `new Array(n).fill()` replaced with `Array.from`, clearing
  the last oxlint warning.

### Removed

- `backend/tests/compare_drik.py`, a manual DrikPanchang comparison script
  that pytest never collected and nothing referenced.

## [1.1.0] - 2026-05-17

### Added

- **Live mode on the Panchang page.** Panchang data and the lagna kundali
  re-fetch every 60 seconds and the chart re-anchors to the current time, so
  it progresses through the houses while the page is open.
- Inline live clock (HH:MM:SS) in the panchang location's timezone, a
  pulsing "Live" indicator using the `--success` token, and `localStorage`
  persistence of the toggle (`jk_panchang_live`).
- Concurrent-fetch guard so a slow network cannot stack overlapping refreshes.
- `live_mode`, `live_mode_hint` and `live_badge` strings in all 15 locales.
- `nowTimeWithSecondsInTz(tz)` helper in `frontend/src/lib/format.ts`.

[Unreleased]: https://github.com/bidyashish/vedicpanchanga.com/compare/v1.2.0...HEAD
[1.2.0]: https://github.com/bidyashish/vedicpanchanga.com/compare/v1.1.0...v1.2.0
[1.1.0]: https://github.com/bidyashish/vedicpanchanga.com/releases/tag/v1.1.0

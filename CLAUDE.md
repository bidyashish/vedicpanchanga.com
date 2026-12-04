# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

1. Ask, don't assume. If something is unclear, ask before writing a single line. Never make silent assumptions about intent, architecture, or requirements. When running unattended, pick the most reasonable interpretation, proceed, and record the assumption rather than blocking.

2. Implement the simplest solution for simple problems, better solutions for harder problems. Do not over-engineer or add flexibility that isn't needed yet. 

3. Don't touch unrelated code but please do surface bad code or design smells you discover with me so we can address them as a separate issue.

4. Flag uncertainty explicitly. If you're unsure about something, see point 1 above. If it makes sense to do so, conduct a small, localised and low-risk experiment and bring the hypothesis and results to me to discuss. Confidence without certainty causes more damage than admitting a gap.

5. I'm always open to ideas on better ways to do things. Please don't hesitate to suggest a better way, or one that has long lasting impact over a tactical change. (as a few examples)

## Primary reference

`CONTRIBUTING.md` (root) is the onboarding doc - file-location conventions, where new code goes, hot-spot list. Read it first and cross-reference it when adding any non-trivial module so the layout stays consistent. `README.md` and the per-folder READMEs (`backend/`, `frontend/`, `infra/`, `backend/tests/`) cover setup, deployment, security posture and the API surface. `CHANGELOG.md` records what shipped in each release. The notes below focus on commands, current architecture reality, and gotchas - they do **not** repeat what's in those files.

## Tooling (use this, not the individual commands below)

A root `Makefile` bundles every workflow. Prefer these targets over remembering tool flags - they mirror CI exactly:

```bash
make help          # list every target
make install       # first-time: venv + npm ci + pre-commit install
make dev           # backend (:8001) + frontend (:3121) together
make check         # ruff + ruff format --check + tsc + oxlint + oxfmt --check (CI mirror)
make format        # ruff format + oxfmt (auto-fix)
make pre-commit    # format then check - run before every commit
make test          # pytest (CI doesn't run tests, but the suite is fast)
make ci            # check + test
make clean         # caches and dist/
```

`make pre-commit` is the safe path. CI runs only the `--check` modes; if format-check fails on CI it means you skipped `make format` (or `make pre-commit`) locally. Pre-commit hooks (see `.pre-commit-config.yaml`) catch the same thing on `git commit` once `make install-hooks` has been run.

**Note**: All calculations are stateless. The only persistent state is the optional SQLite accounts database in `backend/accounts/` (users, saved charts, Premium), which is dormant until `SESSION_SECRET` is set. The frontend is **Vite + React 19 + TypeScript** (not CRA, not Next.js). Backend entry is `server:app` (`backend/server.py`).

## Commands

### Backend (FastAPI, Python 3, port 8001)
```bash
cd backend
python3 -m venv venv && source venv/bin/activate
pip install -r requirements.txt
uvicorn server:app --host 127.0.0.1 --port 8001   # dev run
ruff check .                                      # lint
ruff check . --fix                                # lint + auto-fix
ruff format .                                     # format - write
ruff format --check .                             # format check (CI)
```
- Reads `CORS_ORIGINS` from `backend/.env` (untracked; `make install` seeds it from `backend/.env.example`, and the code falls back to vedicpanchanga.com + localhost:3121 when absent). `backend/.env.local` (gitignored, loaded on top with override) is where server-side secrets go - `setup-vps.sh` seeds it once with a generated `SESSION_SECRET` and never rewrites it, while `.env` is rewritten on every deploy.
- Accounts (`backend/accounts/`) are opt-in: `SESSION_SECRET` unset = `/api/auth/config` says `enabled: false`, the SPA hides sign-in, nothing is written. For local dev put `SESSION_SECRET=dev` in `backend/.env.local`; the SQLite file appears at `backend/data/app.db` (gitignored). Google / Resend / Stripe / D1 are each independently optional - see the `accounts/__init__.py` docstring and `.env.example`.
- Optional third-party API-key auth lives in `auth.py`: `API_KEYS` (comma-separated, unset = open API) + `AUTH_EXEMPT_ORIGINS` (own-site origins that stay keyless, defaults to vedicpanchanga.com + localhost dev), both read per-request. Clients send `Authorization: Bearer <key>` or `X-API-Key: <key>`; browser apps also need their origin in `CORS_ORIGINS`. `/api/` and `/api/health` stay open for monitoring. See the `auth.py` module docstring.
- Swiss Ephemeris data files live in `backend/ephe/` (`*.se1`). Calculations silently fail without them; never delete or move this directory.
- Must bind to `127.0.0.1` only in production. Never expose 8001 publicly (see `infra/README.md`).
- The CPU-bound endpoints (`/calculate`, `/get-panchang`, `/find-muhurta`) are plain `def` handlers so FastAPI runs them in its threadpool - keeps the event loop responsive under concurrent load.

### Frontend (Vite + React 19 + TypeScript, port 3121)
```bash
cd frontend
npm install          # no --legacy-peer-deps needed any more
npm run dev          # Vite dev server, port 3121 (see vite.config.ts)
npm run build        # tsc --noEmit && vite build && prerender → dist/
npm run preview      # preview the built bundle
npm run lint         # oxlint (Rust-based linter from oxc-project)
npm run format       # oxfmt - write
npm run format:check # oxfmt --check (CI-friendly, exits non-zero on diff)
npx tsc --noEmit     # type-check only (was previously aliased as `npm run lint`)
```
- Backend URL comes from `VITE_BACKEND_URL` in `frontend/.env` (defaults empty → same-origin `/api` in prod). Vite requires the `VITE_` prefix - the old `REACT_APP_*` names are gone.
- AdSense: the loader lives in `src/lib/adsense.ts` (lazy-injected post-mount on monetized routes, not `/privacy` or `/terms`). `index.html` only has the `<meta name="google-adsense-account">` tag. There are exactly two fixed display units, rendered by `components/common/AdSlot.tsx`: mid-page on `/` (`VITE_ADSENSE_SLOT_IN_CONTENT`) and above the footer of every monetized page (`VITE_ADSENSE_SLOT_FOOTER`); a unit renders only when its slot id is set and never for Premium users. Do not add more units without asking - the owner wants few, unobtrusive ads. Vignettes / anchors are turned off in the AdSense dashboard, not in code.
- Path alias `@/*` → `src/*` is set in both `vite.config.ts` and `tsconfig.json`. Keep them in sync.

### Tests
```bash
cd backend && source venv/bin/activate
pytest tests/ -v                                  # all backend tests (API tests run in-process)
pytest tests/test_muhurta.py -v                   # single suite
pytest tests/test_vargas.py::TestD30Trimshamsha  # single class
```
- The pytest suites live in `backend/tests/`. HTTP tests use FastAPI's in-process `TestClient` by default; set `BACKEND_URL` to run them against a live server.
- Kelowna panchang reference-data tests are regression anchors - do not change expected values without explicit approval.
- There is no frontend test runner configured right now (Jest was part of the removed CRA setup). Add Vitest when you need one.

## Architecture essentials

### Request flow
Browser → `http://localhost:3121` (Vite dev server / Nginx-served static build in prod) → `fetch` → `${VITE_BACKEND_URL}/api/*` (FastAPI). Routes are mounted under `/api` (not `/api/v1`). Endpoints: `POST /api/calculate`, `GET /api/get-panchang`, `GET /api/ayanamsa-options`, `GET /api/muhurta-purposes`, `POST /api/find-muhurta`, `GET /api/festivals`, `GET /api/month-calendar`. Source: `backend/server.py`. In production the nginx `location /api/ { proxy_pass http://127.0.0.1:8001/api/; }` block keeps everything same-origin.

### Backend module boundaries
- `server.py` - FastAPI app, request/response models, CORS. Thin layer that delegates math to the modules below.
- `calculator.py` - full kundali (`compute_chart`): planetary positions, houses, dashas, ashtakavarga, plus the new sub-period / Jaimini / friendship / Kalsarpa fields described below.
- `advanced_panchang.py` - detailed panchang (tithi, nakshatra, yoga, karana with full daily *_sequence lists, sunrise/sunset, samvats, ritu, ayana, muhūrta windows, udaya lagna, chandrabalam, tarabalam, calendars).
- Chandrabalam / Tarabalam live here too (`_chandrabalam` / `_tarabalam`, helpers `chandra_house` / `tara_position`). Good taras are `GOOD_TARA_POSITIONS = {2, 4, 6, 8, 9}` - Janma is **not** good - and good Chandra houses are `{1, 3, 6, 7, 10, 11}`. Both return `segments` (one list per nakshatra / Moon-sign span of the day, with `ends_at`) plus the legacy `good_*` mirror of the first segment. Pinned to DrikPanchang New Delhi 17-19 Sep 2026 in `tests/test_balam.py`; `muhurta._moonsign_at` resolves the Moon sign for the chosen window - never score a window on the sunrise Moon sign.
- `panchang_extras.py` - verified extra-yoga detectors layered on top of `advanced_panchang`: Ganda Mūla window + Ravi Yoga window. (Other classical sections like Mantri Mandala / Agnivāsa / Śivavāsa are intentionally omitted - see file docstring.)
- `gowri_panchang.py` - Tamil/Telugu Gowri Panchangam (Nalla Neram). Splits sunrise→sunset and sunset→next-sunrise into 8 segments each, labels them via the 8-name cycle (Soram, Uthi, Visham, Amridha, Rogam, Labam, Dhanam, Sugam) plus an auspicious tag. Per-weekday starting Gowri lives in `GOWRI_DAY_START` / `GOWRI_NIGHT_START` - change those tables if your regional source disagrees. Exposed via `panchang["gowri_panchang"] = {day, night}` and rendered behind the **Telugu** tab on `/panchang`.
- `hora.py` - Planetary Hora hours. 12 day-horas (sunrise→sunset / 12) + 12 night-horas (sunset→next-sunrise / 12). Cycles forward through `HORA_CYCLE = [Sun, Venus, Mercury, Moon, Saturn, Jupiter, Mars]` starting from the day-lord; the night seamlessly continues the same cycle (12 mod 7 = 5 positions later). Auspicious = {Jupiter, Venus, Mercury, Moon}. Exposed via `panchang["hora"] = {day, night}` and rendered on `/panchang` for **both** style tabs (Hora is universal across traditions).
- `tyajyam.py` - Tyajyam (inauspicious time periods). Ten calculation types, all wired into `panchang["tyajyam"]` from `advanced_panchang.py`: Nakshatra Tyajyam (ratio-based offset within nakshatra span, lasting 4 ghatikas = span / 15; it is the same window as the panchang's Varjyam, whose tables are pinned to DrikPanchang in `tests/test_varjyam.py`, and `test_nakshatra_tyajyam_equals_varjyam` keeps the two in step), Tithi Tyajyam (ratio-based offset within tithi span, 96 min fixed - the span must be the TRUE tithi span, not clipped to next sunrise; see test_tithi_tyajyam_uses_true_tithi_span), Vara Tyajyam (nazhigai offset from sunrise, 90 min fixed), Amritadi Yogam (weekday + nakshatra lookup yielding Siddha/Amrita/Marana/Prabalarishta - the table is pinned cell-by-cell by test_amritadi_table_matches_source after a transcription bug shifted 19 rows), Lagna Tyajyam, Karana Tyajyam, Gowri Tyajyam, Dosha Tyajyam (eclipses + Guru/Sukra Asthamanam), Tamil Month Avoidables, and Tithi-Lagna Tyajyam.
- `vargas.py` - 16 divisional charts (D1–D60). D30 uses special uneven-segment rules; touch with care.
- `ayanamsa.py` - ayanamsa selection (`AYANAMSA_OPTIONS`, default `lahiri`) plus `sidereal_context()`, the required wrapper for ALL sidereal swisseph math: it locks swisseph (sid mode is process-global, endpoints run in a threadpool) and pins the mode for the block. Never call `swe.set_sid_mode` directly.
- `muhurta.py` - auspicious-window scanner with purpose-based scoring (0–100 with explainable reasons).
- `dasha_extras.py` - Vimshottari Antardaśā (level 2) and Pratyantar (level 3) sub-period computations. `chart_data["dasha_antar"]` is each Mahadasha with its 9 nested antardashas.
- `jaimini.py` - Chara karakas (Atma..Dara) and Karakamsa / Swamsa chart construction. Returns `chart_data["karakas"]`, `["karakamsa"]`, `["swamsa"]`.
- `relationships.py` - natural / temporal / 5-fold composite friendship matrices for the 7 visible planets. Returns `chart_data["friendships"]`.
- `placements.py` - special planetary placements (exaltation, debilitation, own sign, moolatrikona, vargottama, digbala, combust) plus Pushkara Bhaga/Navamsa, Neecha Bhanga, Parivartana Yoga, Mrityu Bhaga, Gandanta, and Graha Yuddha. `compute_special_placements()` annotates the planets list in-place; single-planet checks run per planet, cross-planet checks (neecha bhanga, parivartana, graha yuddha) run as separate passes over the full list.
- `kalsarpa.py` - Kalsarpa Yoga detection (verdict + variant + direction). Returns `chart_data["kalsarpa"]`.
- `festivals.py` - Hindu festival engine behind `GET /api/festivals`: `compute_festivals(year, lat, lon, tz)` scans the year's lunar months (Purnimanta labelling, Adhika detection) and emits tithi / nakshatra / sankranti / eclipse / derived events with local timings plus `periods` (Adhika Masa, Chaturmas, Pitru Paksha, Navratris, Durga Puja). Rule table `FESTIVAL_NAMES_EN` is the id registry; the frontend localizes ids as `fest_<id>` in every locale. Pinned against DrikPanchang New Delhi 2026-2027 in `tests/test_festivals.py` (fixture `tests/fixtures/drikpanchang_festivals_delhi.json`) - do not change expected dates without re-checking Drik. A few rules (Holika Dahan / Raksha Bandhan Bhadra handling, Akshaya Tritiya margin) are fitted empirically to Drik; see the module docstring.
- `month_calendar.py` - month grid behind `GET /api/month-calendar` and the `/calendar` page: `compute_month_calendar(year, month, lat, lon, tz)` returns the Sunday-to-Saturday grid (adjacent-month days flagged `in_month: false`) with sunrise tithi / nakshatra, Tamil date, the day's festivals and observance `markers`. It does no astronomy of its own - it reuses the festival engine's cached `_sky` and day pickers. Pradosham, Sankatahara Chaturthi, monthly Shivaratri, Shashti and Krittikai are pinned to DrikPanchang New Delhi 2026 (`tests/test_month_calendar.py`, fixture `tests/fixtures/drikpanchang_vratas_delhi_2026.json`); Ashtami, Navami and Thiruvathirai use the sunrise rule and are not pinned.
- `mangal.py`, `sade_sati.py` - Mangal Dosha analysis and 120-year Saturn-from-Moon transit table; consumed by the PDF report only.
- `accounts/` - the only stateful subpackage. `db.py` (stdlib `sqlite3`, WAL, `PRAGMA user_version` migrations), `users.py` (scrypt hashes, `FREE_CHART_LIMIT=10` / `PREMIUM_CHART_LIMIT=200`, `premium_until`), `sessions.py` (`vp_session` PyJWT cookie, `require_user`), `google_auth.py`, `mailer.py` (Resend SDK), `ratelimit.py` (in-process, per worker), `routes_auth.py` (`/api/auth/*`), `routes_charts.py` (`/api/charts`), `billing.py` (Stripe Checkout / portal / webhook - the webhook is the **only** writer of Premium status and is exempt from `API_KEYS` in `auth.py`), `d1.py` + `backup.py` (`python -m accounts.backup sync | status | restore`: a 15-minute row-level mirror of the SQLite file into Cloudflare D1; the app never reads D1, it is only the off-box copy). Error `detail` values are snake_case codes mapped to `auth_error_*` i18n keys on the client. Tests in `tests/test_accounts.py` run against a temp DB with Stripe / Google / Resend stubbed and D1 faked by an in-memory SQLite.
- `constants.py`, `panchang_constants.py` - all magic numbers live here.

All astronomical math must go through `swisseph` (PySwissEph bindings). Never hardcode planetary positions.

### PDF report module (`backend/pdf/`)
- `pdf/report.py` - orchestrator. Builds page 1 (Traditional summary), then dispatches each detail page through a `_track()` helper that records the section's start page; finally appends the Index of Sections page (page numbers known by then). `_ReportPDF` subclass overrides fpdf2's `footer()` hook so every page gets `vedicpanchanga.com` + `Page N` while its font subset is still mutable.
- `pdf/core/` - rendering primitives: `text.py` (font registration for 8 Noto faces - Latin+Cyrillic, Devanagari, Tamil, Bengali, Arabic, Hebrew, SC, JP - plus script-aware draw_text), `layout.py` (page header / footer / section title bar + palette), `formatters.py` (date/dms/lat/lon helpers), `i18n/` (15-locale label dictionaries: en, hi, ta, bn, ne, zh, ja, es, de, pt, fr, ru, ar, fa, he; all numerals stay Latin 0-9 - `t_num` is a plain stringifier, do not reintroduce native-digit substitution, see #86), `chart.py` (North-Indian square chart), `sections.py` (page-1 components: basic-details box, dasha block, planets table, ashtakavarga). Re-exported from `pdf/core/__init__.py` so pages can use a single `from ..core import …` line.
- `pdf/pages/` - one module per detail page: `detail_pages.py` (planet long table, mahadasha long table, planet × varga matrix), `dasha_detail_pages.py` (Antardaśā grid + paginated Pratyantar), `varga_pages.py` (D1–D60 charts), `jaimini_page.py` (Karakamsa/Swamsa + Karakas table), `relations_page.py` (friendship matrices + Kalsarpa), `sade_sati_page.py` (Sade Sati transits + Mangal Dosha), `toc_page.py` (Index of Sections).
- `pdf/fonts/` - bundled Noto Sans + Noto Sans Devanagari TTFs.

### Frontend structure
- `src/main.tsx` - app bootstrap (Strict Mode + `I18nProvider`).
- `src/App.tsx` - shell: `TopBar`, **path-routed view switcher** (`/` = panchang, `/kundali`, `/muhurta`, `/transits`, `/festivals`, `/calendar`, `/frequency`, `/account`, `/learn/*`, `/privacy`, `/terms`), shared location state, `Footer`. Old hash URLs (`/#panchang`) are migrated to clean paths on first load. Per-route SEO (title / description / canonical / og:tags) is applied by `lib/seo.applySeo` whenever the view changes (`/account` is noindex). Single-column layout; there is no sidebar or ad rail (the footer `AdSlot` sits at the end of `<main>`). The AdSense loader is skipped until `useAuth()` has resolved and only runs for non-Premium visitors.
- `src/auth/` - `AuthProvider` / `useAuth()` (fetches `/api/auth/config` + `/api/auth/me` on boot; exposes `user`, `isPremium`, `status`, `refresh`, `openAuthModal(mode, reasonKey)`, `authErrorKey`), `savedCharts.ts` (saved chart <-> BirthForm mapping). `src/lib/googleIdentity.ts` lazy-loads the Google Identity Services script only when the modal opens.
- `src/components/account/` - `AuthModal` (Google button + email/password + forgot/reset), `AccountMenu` (TopBar avatar / sign-in button), `SavedChartList`. `src/pages/AccountPage.tsx` handles `?checkout=success|cancel` and `?reset=<token>` query params.
- `src/pages/` - `KundaliPage.tsx` (also "Save chart" / open saved charts when signed in), `PanchangPage.tsx`, `MuhurtaPage.tsx`, `TransitsPage.tsx`, `FestivalsPage.tsx` (calls `GET /api/festivals` for the shared location + chosen year; periods strip, "Next up", themed hero cards from `lib/festivalThemes.ts`, exact local timings; festival names come from `fest_<id>` locale keys), `CalendarPage.tsx` (the `/calendar` daily + monthly calendar: one `GET /api/month-calendar` per month plus `fetchPanchang` for the selected day; reads `?date=`), `FrequencyPage.tsx`, `AccountPage.tsx`, `PrivacyPage.tsx`, `TermsPage.tsx`, plus `articles/` (the seven `/learn/*` pages sharing `ArticleLayout.tsx`). Each page owns its own form state and API calls.
- `src/components/common/` - `CitySearch`, `LanguageSwitcher`, `MandalaLoader`, `MandalaMark`, `ShareLinkButton`, `ThemeToggle`.
- `src/components/shell/` - `TopBar`, `Footer`, `NotificationBanner`.
- `src/components/kundali/` - `BirthForm`, `BirthHeader`, `ChartTabs`, `VedicChart` (North Indian), `SouthIndianChart`, `WesternChart`, `PlanetsTable` (columns: Body, Sign, Degree, Sign Lord, Nakshatra, Nak Lord, Pada, House, Dignity, Aspects, Status), `PlanetDetailModal` (tappable planet detail with placement badges), `DashaViewer` (five-level Vimshottari viewer: `DashaMahadashaList` + `DashaCurrentCards` + `DashaTree`, shared bits in `DashaParts`; period maths in `src/lib/dasha.ts`, Benefit Houses from `chart.dasha_benefit_houses`), `AshtakavargaTable`, `DrishtiPanel`, `JaiminiSection`, `OmGlyph`.
- `src/components/panchang/` - `Section`, `TimeBand`, `GowriPanchangam`, `HoraPanchangam`, `NallaNeram`, `SegmentTable`, plus the page sections split out of `PanchangPage` (`SunMoonSection`, `PanchangLimbsSection`, `CalendarsSection`, `TamilCalendarSection`) and `SectionNav` (sticky jump strip built from the rendered `Section` ids - every `Section` gets `id={testId}`). A `sr-only` element inside an `overflow-x-auto` box needs `relative` on that box or it widens the whole page. Data-table column headers use the `table-head` class (not `eyebrow*`); use logical Tailwind classes (`ms-`, `pe-`, `start-`, `text-start`, `border-s`) rather than left / right ones so RTL mirrors.
- `src/components/calendar/` - `MonthlyCalendar` (role=grid month view with roving tabindex and arrow / Page Up / Page Down keys), `DailyPanchangam` (day summary + timings, reuses `SunMoonSection` and `PanchangLimbsSection`), `CalendarSidebar` (month summary, symbol legend, calculation settings, Chandrabalam by birth sign), `markers.ts` (symbol + colour per marker, date helpers).
- `src/lib/api.ts` - typed `fetch` wrapper for every backend endpoint plus Nominatim geocode/reverse-geocode.
- `src/lib/format.ts`, `src/lib/planets.ts` - date/time formatters and planet→colour/long-name tables.
- `src/types/api.ts` - TypeScript shapes mirroring the backend response bodies.
- `src/i18n/` - `index.tsx` (LANGUAGES list, `I18nProvider`, `useI18n`, RTL `dir` dispatch for ar/fa/he), `astro.ts` (planet/sign/nakshatra dictionaries + native-digit tables), `locales/{en,hi,ta,bn,ne,zh,ja,es,de,pt,fr,ru,ar,fa,he}.ts`. Sets `document.documentElement.lang` and `dir` so script-aware CSS (Devanagari for hi/ne, see `index.css`) and RTL flow kick in automatically.

### Production topology
Cloudflare → Nginx (TLS, CSP, returns 444 for direct-IP) → static Vite build at `/apps/panchanga/frontend/dist/` (served by Nginx) + FastAPI on `127.0.0.1:8001`. Systemd unit `panchanga-backend` runs `uvicorn server:app` with 2 workers (see `infra/setup-vps.sh`). No `panchanga-frontend` service - Nginx serves the static build directly, with `/assets/` long-cached (`immutable`, 1y). `panchanga-backup.timer` runs `python -m accounts.backup sync` every 15 minutes and mirrors the SQLite rows into a Cloudflare D1 database (no-op until `CLOUDFLARE_ACCOUNT_ID` / `CLOUDFLARE_API_TOKEN` / `D1_DATABASE_ID` are set); D1 Time Travel keeps 30 days of history for point-in-time recovery.

## Style rules

- **No GitHub closing keywords in commits or PR descriptions.** Never write `fixes #N` / `closes #N` / `resolves #N` - reference issues as plain `(#N)` instead. Issues are closed manually after the reporter verifies the fix; the `keep-issues-open.yml` workflow reopens anything a PR merge auto-closes.
- **No em dashes (`—`)** anywhere in the codebase - not in UI text, i18n strings, SEO titles, meta descriptions, or new code. Use a plain hyphen (`-`) instead. Existing code comments are exempt but new ones should also use hyphens.
- **Every non-English locale must be native AND written for a native speaker.** This is the headline i18n rule and it is stronger than "use the right script":
  - **Native script everywhere.** `hi`/`ne` → Devanagari, `ta` → Tamil, `bn` → Bangla, `zh` → Chinese, `ja` → Japanese (kana/kanji), `ru` → Cyrillic, `ar` → Arabic, `fa` → Perso-Arabic, `he` → Hebrew. `es`/`de`/`pt`/`fr` use their own Latin orthography. No transliteration of UI text into Latin in any locale.
  - **No bare Latin terms left untranslated.** Astrology/technical terms (Rashi, Nakshatra, Mahadasha, Ashtakavarga, Hora, Panchang, Rahu Kala, Chandrabalam, Pushkara Bhaga, Neecha Bhanga, Graha Yuddha, ...) must be rendered in the target language - a native-script transliteration of a Sanskrit proper noun is fine; an English word sitting inside a CJK/RTL/Indic string is not. The text has to actually read naturally to a native speaker, not be a "Latin terms with native filler" half-translation.
  - **Acceptable Latin (keep minimal):** scientific catalog names in parens (Sirius/Vega/Perseus), unit symbols (`Hz`), well-known acronyms (`DNA`). Numeric values stay Latin digits 0-9 (see locale-digit rule).
  - **Watch cross-script contamination:** never leave one script's letters inside another script's word (e.g. an Arabic letter inside a Hebrew string). Validate RTL/Indic/CJK blocks are script-pure before finishing.
  - **Where it lives:** UI strings in `frontend/src/i18n/locales/{lang}.ts`; astronomical proper-noun names in `frontend/src/i18n/astro.ts`; varga (divisional-chart) names + subtitles in `frontend/src/lib/vargas.ts` (full per-locale `VargaDict` registry, native names for every script); backend PDF labels in `backend/pdf/core/i18n/locales/{lang}.py`.
  - **Automated guardrail:** `npm run i18n:check` (script at `frontend/scripts/check-i18n.mjs`, wired into `make check-frontend` and CI) enforces (1) key parity - every locale has exactly `en.ts`'s keys - and (2) native script - no bare Latin outside the allow-list in the 10 non-Latin locales. Run it before finishing any i18n change; if you add a UI string, add the key to `en.ts` first then translate it in all 15 locales or the check fails. Keep the script's allow-list in sync with this rule.

## Gotchas specific to this repo

- **Env var prefix is `VITE_`**, not `REACT_APP_`. Still baked in at build time - changing `VITE_BACKEND_URL` requires a rebuild, not just a restart.
- **Port 8000 is firewalled** (`infra/setup-vps.sh:157`) as a legacy block. If something tries to use it, switch to 8001.
- **Clean path routing** (no `#`). Routes: `/` (panchang), `/kundali`, `/muhurta`, `/transits`, `/festivals`, `/calendar`, `/frequency`, `/account` (noindex, `Disallow` in robots.txt, not in the sitemap), `/learn/{kundali,planets,panchang,dasha,nakshatras,rashi,vargas}`, `/privacy`, `/terms`. SPA fallback is in nginx (`try_files $uri $uri/ /index.html;`) and Vite dev server does it by default. There is no runtime SSR, but `npm run build` ends with `scripts/prerender.mjs`, which writes `dist/<route>.html` for every entry of `VIEW_PATH` in `App.tsx` (that route's head tags from `SEO_BY_VIEW` plus the server-rendered page; `/account` gets head tags only). nginx serves them via `try_files $uri $uri.html $uri/ /index.html`. The client still mounts with `createRoot` (it replaces the prerendered markup, it does not hydrate), and `applySeo()` keeps the head in sync on in-app navigation. Anything rendered during prerender must not touch browser globals outside effects - the script shims only `location`, `history`, `localStorage` and `document.documentElement`. A new route needs an entry in `VIEW_PATH` + `SEO_BY_VIEW` and gets prerendered automatically. The home page is prerendered with today's panchang for `DEFAULT_LOCATION` when a backend answers at `PRERENDER_BACKEND_URL` (default `http://127.0.0.1:8001`); the same JSON is embedded as `#prerender-panchang` and seeds `PanchangPage` (`lib/prerenderData.ts`) when the visit has no date / place of its own and the date still matches. `infra/auto-update-cron.sh` rebuilds the frontend when `dist/prerender-date.txt` is not today (India time). Without a backend the build still succeeds and the home page is an empty shell. The script sends `Origin: https://vedicpanchanga.com` so it passes `auth.py` when `API_KEYS` is set (`PRERENDER_ORIGIN` / `PRERENDER_API_KEY` override); a 401 here also ends in the empty shell, so read the build's `prerender:` warnings. Sitemap at `/sitemap.xml` lists every clean URL; add new routes there too.
- **Search landing pages are not in `VIEW_PATH`.** `/marriage-muhurat-<year>`, `/griha-pravesh-muhurat-<year>`, `/ekadashi-<year>` and `/festivals/<festival-id>-<year>` are parsed by `lib/landing.ts` (`parseLandingPath`, `landingPath`, `landingSeo`) and rendered by `pages/LandingPage.tsx` as the pseudo-view `"landing"` in `App.tsx`. They are computed for New Delhi (`LANDING_CITY`, where the marriage and Griha Pravesh rules are pinned to Drik). `scripts/prerender.mjs` builds them for this year and the next when a backend answers (about 20 backend calls, 16 of them muhurta scans; skipped with a warning otherwise), embeds the data as `#prerender-landing` and appends the URLs to `dist/sitemap.xml` - do not add them to `public/sitemap.xml` by hand. Other years load through the API at runtime. A festival gets a page when the engine marks it `major` and `fest_<id>` exists in `en.ts`; the generic `sankranti` / `purnima` / `amavasya` ids get none. They are reached by full page loads (plain `<a href>` in the Footer and on `/festivals`), and they show only the existing footer ad unit.
- **Every page has a URL per language.** English is at the root; the 13 other selectable languages (`URL_LANGS` in `src/i18n/paths.ts`) live under `/<lang>/...` (`/hi/`, `/ta/kundali`, `/he/festivals/diwali-2027`). `I18nProvider` owns the prefix: the URL language wins over the saved one (and is not saved), a saved non-English language rewrites an unprefixed URL with `replaceState`, and `setLang` rewrites the URL. Routing code must strip the prefix with `splitLangPath` before matching, and every internal link must be built with `useI18n().href(path)` (or `localHref(path)` outside React) - a raw `href="/kundali"` drops the visitor back to their saved language. Head tags come from `seoForView(view, lang)` in `App.tsx` and `landingSeo(route, lang)`: translated title / description (`seo_<view>_title` / `_desc` keys for the tool pages, the article and landing headings otherwise), a per-language canonical and `hreflang` alternates; pages do not call `applySeo` themselves except Privacy / Terms, which are English-only (`ENGLISH_ONLY`: English canonical, no hreflang, not in the sitemap under a prefix). `scripts/prerender.mjs` writes each language to `dist/<lang>/<route>.html` (`dist/<lang>/index.html` for the home page) and appends the URLs to `dist/sitemap.xml`. `fa` has a locale file but is not selectable, so it has no prefix.
- **Panchang Lagna chart anchors to "now"**, not sunrise. Anchoring to sunrise made the chart appear stuck on the sun's sign (lagna co-rises with the sun); the page calls `nowTimeInTz(data.location.timezone)` and re-fetches `calculateChart` for that wall-clock minute.
- **Vite build output is `dist/`**, not `build/`. The Nginx root was updated; if you see stale content after `npm run build`, confirm Nginx is pointing at `frontend/dist` and not the old `frontend/build`.
- **Accounts are a feature flag, not a dependency.** Tests, CI and a fresh clone run with `SESSION_SECRET` unset; never make a calculator path depend on a signed-in user. Changing `SESSION_SECRET` signs everyone out (cookies are HS256-signed with it), so it must be stable across deploys and identical for all uvicorn workers.
- **Premium is only ever written by the Stripe webhook** (`accounts/billing.py`). The checkout success page just refreshes `/api/auth/me`; if a user reports paying but still seeing ads, check webhook delivery in the Stripe dashboard, not the frontend. `/api/billing/webhook` must stay in `auth.EXEMPT_PATHS` or Stripe gets 401s.
- **Session cookie `Secure` flag follows `X-Forwarded-Proto`.** The nginx vhost sets it to `https`; on plain `http://localhost` the cookie is intentionally not `Secure` so dev sign-in works. Do not hardcode `secure=True`.
- **The rate limiter is per process.** With `--workers 2` the real limit is roughly double the configured one. Fine for brute-force protection; do not use it for anything that needs exact counting.

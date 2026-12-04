// Search landing pages: one URL per question people type into a search box
// ("marriage muhurat 2027", "ekadashi 2027", "diwali 2027"). Every page is
// computed by the backend for one reference city and prerendered at build
// time (scripts/prerender.mjs); in the browser the same page can also load
// its data through the normal API, so any year works.
//
//   /marriage-muhurat-<year>        /griha-pravesh-muhurat-<year>
//   /ekadashi-<year>                /festivals/<festival-id>-<year>
import { translations } from "@/i18n";
import { withLang } from "@/i18n/paths";
import { langAlternates, type RouteSeo } from "@/lib/seo";
import type { FestivalEvent, FestivalsResponse, LocationChoice, MuhurtaResult } from "@/types/api";

const SITE = "https://vedicpanchanga.com";

/** New Delhi: the city the marriage and Griha Pravesh rules are pinned to
 * DrikPanchang for (backend/tests/test_*_drik.py). */
export const LANDING_CITY: LocationChoice & { timezone: string } = {
  place_name: "New Delhi, India",
  latitude: 28.63556,
  longitude: 77.22444,
  timezone: "Asia/Kolkata",
};

export type MuhuratPurpose = "marriage" | "griha_pravesh";

export type LandingRoute =
  | { kind: "muhurat"; purpose: MuhuratPurpose; year: number }
  | { kind: "ekadashi"; year: number }
  | { kind: "festival"; id: string; year: number };

const MUHURAT_SLUG: Record<MuhuratPurpose, string> = {
  marriage: "marriage-muhurat",
  griha_pravesh: "griha-pravesh-muhurat",
};

const validYear = (s: string): number | null => {
  const y = Number(s);
  return y >= 1950 && y <= 2100 ? y : null;
};

// Generic ids whose display name needs the lunar month or the sign.
const NO_PAGE = new Set(["sankranti", "purnima", "amavasya"]);

/** English festival name for an id, or null when the id gets no page. */
function festivalNameEn(id: string): string | null {
  if (NO_PAGE.has(id)) return null;
  return translations.en[`fest_${id}`] ?? null;
}

export function landingPath(r: LandingRoute): string {
  if (r.kind === "muhurat") return `/${MUHURAT_SLUG[r.purpose]}-${r.year}`;
  if (r.kind === "ekadashi") return `/ekadashi-${r.year}`;
  return `/festivals/${r.id.replace(/_/g, "-")}-${r.year}`;
}

export function parseLandingPath(pathname: string): LandingRoute | null {
  const path = pathname.replace(/\/+$/, "");
  let m = /^\/(marriage-muhurat|griha-pravesh-muhurat|ekadashi)-(\d{4})$/.exec(path);
  if (m) {
    const year = validYear(m[2]);
    if (!year) return null;
    if (m[1] === "ekadashi") return { kind: "ekadashi", year };
    return {
      kind: "muhurat",
      purpose: m[1] === "marriage-muhurat" ? "marriage" : "griha_pravesh",
      year,
    };
  }
  m = /^\/festivals\/([a-z-]{2,60})-(\d{4})$/.exec(path);
  if (m) {
    const year = validYear(m[2]);
    const id = m[1].replace(/-/g, "_");
    if (year && festivalNameEn(id)) return { kind: "festival", id, year };
  }
  return null;
}

const fill = (s: string, ...args: Array<string | number>) =>
  args.reduce<string>((out, a, i) => out.replace(`{${i}}`, String(a)), s);

/** Head tags. English ones are written for search; the other languages reuse
 * the page's own translated heading and intro. */
export function landingSeo(r: LandingRoute, lang = "en"): RouteSeo {
  const seo = { ...landingSeoEn(r), alternates: langAlternates(landingPath(r)) };
  if (lang === "en") return seo;
  const tr = (key: string): string => translations[lang]?.[key] ?? translations.en[key] ?? key;
  const city = fill(tr("landing_city_note"), tr("landing_city_delhi"));
  let heading: string;
  let description: string;
  if (r.kind === "festival") {
    heading = fill(tr("landing_festival_title"), tr(`fest_${r.id}`), r.year);
    description = `${heading}. ${city}`;
  } else {
    const key =
      r.kind === "ekadashi"
        ? "landing_ekadashi"
        : r.purpose === "marriage"
          ? "landing_marriage"
          : "landing_griha";
    heading = fill(tr(`${key}_title`), r.year);
    description = `${fill(tr(`${key}_intro`), r.year)} ${city}`;
  }
  return {
    ...seo,
    title: `${heading} · ${tr("brand_name")}`,
    description,
    canonical: SITE + withLang(lang, landingPath(r)),
  };
}

function landingSeoEn(r: LandingRoute): RouteSeo {
  const canonical = SITE + landingPath(r);
  const y = r.year;
  if (r.kind === "muhurat" && r.purpose === "marriage") {
    return {
      title: `Marriage Muhurat ${y} - Shubh Vivah Dates & Timings · Vedic Panchanga`,
      description: `All auspicious Hindu marriage dates in ${y} with muhurat start and end time, nakshatra and tithi. Kharmas, Chaturmas, Adhika Maas and Guru / Shukra asta days are excluded.`,
      canonical,
      keywords: `marriage muhurat ${y}, vivah muhurat ${y}, shubh vivah dates ${y}, wedding dates ${y}, shaadi muhurat ${y}, hindu marriage dates ${y}`,
    };
  }
  if (r.kind === "muhurat") {
    return {
      title: `Griha Pravesh Muhurat ${y} - Housewarming Dates & Timings · Vedic Panchanga`,
      description: `All auspicious Griha Pravesh (housewarming) dates in ${y} with muhurat start and end time, nakshatra and tithi, month by month.`,
      canonical,
      keywords: `griha pravesh muhurat ${y}, griha pravesh dates ${y}, housewarming muhurat ${y}, house warming dates ${y}, new home entry muhurat ${y}`,
    };
  }
  if (r.kind === "ekadashi") {
    return {
      title: `Ekadashi ${y} - All Ekadashi Dates, Tithi Timings & Parana Time · Vedic Panchanga`,
      description: `Complete list of Ekadashi fasting days in ${y}: every Ekadashi date with tithi start and end time and the Parana (fast-breaking) window.`,
      canonical,
      keywords: `ekadashi ${y}, ekadashi dates ${y}, ekadashi list ${y}, ekadashi vrat ${y}, ekadashi parana time, nirjala ekadashi ${y}, devshayani ekadashi ${y}`,
    };
  }
  const name = festivalNameEn(r.id) ?? r.id;
  return {
    title: `${name} ${y} - Date, Tithi & Puja Timings · Vedic Panchanga`,
    description: `${name} ${y} date with tithi start and end time and puja muhurat, plus the ${name} dates for ${y - 1} and ${y + 1}.`,
    canonical,
    keywords: `${name.toLowerCase()} ${y}, ${name.toLowerCase()} ${y} date, ${name.toLowerCase()} date, ${name.toLowerCase()} puja time, when is ${name.toLowerCase()} ${y}`,
  };
}

// ---- Page data (shaped the same way at build time and in the browser) ----

export interface MuhuratDay {
  date: string;
  start: string;
  end: string;
  tithi: string;
  nakshatra: string;
  /** Listed on DrikPanchang, but inside Kharmas (Griha Pravesh only). */
  kharmas: boolean;
}

export type LandingData =
  | { kind: "muhurat"; days: MuhuratDay[] }
  | { kind: "ekadashi"; events: FestivalEvent[] }
  | {
      kind: "festival";
      events: FestivalEvent[];
      /** The same festival in the neighbouring years. */
      others: Array<{ year: number; date: string }>;
    };

/** The finder scans at most 120 days per request: four requests per year. */
export function muhuratRequests(purpose: MuhuratPurpose, year: number) {
  const spans: Array<[string, string]> = [
    ["01-01", "04-30"],
    ["05-01", "08-28"],
    ["08-29", "12-26"],
    ["12-27", "12-31"],
  ];
  return spans.map(([a, b]) => ({
    purpose,
    start_date: `${year}-${a}`,
    end_date: `${year}-${b}`,
    latitude: LANDING_CITY.latitude,
    longitude: LANDING_CITY.longitude,
    timezone: LANDING_CITY.timezone,
    birth_rashi_id: null,
    birth_nakshatra_id: null,
    min_score: 60,
    limit: 150,
  }));
}

export function shapeMuhurat(results: MuhurtaResult[]): LandingData {
  const days = results
    .filter((m) => m.muhurta_window)
    .map((m) => ({
      date: m.date,
      start: m.muhurta_window!.start,
      end: m.muhurta_window!.end,
      tithi: m.tithi,
      nakshatra: m.nakshatra,
      kharmas: m.cautions.some((c) => c.startsWith("Kharmas")),
    }))
    .sort((a, b) => a.date.localeCompare(b.date));
  return { kind: "muhurat", days };
}

export function shapeEkadashi(res: FestivalsResponse): LandingData {
  return { kind: "ekadashi", events: res.festivals.filter((e) => e.series === "ekadashi") };
}

/** `responses`: the festival year plus the years around it, in any order. */
export function shapeFestival(
  id: string,
  year: number,
  responses: FestivalsResponse[],
): LandingData {
  const events: FestivalEvent[] = [];
  const others: Array<{ year: number; date: string }> = [];
  for (const res of [...responses].sort((a, b) => a.year - b.year)) {
    for (const e of res.festivals) {
      if (e.id !== id) continue;
      if (res.year === year) events.push(e);
      else others.push({ year: res.year, date: e.date });
    }
  }
  return { kind: "festival", events, others };
}

/** Ids that get their own page: the festivals the engine marks as major. */
export function majorFestivalIds(res: FestivalsResponse): string[] {
  return [...new Set(res.festivals.filter((e) => e.major).map((e) => e.id))].filter(
    (id) => festivalNameEn(id) !== null,
  );
}

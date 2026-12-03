import { useI18n } from "@/i18n";
import { useAstro } from "@/i18n/astro";
import type { CalendarMarker } from "@/types/api";

/** Glyph + colour for each observance marker of the month grid. Shapes differ
 * as well as colours so the legend still reads without colour vision. */
export const MARKER_STYLE: Record<CalendarMarker, { symbol: string; color: string }> = {
  amavasya: { symbol: "●", color: "var(--ink)" },
  pournami: { symbol: "○", color: "var(--accent-amber)" },
  ekadashi: { symbol: "◆", color: "var(--success)" },
  pradosham: { symbol: "▲", color: "var(--accent-moon)" },
  shivaratri: { symbol: "☽", color: "var(--accent-moon)" },
  sankatahara_chaturthi: { symbol: "◈", color: "var(--accent-sun)" },
  shashti: { symbol: "✦", color: "var(--danger)" },
  krittikai: { symbol: "✶", color: "var(--accent-amber)" },
  thiruvathirai: { symbol: "✺", color: "var(--accent-sun)" },
  ashtami: { symbol: "■", color: "var(--ink-muted)" },
  navami: { symbol: "□", color: "var(--ink-muted)" },
};

export const FESTIVAL_STYLE = { symbol: "★", color: "var(--accent-sun)" };

/** Localised marker names. Tithi / nakshatra based markers reuse the astro
 * dictionaries so they stay in step with the rest of the site. */
export function useMarkerLabel(): (m: CalendarMarker) => string {
  const { t } = useI18n();
  const a = useAstro();
  return (m) => {
    switch (m) {
      case "amavasya":
        return a.tithi("Amavasya");
      case "pournami":
        return a.tithi("Purnima");
      case "ekadashi":
        return a.tithi("Ekadashi");
      case "ashtami":
        return a.tithi("Ashtami");
      case "navami":
        return a.tithi("Navami");
      case "krittikai":
        return a.nakshatra("Krittika");
      case "thiruvathirai":
        return a.nakshatra("Ardra");
      default:
        return t(`calendar_mk_${m}`);
    }
  };
}

/** "Shukla Tritiya" -> "Tritiya": the grid cell has no room for the paksha. */
export const bareTithi = (name: string): string => name.split(/\s+/).slice(-1)[0];

const pad2 = (n: number) => String(n).padStart(2, "0");

/** Shift an ISO date by whole days (calendar arithmetic in UTC, so DST-safe). */
export function addDays(iso: string, days: number): string {
  const d = new Date(`${iso}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return `${d.getUTCFullYear()}-${pad2(d.getUTCMonth() + 1)}-${pad2(d.getUTCDate())}`;
}

/** Same day-of-month in a neighbouring month, clamped to that month's length. */
export function addMonths(iso: string, months: number): string {
  const [y, m, day] = iso.split("-").map(Number);
  const first = new Date(Date.UTC(y, m - 1 + months, 1));
  const len = new Date(Date.UTC(first.getUTCFullYear(), first.getUTCMonth() + 1, 0)).getUTCDate();
  return `${first.getUTCFullYear()}-${pad2(first.getUTCMonth() + 1)}-${pad2(Math.min(day, len))}`;
}

export const utcNoon = (iso: string): Date => new Date(`${iso}T12:00:00Z`);

/** Sidereal signs in zodiac order, spelled as the API sends them. */
export const SIGN_ORDER = [
  "Mesha",
  "Vrishabha",
  "Mithuna",
  "Karka",
  "Simha",
  "Kanya",
  "Tula",
  "Vrishchika",
  "Dhanu",
  "Makara",
  "Kumbha",
  "Meena",
];

/** The birth sign for which the Moon is in the 8th house (Chandrashtama)
 * while it transits `moonRashi`: the 6th sign counted from the Moon's. */
export function chandrashtamaSign(moonRashi: string): string {
  const i = SIGN_ORDER.indexOf(moonRashi);
  return i < 0 ? "" : SIGN_ORDER[(i + 5) % 12];
}

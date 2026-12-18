import type { CalendarMarker, MonthCalendarDay } from "@/types/api";

/**
 * Festival illustrations for the Tamil calendar grid (contributed in #108).
 * File names are festival ids from the engine (`festivals.py`) or month-grid
 * marker ids, so they work for every year; `subha_muhurtham` marks a
 * marriage-muhurtham day and `sani_pradosham` a Saturday Pradosham.
 */
const FILES = import.meta.glob<string>("../../../assets/calendar-art/*.webp", {
  eager: true,
  query: "?url",
  import: "default",
});

const ART: Record<string, string> = Object.fromEntries(
  Object.entries(FILES).map(([path, url]) => [path.slice(path.lastIndexOf("/") + 1, -5), url]),
);

const MARKER_ART: CalendarMarker[] = [
  "pradosham",
  "sankatahara_chaturthi",
  "shivaratri",
  "ekadashi",
];

/** One picture per cell: a festival first (major before minor), then a
 * vratham marker, then the wedding-muhurtham couple. */
export function cellArt(d: MonthCalendarDay, muhurtham: boolean): string | null {
  const fest = [...d.festivals].sort((a, b) => Number(b.major) - Number(a.major));
  for (const f of fest) if (ART[f.id]) return ART[f.id];
  for (const m of MARKER_ART) {
    if (!d.markers.includes(m)) continue;
    if (m === "pradosham" && d.weekday === 6) return ART.sani_pradosham;
    return ART[m] ?? null;
  }
  return muhurtham ? ART.subha_muhurtham : null;
}

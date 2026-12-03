// Vimshottari Dasha period maths for the five-level viewer (#107).
//
// The backend sends Mahadashas (L1) with their Antardashas (L2). Levels 3-5
// (Pratyantar, Sukshma, Prana) are generated here on demand with the same
// rule the backend uses: a child's share of its parent is the child lord's
// share of the 120-year cycle, and a year is 365.25 days.
//
// A period is addressed by its path of child indices from the Mahadasha
// list: [3] is the 4th Mahadasha, [3, 1] its 2nd Antardasha, and so on.

import type { DashaPeriod, Mahadasha } from "@/types/api";

export const DASHA_SEQUENCE = [
  "Ketu",
  "Venus",
  "Sun",
  "Moon",
  "Mars",
  "Rahu",
  "Jupiter",
  "Saturn",
  "Mercury",
] as const;

const DASHA_YEARS: Record<string, number> = {
  Ketu: 7,
  Venus: 20,
  Sun: 6,
  Moon: 10,
  Mars: 7,
  Rahu: 18,
  Jupiter: 16,
  Saturn: 19,
  Mercury: 17,
};

const MS_PER_DAY = 24 * 60 * 60 * 1000;
export const MS_PER_YEAR = 365.25 * MS_PER_DAY;

export const MAX_LEVEL = 5;

/** A dasha period with its boundaries as UTC epoch milliseconds. */
export interface Period {
  lord: string;
  start: number;
  end: number;
  years: number;
}

export interface MahadashaNode extends Period {
  antardashas: Period[];
}

export type DashaStatus = "completed" | "running" | "current" | "next" | "upcoming";

/** The backend emits UTC timestamps without an offset; a bare `new Date()`
 * would read those as browser-local time and shift every boundary. */
export function parseUtc(iso: string): number {
  const hasZone = /(Z|[+-]\d{2}:?\d{2})$/.test(iso);
  return new Date(hasZone ? iso : `${iso}Z`).getTime();
}

function toPeriod(p: DashaPeriod): Period {
  const start = parseUtc(p.start);
  const end = parseUtc(p.end);
  // Not `p.years`: the backend rounds it, and the deeper levels are
  // subdivided from this value.
  return { lord: p.lord, start, end, years: (end - start) / MS_PER_YEAR };
}

export function buildMahadashas(dasha: DashaPeriod[], dashaAntar?: Mahadasha[]): MahadashaNode[] {
  if (dashaAntar?.length) {
    return dashaAntar.map((md) => ({ ...toPeriod(md), antardashas: md.antardashas.map(toPeriod) }));
  }
  return dasha.map((md) => ({ ...toPeriod(md), antardashas: [] }));
}

function subdivide(parent: Period): Period[] {
  const first = DASHA_SEQUENCE.indexOf(parent.lord as (typeof DASHA_SEQUENCE)[number]);
  if (first < 0) return [];
  const out: Period[] = [];
  let cursor = parent.start;
  for (let j = 0; j < 9; j++) {
    const lord = DASHA_SEQUENCE[(first + j) % 9];
    const years = (parent.years * DASHA_YEARS[lord]) / 120;
    const end = cursor + years * MS_PER_YEAR;
    out.push({ lord, start: cursor, end, years });
    cursor = end;
  }
  return out;
}

/** The nine child periods of `parent`, which sits at `path` (L1-L4). */
export function childPeriods(roots: MahadashaNode[], path: number[], parent: Period): Period[] {
  if (path.length >= MAX_LEVEL) return [];
  // L2 comes from the backend: the first Mahadasha starts mid-period at
  // birth, so its Antardashas cannot be derived from its own start + years.
  if (path.length === 1) return roots[path[0]]?.antardashas ?? [];
  return subdivide(parent);
}

/** A period owns its start instant and not its end, so adjacent periods
 * never both claim a boundary. */
export function contains(p: Period, at: number): boolean {
  return p.start <= at && at < p.end;
}

/** Index path (up to five levels) of the periods running at `at`; empty
 * when `at` falls outside the chart's 120-year cycle. */
export function activePath(roots: MahadashaNode[], at: number): number[] {
  const path: number[] = [];
  let siblings: Period[] = roots;
  while (path.length < MAX_LEVEL) {
    const idx = siblings.findIndex((p) => contains(p, at));
    if (idx < 0) break;
    path.push(idx);
    if (path.length === MAX_LEVEL) break;
    siblings = childPeriods(roots, path, siblings[idx]);
  }
  return path;
}

/** Resolve an index path to the periods along it. */
export function periodsAlong(roots: MahadashaNode[], path: number[]): Period[] {
  const out: Period[] = [];
  let siblings: Period[] = roots;
  for (let depth = 0; depth < path.length; depth++) {
    const p = siblings[path[depth]];
    if (!p) break;
    out.push(p);
    siblings = childPeriods(roots, path.slice(0, depth + 1), p);
  }
  return out;
}

/** Status of `siblings[index]` at `at`. Only a Prana (L5) is "current";
 * the levels above it that contain `at` are "running". */
export function statusOf(
  siblings: Period[],
  index: number,
  level: number,
  at: number,
): DashaStatus {
  const p = siblings[index];
  if (p.end <= at) return "completed";
  if (p.start <= at) return level === MAX_LEVEL ? "current" : "running";
  return index > 0 && contains(siblings[index - 1], at) ? "next" : "upcoming";
}

export interface DurationParts {
  years: number;
  months: number;
  days: number;
  hours: number;
  minutes: number;
}

/** Split a duration into display units (30-day months): hours / minutes
 * under a day, days / hours under three days, years / months / days above. */
export function durationParts(years: number): DurationParts {
  const zero = { years: 0, months: 0, days: 0, hours: 0, minutes: 0 };
  if (!Number.isFinite(years) || years <= 0) return zero;
  const totalDays = years * 365.25;
  if (totalDays < 1) {
    const totalMinutes = Math.max(1, Math.round(totalDays * 24 * 60));
    return { ...zero, hours: Math.floor(totalMinutes / 60), minutes: totalMinutes % 60 };
  }
  if (totalDays < 3) {
    const totalHours = Math.round(totalDays * 24);
    return { ...zero, days: Math.floor(totalHours / 24), hours: totalHours % 24 };
  }
  const totalMonths = Math.round(years * 12 * 30) / 30;
  const wholeYears = Math.floor(totalMonths / 12);
  const remMonths = totalMonths - wholeYears * 12;
  const months = Math.floor(remMonths);
  const days = Math.round((remMonths - months) * 30);
  return { ...zero, years: wholeYears, months, days };
}

/** UTC instant of local noon on `dateIso` (YYYY-MM-DD) in `tz`. */
export function zonedNoon(dateIso: string, tz?: string): number {
  const [y, m, d] = dateIso.split("-").map(Number);
  const guess = Date.UTC(y, m - 1, d, 12);
  if (!tz) return guess;
  try {
    const parts = new Intl.DateTimeFormat("en-US", {
      timeZone: tz,
      hourCycle: "h23",
      year: "numeric",
      month: "numeric",
      day: "numeric",
      hour: "numeric",
      minute: "numeric",
    }).formatToParts(new Date(guess));
    const n = (type: string) => Number(parts.find((p) => p.type === type)?.value);
    const shown = Date.UTC(n("year"), n("month") - 1, n("day"), n("hour"), n("minute"));
    return guess - (shown - guess);
  } catch {
    return guess;
  }
}

/** DD/MM/YYYY in `tz`, always Latin digits. */
export function formatDashaDate(ms: number, tz?: string): string {
  try {
    return new Intl.DateTimeFormat("en-GB", {
      timeZone: tz,
      day: "2-digit",
      month: "2-digit",
      year: "numeric",
    }).format(new Date(ms));
  } catch {
    return "-";
  }
}

/** YYYY-MM-DD in `tz` - the value format of the date picker. */
export function isoDateInTz(ms: number, tz?: string): string {
  return formatDashaDate(ms, tz).split("/").reverse().join("-");
}

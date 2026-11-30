// Small presentational pieces shared by the Vimshottari Dasha viewer.

import { CalendarDays, Check, ChevronsRight, CircleCheck, Play } from "lucide-react";

import { PLANET_GUIDE } from "@/content/planetGuide";
import { useI18n } from "@/i18n";
import { useAstro } from "@/i18n/astro";
import { durationParts, formatDashaDate, type DashaStatus } from "@/lib/dasha";
import { formatTime } from "@/lib/format";
import { planetColor } from "@/lib/planets";

const GUIDE_BY_NAME = new Map(PLANET_GUIDE.map((p) => [p.name, p]));

// U+FE0E keeps the Mars / Venus glyphs as text instead of colour emoji.
const TEXT_PRESENTATION = "\uFE0E";

export function PlanetIcon({ lord, large = false }: { lord: string; large?: boolean }) {
  const entry = GUIDE_BY_NAME.get(lord);
  return (
    <span
      aria-hidden="true"
      className={[
        "inline-flex shrink-0 items-center justify-center rounded-full border border-current/30 bg-parchment-50 font-semibold leading-none",
        large ? "h-9 w-9 text-xl" : "h-7 w-7 text-base",
      ].join(" ")}
      style={{ color: planetColor(entry?.abbr ?? "") }}
    >
      {(entry?.glyph ?? lord.slice(0, 1)) + TEXT_PRESENTATION}
    </span>
  );
}

/** Level number in a pill. A bare numeral reads the same in every script;
 * the level's name is always printed next to it. */
export function LevelBadge({ level }: { level: number }) {
  return (
    <span
      aria-hidden="true"
      className="num inline-flex h-5 min-w-5 shrink-0 items-center justify-center rounded-md bg-saffron px-1 text-xs font-bold text-white"
    >
      {level}
    </span>
  );
}

const UNIT_KEYS = [
  ["years", "dasha_dur_y"],
  ["months", "dasha_dur_mo"],
  ["days", "dasha_dur_d"],
  ["hours", "dasha_dur_h"],
  ["minutes", "dasha_dur_min"],
] as const;

/** Formatters bound to the active language and the chart's timezone. */
export function useDashaFormat(tz?: string) {
  const { t } = useI18n();
  const a = useAstro();
  return {
    levelName: (level: number) => t(`dasha_level_${level}`),
    planet: (lord: string) => a.planet(lord),
    duration: (years: number) => {
      const parts = durationParts(years);
      const out = UNIT_KEYS.filter(([unit]) => parts[unit] > 0).map(([unit, key]) =>
        t(key).replace("{0}", String(parts[unit])),
      );
      return out.length ? out.join(" ") : "-";
    },
    date: (ms: number) => formatDashaDate(ms, tz),
    // Isolated as left-to-right so "07:36 PM" is not reordered in RTL text.
    time: (ms: number) => (
      <bdi dir="ltr" className="whitespace-nowrap">
        {formatTime(new Date(ms).toISOString(), tz)}
      </bdi>
    ),
  };
}

/** Sukshma and Prana periods can be shorter than a day, so their
 * boundaries need a clock time to be told apart. */
export function showsTime(level: number): boolean {
  return level >= 4;
}

// `icon` carries `rtl:-scale-x-100` only for glyphs that point somewhere.
const STATUS_STYLE: Record<DashaStatus, { box: string; icon: string; Icon: typeof Check }> = {
  completed: {
    box: "border-parchment-200 bg-parchment-100 text-ink-soft",
    icon: "text-ink-muted",
    Icon: Check,
  },
  running: {
    box: "border-saffron/40 bg-saffron/10 text-ink",
    icon: "text-saffron rtl:-scale-x-100",
    Icon: Play,
  },
  current: { box: "border-leaf/50 bg-leaf/15 text-ink", icon: "text-leaf", Icon: CircleCheck },
  next: {
    box: "border-indigo/40 bg-indigo/10 text-ink",
    icon: "text-indigo rtl:-scale-x-100",
    Icon: ChevronsRight,
  },
  upcoming: {
    box: "border-parchment-200 bg-parchment-50 text-ink-soft",
    icon: "text-ink-muted",
    Icon: CalendarDays,
  },
};

/** Status is carried by the word and the icon, never by colour alone. */
export function StatusBadge({ status }: { status: DashaStatus }) {
  const { t } = useI18n();
  const { box, icon, Icon } = STATUS_STYLE[status];
  return (
    <span
      className={`inline-flex items-center gap-1 rounded-full border px-2 py-0.5 text-mini font-medium ${box}`}
    >
      <Icon className={`h-3.5 w-3.5 shrink-0 ${icon}`} aria-hidden="true" />
      {t(`dasha_status_${status}`)}
    </span>
  );
}

export const FOCUS_RING =
  "focus:outline-none focus-visible:ring-2 focus-visible:ring-saffron focus-visible:ring-offset-1";

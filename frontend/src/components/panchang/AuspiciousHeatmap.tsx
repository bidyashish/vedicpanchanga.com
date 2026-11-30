import { useMemo, useState } from "react";
import { useI18n } from "@/i18n";
import { useAstro } from "@/i18n/astro";
import { SegmentedControl } from "@/components/ui/segmented-control";
import { FavourableTimingsList } from "@/components/panchang/FavourableTimings";
import { useEventName } from "@/components/panchang/heatEventName";
import { formatHour, formatTime, hoursToHM } from "@/lib/format";
import { cn } from "@/lib/utils";
import {
  buildHeatmap,
  CATEGORIES,
  GROUP_ROWS,
  type HeatCategory,
  type HeatEvent,
  type HeatHit,
  type HeatKind,
  type HeatRun,
  type HeatStrip,
  type LagnaSpan,
  type LimbSpan,
} from "@/lib/auspiciousHeatmap";
import type { PanchangData } from "@/types/api";

// Auspicious Time Planner for one panchang day (github issue #92).
//
//   period toggle + favourable timings (Good Time by exclusion, ranked)
//   5-minute strip with an hour axis (drawn as merged runs, so the DOM stays
//   small; tapping a run selects it)
//   per-category totals (doubles as the legend)
//   detail card for the tapped run
//   timeline: one row per window type, in five groups (Panchangam & Lagna,
//   Auspicious, Inauspicious, Tyajyam Avoidables, Special Avoidables)
//   run-by-run table with verdict and recommendation
//
// All of it is derived client-side by lib/auspiciousHeatmap.ts.

// Fixed legend colours (issue #92 review): dark green (best) -> light green
// -> yellow -> orange -> dark red (blocked). Semantic, not theme-tinted, so
// the scale reads identically in light and dark mode.
const CAT_COLOR: Record<HeatCategory, string> = {
  "highly-auspicious": "#1b5e20",
  auspicious: "#7cb342",
  neutral: "#f4c20d",
  inauspicious: "#ef6c00",
  "highly-inauspicious": "#b71c1c",
};

const CAT_LABEL_KEY: Record<HeatCategory, string> = {
  "highly-auspicious": "heat_cat_highly_auspicious",
  auspicious: "heat_cat_auspicious",
  neutral: "heat_cat_neutral",
  inauspicious: "heat_cat_inauspicious",
  "highly-inauspicious": "heat_cat_highly_inauspicious",
};

const CAT_REC_KEY: Record<HeatCategory, string> = {
  "highly-auspicious": "heat_rec_highly_auspicious",
  auspicious: "heat_rec_auspicious",
  neutral: "heat_rec_neutral",
  inauspicious: "heat_rec_inauspicious",
  "highly-inauspicious": "heat_rec_highly_inauspicious",
};

// Ink colour for an event by how it takes part in the verdict.
const KIND_COLOR: Record<HeatKind, string> = {
  block: CAT_COLOR["highly-inauspicious"],
  avoid: CAT_COLOR.inauspicious,
  soft: CAT_COLOR.inauspicious,
  major: CAT_COLOR["highly-auspicious"],
  minor: "#33691e",
};

// Bars narrower than this (% of the strip) get no inline text.
const MIN_LABEL_PCT = 3.5;

const isFavourable = (h: { kind: HeatKind }) => h.kind === "major" || h.kind === "minor";

const tint = (color: string, pct: number) => `color-mix(in oklab, ${color} ${pct}%, transparent)`;

const iso = (ms: number) => new Date(ms).toISOString();

const pctOf = (t: number, startMs: number, endMs: number) =>
  ((t - startMs) / (endMs - startMs)) * 100;

// Epoch ms of every full local hour inside (startMs, endMs).
function hourTicks(startMs: number, endMs: number, tz?: string): number[] {
  const parts = new Intl.DateTimeFormat("en-US", {
    minute: "2-digit",
    second: "2-digit",
    timeZone: tz,
  }).formatToParts(new Date(startMs));
  const minute = Number(parts.find((p) => p.type === "minute")?.value ?? 0);
  const second = Number(parts.find((p) => p.type === "second")?.value ?? 0);
  const out: number[] = [];
  for (let t = startMs + ((60 - minute) * 60 - second) * 1000; t < endMs; t += 3_600_000)
    out.push(t);
  return out;
}

function CategoryBadge({ category }: { category: HeatCategory }) {
  const { t } = useI18n();
  const color = CAT_COLOR[category];
  return (
    <span
      className="eyebrow-lg px-2 py-0.5 rounded-full whitespace-nowrap"
      style={{ color, backgroundColor: tint(color, 16) }}
    >
      {t(CAT_LABEL_KEY[category])}
    </span>
  );
}

function HourAxis({
  ticks,
  startMs,
  endMs,
  tz,
}: {
  ticks: number[];
  startMs: number;
  endMs: number;
  tz?: string;
}) {
  return (
    <div className="relative h-4 text-mini num text-ink-soft" aria-hidden="true">
      {ticks.map((tk, i) => (
        <span
          key={tk}
          className={cn(
            "absolute -translate-x-1/2 whitespace-nowrap leading-none",
            i % 2 === 1 && "hidden sm:inline",
          )}
          style={{ left: `${pctOf(tk, startMs, endMs)}%` }}
        >
          {formatHour(tk, tz)}
        </span>
      ))}
    </div>
  );
}

function Strip({
  strip,
  tz,
  selected,
  onSelect,
}: {
  strip: HeatStrip;
  tz?: string;
  selected: HeatRun | null;
  onSelect: (r: HeatRun) => void;
}) {
  const { t } = useI18n();
  const label = strip.period === "day" ? t("heat_period_day") : t("heat_period_night");
  const ticks = useMemo(() => hourTicks(strip.startMs, strip.endMs, tz), [strip, tz]);
  return (
    <div dir="ltr">
      <HourAxis ticks={ticks} startMs={strip.startMs} endMs={strip.endMs} tz={tz} />
      <div className="flex gap-px rounded-sm overflow-hidden" role="list" aria-label={label}>
        {strip.runs.map((run) => {
          const isSel = selected?.startMs === run.startMs;
          return (
            <button
              key={run.startMs}
              type="button"
              role="listitem"
              aria-label={`${formatTime(iso(run.startMs), tz)} - ${formatTime(iso(run.endMs), tz)} ${t(CAT_LABEL_KEY[run.category])}`}
              onClick={() => onSelect(run)}
              className="relative h-7 sm:h-8 basis-0 min-w-0 transition-transform focus:outline-none focus:z-10"
              style={{
                flexGrow: run.endMs - run.startMs,
                backgroundColor: CAT_COLOR[run.category],
                outline: isSel ? "2px solid var(--ink)" : undefined,
                outlineOffset: isSel ? "-2px" : undefined,
                transform: isSel ? "scaleY(1.12)" : undefined,
              }}
            />
          );
        })}
      </div>
    </div>
  );
}

function Totals({ strip }: { strip: HeatStrip }) {
  const { t } = useI18n();
  const span = strip.endMs - strip.startMs;
  return (
    <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-5 gap-2" data-testid="heat-totals">
      {CATEGORIES.map((c) => {
        const ms = strip.totals[c];
        return (
          <div
            key={c}
            className="rounded-sm border border-parchment-200 bg-parchment-50 px-2.5 py-1.5 border-s-[3px]"
            style={{ borderInlineStartColor: CAT_COLOR[c] }}
          >
            <div className="flex items-center gap-1.5 min-w-0">
              <span
                className="w-2.5 h-2.5 rounded-[2px] shrink-0"
                style={{ backgroundColor: CAT_COLOR[c] }}
              />
              <span className="text-mini font-semibold text-ink truncate">
                {t(CAT_LABEL_KEY[c])}
              </span>
            </div>
            <div className="text-mini num text-ink-soft mt-0.5">
              {hoursToHM(ms / 3_600_000)} · {span > 0 ? Math.round((ms / span) * 100) : 0}%
            </div>
          </div>
        );
      })}
    </div>
  );
}

function EventList({ hits, mark, color }: { hits: HeatHit[]; mark: string; color: string }) {
  const { t } = useI18n();
  const nameOf = useEventName();
  if (hits.length === 0) return <span className="text-mini text-ink-soft">-</span>;
  return (
    <span className="text-mini" style={{ color }}>
      {hits.map((h, i) => {
        const name = nameOf(h);
        return (
          <span key={h.id} className="inline-block me-2">
            {mark} {t(h.labelKey)}
            {name ? `: ${name}` : ""}
            {i < hits.length - 1 ? "," : ""}
          </span>
        );
      })}
    </span>
  );
}

function SlotDetail({ slot, tz }: { slot: HeatRun; tz?: string }) {
  const { t } = useI18n();
  const a = useAstro();
  const pos = slot.events.filter(isFavourable);
  const neg = slot.events.filter((e) => !isFavourable(e));
  return (
    <div
      className="rounded-sm border border-parchment-200 bg-parchment-50 p-3"
      data-testid="heat-slot-detail"
    >
      <div className="flex flex-wrap items-center justify-between gap-2">
        <span className="value-strong num">
          {formatTime(iso(slot.startMs), tz)} - {formatTime(iso(slot.endMs), tz)}
          {slot.lagna && (
            <span className="text-meta font-normal text-ink-soft">
              {" "}
              · {t("heat_lagna")}: <span className="font-serif text-ink">{a.sign(slot.lagna)}</span>
            </span>
          )}
        </span>
        <CategoryBadge category={slot.category} />
      </div>
      <p className="meta mt-1">{t(CAT_REC_KEY[slot.category])}</p>
      {slot.events.length === 0 ? (
        <p className="meta mt-1.5">{t("heat_no_events")}</p>
      ) : (
        <div className="mt-2 grid grid-cols-1 sm:grid-cols-2 gap-x-4 gap-y-1">
          <div>
            <p className="text-mini font-semibold text-ink-soft uppercase tracking-wide mb-0.5">
              {t("heat_favourable")}
            </p>
            <EventList hits={pos} mark="✓" color={KIND_COLOR.major} />
          </div>
          <div>
            <p className="text-mini font-semibold text-ink-soft uppercase tracking-wide mb-0.5">
              {t("heat_avoid")}
            </p>
            <EventList hits={neg} mark="✗" color={KIND_COLOR.block} />
          </div>
        </div>
      )}
    </div>
  );
}

// ---- Timeline (one row per window type, in five groups) ----

interface Bar {
  startMs: number;
  endMs: number;
  text: string;
}

interface Row {
  id: string;
  label: string;
  color: string;
  // Lagna and the running limbs are drawn as outlined, uncoloured bars.
  plain?: boolean;
  bars: Bar[];
}

interface RowGroup {
  id: string;
  label: string;
  rows: Row[];
}

const LIMB_ROWS: { limb: LimbSpan["limb"]; labelKey: string }[] = [
  { limb: "tithi", labelKey: "limb_tithi" },
  { limb: "nakshatra", labelKey: "limb_nakshatra" },
  { limb: "yoga", labelKey: "limb_yoga" },
  { limb: "karana", labelKey: "limb_karana" },
];

const EVENT_GROUPS: { id: keyof typeof GROUP_ROWS; labelKey: string }[] = [
  { id: "auspicious", labelKey: "heat_grp_auspicious" },
  { id: "inauspicious", labelKey: "heat_grp_inauspicious" },
  { id: "tyajyam", labelKey: "heat_grp_tyajyam" },
  { id: "special", labelKey: "heat_grp_special" },
];

function Timeline({
  strip,
  events,
  lagnas,
  limbs,
  tz,
  selected,
  onSelectTime,
}: {
  strip: HeatStrip;
  events: HeatEvent[];
  lagnas: LagnaSpan[];
  limbs: LimbSpan[];
  tz?: string;
  selected: HeatRun | null;
  onSelectTime: (ms: number) => void;
}) {
  const { t } = useI18n();
  const a = useAstro();
  const nameOf = useEventName();
  const { startMs, endMs } = strip;
  const ticks = useMemo(() => hourTicks(startMs, endMs, tz), [startMs, endMs, tz]);

  const groups = useMemo<RowGroup[]>(() => {
    const inRange = (e: { startMs: number; endMs: number }) =>
      e.startMs < endMs && e.endMs > startMs;
    // Bar text shows the part visible in this strip; the tooltip has the full span.
    const range = (e: { startMs: number; endMs: number }) =>
      `${formatTime(iso(Math.max(e.startMs, startMs)), tz)} - ${formatTime(iso(Math.min(e.endMs, endMs)), tz)}`;
    const out: RowGroup[] = [];

    // 1. Panchangam & Lagna: the rising sign and the four running limbs.
    const limbName: Record<LimbSpan["limb"], (n: string) => string> = {
      tithi: a.tithi,
      nakshatra: a.nakshatra,
      yoga: a.yoga,
      karana: a.karana,
    };
    const panchang: Row[] = [];
    const lagnaBars = lagnas.filter(inRange).map((l) => ({
      startMs: l.startMs,
      endMs: l.endMs,
      text: a.sign(l.rashi),
    }));
    if (lagnaBars.length)
      panchang.push({
        id: "lagna",
        label: t("heat_lagna"),
        color: "var(--ink)",
        plain: true,
        bars: lagnaBars,
      });
    for (const { limb, labelKey } of LIMB_ROWS) {
      const bars = limbs
        .filter((l) => l.limb === limb && inRange(l))
        .map((l) => ({ startMs: l.startMs, endMs: l.endMs, text: limbName[limb](l.name) }));
      if (bars.length)
        panchang.push({ id: limb, label: t(labelKey), color: "var(--ink)", plain: true, bars });
    }
    if (panchang.length)
      out.push({ id: "panchang", label: t("heat_grp_panchang"), rows: panchang });

    // 2-5. Window rows, in the fixed order of GROUP_ROWS.
    const byId = new Map<string, HeatEvent[]>();
    for (const e of events) {
      if (e.group === "limb" || !inRange(e)) continue;
      const list = byId.get(e.id);
      if (list) list.push(e);
      else byId.set(e.id, [e]);
    }
    for (const g of EVENT_GROUPS) {
      const rows: Row[] = [];
      for (const id of GROUP_ROWS[g.id]) {
        const list = byId.get(id);
        if (!list) continue;
        const first = list[0];
        rows.push({
          id,
          label: t(first.labelKey),
          color: KIND_COLOR[first.kind],
          bars: list.map((e) => ({
            startMs: e.startMs,
            endMs: e.endMs,
            text: nameOf(e) ?? range(e),
          })),
        });
      }
      if (rows.length) out.push({ id: g.id, label: t(g.labelKey), rows });
    }
    return out;
  }, [events, lagnas, limbs, startMs, endMs, tz, t, a, nameOf]);

  return (
    <div className="overflow-x-auto" data-testid="heat-timeline">
      <div dir="ltr" className="min-w-[640px]">
        <div className="flex">
          <div className="w-28 sm:w-36 shrink-0" />
          <div className="flex-1 min-w-0">
            <HourAxis ticks={ticks} startMs={startMs} endMs={endMs} tz={tz} />
          </div>
        </div>
        {groups.map((group) => (
          <div key={group.id} role="group" aria-label={group.label}>
            <div
              className="table-head border-t border-parchment-200 bg-parchment-100 px-2 py-1"
              data-testid={`heat-group-${group.id}`}
            >
              {group.label}
            </div>
            {group.rows.map((row) => (
              <div key={row.id} className="flex items-stretch border-t border-parchment-200">
                <div
                  className="w-28 sm:w-36 shrink-0 py-1.5 pe-2 text-mini font-medium truncate"
                  style={{ color: row.color }}
                  title={row.label}
                >
                  {row.label}
                </div>
                <div className="relative flex-1 min-w-0 h-8">
                  {ticks.map((tk) => (
                    <span
                      key={tk}
                      className="absolute top-0 bottom-0 w-px bg-parchment-200/70"
                      style={{ left: `${pctOf(tk, startMs, endMs)}%` }}
                      aria-hidden="true"
                    />
                  ))}
                  {selected && (
                    <span
                      className="absolute top-0 bottom-0 pointer-events-none"
                      style={{
                        left: `${pctOf(selected.startMs, startMs, endMs)}%`,
                        width: `${pctOf(selected.endMs, startMs, endMs) - pctOf(selected.startMs, startMs, endMs)}%`,
                        backgroundColor: "color-mix(in oklab, var(--ink) 14%, transparent)",
                      }}
                      aria-hidden="true"
                    />
                  )}
                  {row.bars.map((bar) => {
                    const s = Math.max(bar.startMs, startMs);
                    const e = Math.min(bar.endMs, endMs);
                    const left = pctOf(s, startMs, endMs);
                    const width = pctOf(e, startMs, endMs) - left;
                    const full = `${formatTime(iso(bar.startMs), tz)} - ${formatTime(iso(bar.endMs), tz)}`;
                    const title = `${row.label}: ${bar.text === full ? full : `${bar.text} (${full})`}`;
                    return (
                      <button
                        key={bar.startMs}
                        type="button"
                        title={title}
                        aria-label={title}
                        onClick={() => onSelectTime(s)}
                        className="absolute top-1.5 bottom-1.5 rounded-[3px] px-1 text-[10px] leading-none truncate text-left focus:outline-none focus-visible:ring-2 focus-visible:ring-saffron"
                        style={{
                          left: `${left}%`,
                          width: `${width}%`,
                          backgroundColor: row.plain
                            ? "var(--color-parchment-100)"
                            : tint(row.color, 18),
                          color: row.color,
                          border: row.plain ? "1px solid var(--color-parchment-200)" : undefined,
                        }}
                      >
                        {width >= MIN_LABEL_PCT ? bar.text : ""}
                      </button>
                    );
                  })}
                </div>
              </div>
            ))}
          </div>
        ))}
      </div>
    </div>
  );
}

// ---- Slot-by-slot table ----

const TABLE_LIMIT = 12;

function RunTable({
  strip,
  tz,
  selected,
  onSelectTime,
}: {
  strip: HeatStrip;
  tz?: string;
  selected: HeatRun | null;
  onSelectTime: (ms: number) => void;
}) {
  const { t } = useI18n();
  const a = useAstro();
  const [expanded, setExpanded] = useState(false);
  const runs = strip.runs;
  const selIdx = selected
    ? runs.findIndex((r) => r.startMs <= selected.startMs && selected.startMs < r.endMs)
    : -1;
  const showAll = expanded || selIdx >= TABLE_LIMIT;
  const shown = showAll ? runs : runs.slice(0, TABLE_LIMIT);
  const cols = "lg:grid-cols-[11.5rem_7rem_1fr_1fr_13rem]";

  return (
    <div data-testid="heat-table">
      <div className="rounded-sm border border-parchment-200 overflow-hidden">
        <div
          className={cn(
            "hidden lg:grid gap-x-3 px-3 py-1.5 bg-parchment-100 text-mini font-semibold uppercase tracking-wide text-ink-soft",
            cols,
          )}
        >
          <span>{t("col_time")}</span>
          <span>{t("heat_lagna")}</span>
          <span>{t("heat_favourable")}</span>
          <span>{t("heat_avoid")}</span>
          <span>{t("heat_result")}</span>
        </div>
        {shown.map((run: HeatRun, i) => {
          const isSel = i === selIdx;
          const pos = run.events.filter(isFavourable);
          const neg = run.events.filter((e) => !isFavourable(e));
          return (
            <button
              key={run.startMs}
              type="button"
              onClick={() => onSelectTime(run.startMs)}
              aria-pressed={isSel}
              className={cn(
                "w-full text-start grid grid-cols-2 gap-x-3 gap-y-1 px-3 py-2 border-t border-parchment-200 items-start transition-colors hover:bg-parchment-100/60 focus:outline-none focus-visible:ring-2 focus-visible:ring-saffron",
                cols,
                isSel && "bg-parchment-100",
              )}
              style={{ boxShadow: isSel ? `inset 3px 0 0 ${CAT_COLOR[run.category]}` : undefined }}
            >
              <span className="value num whitespace-nowrap">
                {formatTime(iso(run.startMs), tz)} - {formatTime(iso(run.endMs), tz)}
              </span>
              <span className="font-serif text-ink text-end lg:text-start">
                {run.lagna ? a.sign(run.lagna) : "-"}
              </span>
              <span className="col-span-2 lg:col-span-1">
                <EventList hits={pos} mark="✓" color={KIND_COLOR.major} />
              </span>
              <span className="col-span-2 lg:col-span-1">
                <EventList hits={neg} mark="✗" color={KIND_COLOR.block} />
              </span>
              <span className="col-span-2 lg:col-span-1 flex flex-col gap-0.5 items-start">
                <CategoryBadge category={run.category} />
                <span className="meta">{t(CAT_REC_KEY[run.category])}</span>
              </span>
            </button>
          );
        })}
      </div>
      {runs.length > TABLE_LIMIT && (
        <button
          type="button"
          onClick={() => setExpanded((v) => !v)}
          className="mt-2 text-mini font-medium text-saffron hover:underline focus:outline-none focus-visible:ring-2 focus-visible:ring-saffron rounded-2xs"
        >
          {showAll ? t("heat_show_less") : t("heat_show_all").replace("{0}", String(runs.length))}
        </button>
      )}
    </div>
  );
}

// ---- Card ----

export function AuspiciousHeatmap({ data, tz }: { data: PanchangData; tz?: string }) {
  const { t } = useI18n();
  const model = useMemo(() => buildHeatmap(data), [data]);
  const [period, setPeriod] = useState<"day" | "night">("day");
  const [selected, setSelected] = useState<HeatRun | null>(null);

  if (!model.hasSignal || (!model.day && !model.night)) return null;

  const strip = (period === "day" ? model.day : model.night) ?? model.day ?? model.night!;

  const findRun = (s: HeatStrip, ms: number) =>
    s.runs.find((r) => r.startMs <= ms && ms < r.endMs) ?? null;
  const selectTime = (ms: number) => setSelected(findRun(strip, ms));
  // A favourable window may sit in the other strip: switch to it first.
  const jumpTo = (ms: number) => {
    const target = [model.day, model.night].find(
      (s): s is HeatStrip => s !== null && s.startMs <= ms && ms < s.endMs,
    );
    if (target && target.period !== strip.period) setPeriod(target.period);
    setSelected(target ? findRun(target, ms) : null);
  };
  const switchPeriod = (p: "day" | "night") => {
    setPeriod(p);
    setSelected(null);
  };

  return (
    <div data-testid="auspicious-heatmap" className="space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        {model.day && model.night ? (
          <SegmentedControl<"day" | "night">
            testId="heat-period-toggle"
            ariaLabel={t("heat_title")}
            value={strip.period}
            onChange={switchPeriod}
            options={[
              { id: "day", label: t("heat_period_day"), testId: "heat-period-day" },
              { id: "night", label: t("heat_period_night"), testId: "heat-period-night" },
            ]}
          />
        ) : (
          <span className="eyebrow-lg text-ink-soft">
            {strip.period === "day" ? t("heat_period_day") : t("heat_period_night")}
          </span>
        )}
        <span className="text-mini num text-ink-soft">
          {formatTime(iso(strip.startMs), tz)} - {formatTime(iso(strip.endMs), tz)}
        </span>
      </div>

      <div
        className="rounded-sm border border-parchment-200 bg-parchment-50 px-3 py-2"
        data-testid="heat-favourable"
      >
        <p className="eyebrow-lg text-ink-soft">{t("heat_fav_title")}</p>
        <p className="meta mb-1.5">{t("heat_fav_sub")}</p>
        <FavourableTimingsList
          windows={model.favourable}
          tz={tz}
          onSelectTime={jumpTo}
          testId="heat-favourable-list"
        />
      </div>

      <Strip strip={strip} tz={tz} selected={selected} onSelect={setSelected} />

      <Totals strip={strip} />

      {selected ? (
        <SlotDetail slot={selected} tz={tz} />
      ) : (
        <p className="meta">{t("heat_tap_hint")}</p>
      )}

      <div>
        <p className="eyebrow-lg text-ink-soft mb-1.5">{t("heat_timeline_title")}</p>
        <Timeline
          strip={strip}
          events={model.events}
          lagnas={model.lagnas}
          limbs={model.limbs}
          tz={tz}
          selected={selected}
          onSelectTime={selectTime}
        />
      </div>

      <div>
        <p className="eyebrow-lg text-ink-soft mb-1.5">{t("heat_table_title")}</p>
        <RunTable strip={strip} tz={tz} selected={selected} onSelectTime={selectTime} />
      </div>

      <p className="meta">{t("heat_rules")}</p>
    </div>
  );
}

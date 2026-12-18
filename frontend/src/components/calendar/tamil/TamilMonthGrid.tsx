import { useMemo } from "react";

import { useAstro } from "@/i18n/astro";
import type { MonthCalendarDay, MonthCalendarResponse } from "@/types/api";
import {
  FESTIVAL_STYLE,
  MARKER_STYLE,
  bareTithi,
  useMarkerLabel,
  utcNoon,
} from "@/components/calendar/markers";
import { useGridKeyboard } from "@/components/calendar/useGridKeyboard";
import { cellArt } from "@/components/calendar/tamil/art";
import {
  KARI_STYLE,
  MUHURTHAM_STYLE,
  TA,
  VIRATHAM,
  type TamilFilter,
} from "@/components/calendar/tamil/strings";

const EN_WEEKDAY = new Intl.DateTimeFormat("en-US", { weekday: "short", timeZone: "UTC" });
const TA_WEEKDAY = new Intl.DateTimeFormat("ta-IN", { weekday: "long", timeZone: "UTC" });
const TA_WEEKDAY_SHORT = new Intl.DateTimeFormat("ta-IN", { weekday: "short", timeZone: "UTC" });
const TA_FULL = new Intl.DateTimeFormat("ta-IN", {
  weekday: "long",
  day: "numeric",
  month: "long",
  year: "numeric",
  timeZone: "UTC",
});

// 2023-01-01 was a Sunday: seven consecutive days give the column heads.
const WEEKDAYS = Array.from({ length: 7 }, (_, i) => {
  const d = new Date(Date.UTC(2023, 0, 1 + i));
  return {
    en: EN_WEEKDAY.format(d).toUpperCase(),
    ta: TA_WEEKDAY.format(d),
    taShort: TA_WEEKDAY_SHORT.format(d),
  };
});

export function matchesFilter(
  d: MonthCalendarDay,
  f: TamilFilter,
  muhurtham: ReadonlySet<string>,
): boolean {
  if (f === "muhurtham") return muhurtham.has(d.date);
  if (f === "kari") return !!d.tamil.kari_naal;
  return d.markers.some((m) => VIRATHAM.has(m));
}

/**
 * Tamil wall-calendar month grid (#108): Gregorian date, Tamil date, sunrise
 * tithi and nakshatra, observance labels, Kari Naal and a festival picture
 * per cell. Same roving-tabindex keyboard model as `MonthlyCalendar`.
 */
export function TamilMonthGrid({
  data,
  selected,
  today,
  loading,
  onSelect,
  muhurtham,
  filters,
  festivalName,
}: {
  data: MonthCalendarResponse | null;
  selected: string;
  today: string;
  loading: boolean;
  onSelect: (iso: string) => void;
  muhurtham: ReadonlySet<string>;
  filters: ReadonlySet<TamilFilter>;
  festivalName: (f: { id: string; name: string }) => string;
}) {
  const a = useAstro();
  const markerLabel = useMarkerLabel();
  const { gridRef, onKeyDown } = useGridKeyboard(selected, onSelect, data);

  const days = data?.days ?? [];
  const weeks = useMemo(() => {
    const out: MonthCalendarDay[][] = [];
    for (let i = 0; i < days.length; i += 7) out.push(days.slice(i, i + 7));
    return out;
  }, [days]);

  const labelsOf = (d: MonthCalendarDay) => [
    ...[...d.festivals]
      .sort((x, y) => Number(y.major) - Number(x.major))
      .map((f) => ({ key: f.id, text: festivalName(f), ...FESTIVAL_STYLE })),
    ...d.markers.map((m) => ({ key: m, text: markerLabel(m), ...MARKER_STYLE[m] })),
  ];

  const cellLabel = (d: MonthCalendarDay): string =>
    [
      TA_FULL.format(utcNoon(d.date)),
      `${d.tamil.month.ta} ${d.tamil.date}`,
      a.tithi(d.tithi.name),
      a.nakshatra(d.nakshatra.name),
      ...labelsOf(d).map((l) => l.text),
      muhurtham.has(d.date) ? TA.muhurtham : null,
      d.tamil.kari_naal ? TA.kari : null,
    ]
      .filter(Boolean)
      .join(", ");

  return (
    <div
      ref={gridRef}
      role="grid"
      aria-busy={loading}
      onKeyDown={onKeyDown}
      data-testid="calendar-month"
      className={loading ? "opacity-60 transition-opacity" : "transition-opacity"}
    >
      <div role="row" className="grid grid-cols-7 gap-1 sm:gap-2 mb-1 sm:mb-2">
        {WEEKDAYS.map((w, i) => (
          <div
            key={i}
            role="columnheader"
            aria-label={w.ta}
            className="px-1 py-1 text-center sm:text-start truncate"
            style={{ color: i === 0 ? "var(--tc-red)" : "var(--ink)" }}
          >
            <span className="sm:hidden text-tiny font-semibold">{w.taShort}</span>
            <span className="hidden sm:inline text-tiny font-medium opacity-80 me-1">{w.en}</span>
            <span className="hidden sm:inline text-mini font-semibold">{w.ta}</span>
          </div>
        ))}
      </div>
      {weeks.length === 0 && (
        <div className="h-64 grid place-items-center text-meta text-ink-soft">{TA.loading}</div>
      )}
      {weeks.map((week, wi) => (
        <div role="row" key={wi} className="grid grid-cols-7 gap-1 sm:gap-2 mb-1 sm:mb-2">
          {week.map((d) => {
            const isSelected = d.date === selected;
            const isToday = d.date === today;
            const isMuhurtham = muhurtham.has(d.date);
            const art = cellArt(d, isMuhurtham);
            const labels = labelsOf(d);
            const shown = labels.slice(0, 2);
            const dimmed =
              filters.size > 0 && ![...filters].some((f) => matchesFilter(d, f, muhurtham));
            return (
              <div role="gridcell" key={d.date} aria-selected={isSelected} className="min-w-0">
                <button
                  type="button"
                  data-date={d.date}
                  data-testid={`calendar-day-${d.date}`}
                  tabIndex={isSelected ? 0 : -1}
                  aria-label={cellLabel(d)}
                  aria-current={isToday ? "date" : undefined}
                  onClick={() => onSelect(d.date)}
                  className={[
                    "relative w-full h-full min-h-[4rem] sm:min-h-[7rem] lg:min-h-[8rem]",
                    "rounded-lg border p-1 sm:p-2 text-start flex flex-col overflow-hidden",
                    "transition-[opacity,box-shadow] hover:shadow-[var(--shadow-lift)]",
                    "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--tc-blue)]",
                    isSelected ? "tc-selected" : "",
                    d.in_month ? (dimmed ? "opacity-35" : "") : "opacity-40",
                  ].join(" ")}
                  style={{
                    borderColor: isSelected
                      ? undefined
                      : isToday
                        ? "var(--tc-gold)"
                        : "var(--tc-line)",
                    background: isSelected
                      ? undefined
                      : d.weekday === 0
                        ? "var(--tc-sunday)"
                        : "var(--tc-card)",
                  }}
                >
                  {isToday && (
                    <span
                      className="hidden sm:block self-center -mt-1 mb-0.5 rounded-full px-2 text-[11px] font-semibold leading-5 whitespace-nowrap"
                      style={{ background: "var(--tc-gold)", color: "#fff" }}
                    >
                      ★ {TA.today} • {TA.todayEn.toUpperCase()}
                    </span>
                  )}
                  <span className="flex flex-col sm:flex-row sm:items-start sm:justify-between sm:gap-1">
                    <span
                      className="num font-bold leading-none text-base sm:text-2xl"
                      style={{
                        color: isToday
                          ? "var(--tc-gold-text)"
                          : d.weekday === 0
                            ? "var(--tc-red)"
                            : "var(--ink)",
                      }}
                    >
                      {d.day}
                    </span>
                    {d.tamil.date === 1 ? (
                      <span
                        className="num self-start rounded-md px-1 sm:px-1.5 text-[10px] sm:text-mini font-semibold leading-tight truncate"
                        style={{ background: "var(--tc-green-soft)", color: "var(--tc-green)" }}
                      >
                        <span className="hidden sm:inline">{d.tamil.month.ta} </span>1
                      </span>
                    ) : (
                      <span
                        className="num text-[11px] sm:text-meta font-semibold leading-none pt-0.5"
                        style={{ color: "var(--tc-green)" }}
                      >
                        {d.tamil.date}
                      </span>
                    )}
                  </span>
                  <span className="hidden sm:block mt-1.5 text-mini font-semibold text-ink leading-tight truncate">
                    {a.tithi(bareTithi(d.tithi.name))}
                  </span>
                  <span className="hidden sm:block text-tiny text-ink-soft leading-tight truncate">
                    {a.nakshatra(d.nakshatra.name)}
                  </span>
                  <span
                    className={[
                      "hidden sm:flex mt-auto pt-1 flex-col gap-0.5 min-w-0 relative z-10",
                      art ? "pe-11 lg:pe-14" : "",
                    ].join(" ")}
                  >
                    {shown.map((l) => (
                      <span
                        key={l.key}
                        className="text-[11px] leading-tight truncate text-ink-soft"
                      >
                        <span aria-hidden="true" className="me-0.5" style={{ color: l.color }}>
                          {l.symbol}
                        </span>
                        {l.text}
                      </span>
                    ))}
                    {labels.length > shown.length && (
                      <span className="text-[11px] leading-tight text-ink-muted num">
                        +{labels.length - shown.length}
                      </span>
                    )}
                    {isMuhurtham && (
                      <span className="text-[11px] leading-tight truncate text-ink-soft">
                        <span
                          aria-hidden="true"
                          className="me-0.5"
                          style={{ color: MUHURTHAM_STYLE.color }}
                        >
                          {MUHURTHAM_STYLE.symbol}
                        </span>
                        {TA.muhurtham}
                      </span>
                    )}
                    {d.tamil.kari_naal && (
                      <span className="text-[11px] leading-tight truncate text-ink-soft">
                        <span
                          aria-hidden="true"
                          className="me-0.5"
                          style={{ color: KARI_STYLE.color }}
                        >
                          {KARI_STYLE.symbol}
                        </span>
                        {TA.kari}
                      </span>
                    )}
                  </span>
                  {/* Phones: symbols only. */}
                  <span
                    aria-hidden="true"
                    className="sm:hidden mt-auto flex flex-wrap gap-x-0.5 text-[10px] leading-none"
                  >
                    {d.markers.map((m) => (
                      <span key={m} style={{ color: MARKER_STYLE[m].color }}>
                        {MARKER_STYLE[m].symbol}
                      </span>
                    ))}
                    {d.festivals.length > 0 && (
                      <span style={{ color: FESTIVAL_STYLE.color }}>{FESTIVAL_STYLE.symbol}</span>
                    )}
                    {isMuhurtham && (
                      <span style={{ color: MUHURTHAM_STYLE.color }}>{MUHURTHAM_STYLE.symbol}</span>
                    )}
                    {d.tamil.kari_naal && (
                      <span style={{ color: KARI_STYLE.color }}>{KARI_STYLE.symbol}</span>
                    )}
                  </span>
                  {art && (
                    <img
                      src={art}
                      alt=""
                      loading="lazy"
                      decoding="async"
                      width={64}
                      height={64}
                      className="hidden sm:block pointer-events-none absolute bottom-0.5 end-0.5 w-11 h-11 lg:w-14 lg:h-14 object-contain"
                    />
                  )}
                </button>
              </div>
            );
          })}
        </div>
      ))}
    </div>
  );
}

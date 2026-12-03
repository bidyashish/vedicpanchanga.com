import { useEffect, useMemo, useRef } from "react";
import type { KeyboardEvent } from "react";

import { useI18n } from "@/i18n";
import { useAstro } from "@/i18n/astro";
import { localeFor } from "@/lib/format";
import type { MonthCalendarDay, MonthCalendarResponse } from "@/types/api";
import {
  FESTIVAL_STYLE,
  MARKER_STYLE,
  addDays,
  bareTithi,
  useMarkerLabel,
  utcNoon,
} from "@/components/calendar/markers";

const KEY_STEP: Record<string, number> = {
  ArrowUp: -7,
  ArrowDown: 7,
  PageUp: -28,
  PageDown: 28,
};

/**
 * Sunday-to-Saturday month grid. Every cell is a button showing the civil
 * day, the Tamil date, the sunrise tithi and nakshatra and the observance
 * symbols. Arrow keys move the selection (roving tabindex), so the whole
 * grid is one tab stop.
 */
export function MonthlyCalendar({
  data,
  monthIso,
  selected,
  today,
  loading,
  onSelect,
  onPrevMonth,
  onNextMonth,
  festivalName,
}: {
  data: MonthCalendarResponse | null;
  /** Any date inside the month on screen; drives the heading while loading. */
  monthIso: string;
  selected: string;
  today: string;
  loading: boolean;
  onSelect: (iso: string) => void;
  onPrevMonth: () => void;
  onNextMonth: () => void;
  festivalName: (f: { id: string; name: string }) => string;
}) {
  const { t, lang } = useI18n();
  const a = useAstro();
  const markerLabel = useMarkerLabel();
  const gridRef = useRef<HTMLDivElement>(null);
  const refocus = useRef(false);

  const fmt = useMemo(() => {
    const l = localeFor(lang);
    return {
      month: new Intl.DateTimeFormat(l, { month: "long", year: "numeric", timeZone: "UTC" }),
      weekdayShort: new Intl.DateTimeFormat(l, { weekday: "short", timeZone: "UTC" }),
      weekdayLong: new Intl.DateTimeFormat(l, { weekday: "long", timeZone: "UTC" }),
      full: new Intl.DateTimeFormat(l, {
        weekday: "long",
        day: "numeric",
        month: "long",
        year: "numeric",
        timeZone: "UTC",
      }),
    };
  }, [lang]);

  // 2023-01-01 was a Sunday: seven consecutive days give the column heads.
  const weekdays = useMemo(
    () =>
      Array.from({ length: 7 }, (_, i) => {
        const d = new Date(Date.UTC(2023, 0, 1 + i));
        return { short: fmt.weekdayShort.format(d), long: fmt.weekdayLong.format(d) };
      }),
    [fmt],
  );

  const days = data?.days ?? [];
  const weeks = useMemo(() => {
    const out: MonthCalendarDay[][] = [];
    for (let i = 0; i < days.length; i += 7) out.push(days.slice(i, i + 7));
    return out;
  }, [days]);

  // Tamil months the Gregorian month straddles, e.g. "Karthigai - Margazhi".
  const tamilMonths = useMemo(() => {
    const seen: { id: number; en: string; ta: string }[] = [];
    for (const d of days) {
      if (d.in_month && !seen.some((m) => m.id === d.tamil.month.id)) seen.push(d.tamil.month);
    }
    return seen.map((m) => (lang === "en" ? `${m.ta} · ${m.en}` : m.ta)).join(" - ");
  }, [days, lang]);

  // After a keyboard move the newly selected cell takes focus, including when
  // the move crossed into another month and the grid was re-fetched.
  useEffect(() => {
    if (!refocus.current) return;
    const el = gridRef.current?.querySelector<HTMLButtonElement>(`[data-date="${selected}"]`);
    if (el) {
      el.focus();
      refocus.current = false;
    }
  }, [selected, data]);

  const onKeyDown = (e: KeyboardEvent<HTMLDivElement>) => {
    // The grid mirrors in RTL, so the left arrow moves forward in time there.
    const forward = document.documentElement.dir === "rtl" ? "ArrowLeft" : "ArrowRight";
    const back = forward === "ArrowLeft" ? "ArrowRight" : "ArrowLeft";
    const step = KEY_STEP[e.key] ?? (e.key === forward ? 1 : e.key === back ? -1 : 0);
    if (!step) return;
    e.preventDefault();
    refocus.current = true;
    onSelect(addDays(selected, step));
  };

  const cellLabel = (d: MonthCalendarDay): string =>
    [
      fmt.full.format(utcNoon(d.date)),
      a.tithi(d.tithi.name),
      a.nakshatra(d.nakshatra.name),
      ...d.markers.map(markerLabel),
      ...d.festivals.map(festivalName),
    ].join(", ");

  return (
    <section className="card p-2 sm:p-4" data-testid="calendar-month">
      <div className="flex items-center justify-between gap-2 mb-2 sm:mb-3">
        <button
          type="button"
          className="btn-ghost px-3"
          onClick={onPrevMonth}
          aria-label={t("calendar_prev_month")}
          data-testid="calendar-month-prev"
        >
          <span aria-hidden="true" className="rtl:-scale-x-100 inline-block">
            ‹
          </span>
        </button>
        <div className="text-center min-w-0">
          <h3 className="heading-section" data-testid="calendar-month-title" aria-live="polite">
            {fmt.month.format(utcNoon(monthIso))}
          </h3>
          {tamilMonths && <p className="text-mini text-ink-soft truncate">{tamilMonths}</p>}
        </div>
        <button
          type="button"
          className="btn-ghost px-3"
          onClick={onNextMonth}
          aria-label={t("calendar_next_month")}
          data-testid="calendar-month-next"
        >
          <span aria-hidden="true" className="rtl:-scale-x-100 inline-block">
            ›
          </span>
        </button>
      </div>

      <div
        ref={gridRef}
        role="grid"
        aria-label={fmt.month.format(utcNoon(monthIso))}
        aria-busy={loading}
        onKeyDown={onKeyDown}
        className={loading ? "opacity-60 transition-opacity" : "transition-opacity"}
      >
        <div role="row" className="grid grid-cols-7 gap-px sm:gap-1 mb-1">
          {weekdays.map((w, i) => (
            <div
              key={i}
              role="columnheader"
              aria-label={w.long}
              className="table-head text-center py-1 truncate"
              style={i === 0 ? { color: "var(--danger)" } : undefined}
            >
              {w.short}
            </div>
          ))}
        </div>
        {weeks.length === 0 && (
          <div className="h-64 grid place-items-center text-meta text-ink-soft">
            {t("calendar_loading")}
          </div>
        )}
        {weeks.map((week, wi) => (
          <div role="row" key={wi} className="grid grid-cols-7 gap-px sm:gap-1 mb-px sm:mb-1">
            {week.map((d) => {
              const isSelected = d.date === selected;
              const isToday = d.date === today;
              const hasMajor = d.festivals.some((f) => f.major);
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
                      "w-full h-full min-h-[3.6rem] sm:min-h-[5.5rem] rounded-sm border p-1 sm:p-1.5 text-start",
                      "flex flex-col gap-0.5 transition-colors focus-visible:outline-2 focus-visible:outline-offset-1",
                      isSelected
                        ? "border-[var(--primary)] bg-parchment-100 ring-1 ring-[var(--primary)]"
                        : "border-parchment-200 bg-parchment-50 hover:bg-parchment-100",
                      d.in_month ? "" : "opacity-45",
                    ].join(" ")}
                  >
                    <span className="flex items-start justify-between gap-1">
                      <span
                        className={[
                          "num text-lead font-semibold leading-none",
                          isToday
                            ? "rounded-full px-1.5 py-0.5 text-white bg-[var(--primary)]"
                            : d.weekday === 0
                              ? "text-[var(--danger)]"
                              : "text-ink",
                        ].join(" ")}
                      >
                        {d.day}
                      </span>
                      <span
                        className="num text-mini font-medium leading-none pt-0.5"
                        style={{ color: "var(--accent-sun)" }}
                      >
                        {d.tamil.date}
                      </span>
                    </span>
                    <span className="hidden sm:block text-mini text-ink-soft leading-tight truncate">
                      {a.tithi(bareTithi(d.tithi.name))}
                    </span>
                    <span className="hidden sm:block text-mini text-ink-muted leading-tight truncate">
                      {a.nakshatra(d.nakshatra.name)}
                    </span>
                    <span
                      className="mt-auto flex flex-wrap gap-x-0.5 text-[11px] sm:text-mini leading-none"
                      aria-hidden="true"
                    >
                      {d.markers.map((m) => (
                        <span key={m} style={{ color: MARKER_STYLE[m].color }}>
                          {MARKER_STYLE[m].symbol}
                        </span>
                      ))}
                      {d.festivals.length > 0 && (
                        <span style={{ color: FESTIVAL_STYLE.color, opacity: hasMajor ? 1 : 0.55 }}>
                          {FESTIVAL_STYLE.symbol}
                        </span>
                      )}
                    </span>
                  </button>
                </div>
              );
            })}
          </div>
        ))}
      </div>
    </section>
  );
}

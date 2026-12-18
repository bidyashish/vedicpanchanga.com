import { useEffect, useMemo, useRef, useState } from "react";
import type { ReactNode } from "react";

import { useI18n } from "@/i18n";
import { MandalaLoader } from "@/components/common/MandalaLoader";
import { RasiPalan, SpecificationsPanel } from "@/components/calendar/CalendarSidebar";
import { DailyPanchangam } from "@/components/calendar/DailyPanchangam";
import { addMonths, utcNoon } from "@/components/calendar/markers";
import { TamilMonthGrid } from "@/components/calendar/tamil/TamilMonthGrid";
import {
  AuspiciousDaysCard,
  CautionCard,
  FastingCard,
  TamilLegend,
} from "@/components/calendar/tamil/TamilSidebar";
import {
  KARI_STYLE,
  MUHURTHAM_STYLE,
  TA,
  type TamilFilter,
} from "@/components/calendar/tamil/strings";
import { findMuhurtas } from "@/lib/api";
import type {
  LocationChoice,
  MonthCalendarDay,
  MonthCalendarResponse,
  MuhurtaResult,
  PanchangData,
} from "@/types/api";

const TA_MONTH = new Intl.DateTimeFormat("ta-IN", {
  month: "long",
  year: "numeric",
  timeZone: "UTC",
});

const FILTERS: { id: TamilFilter; label: string; symbol: string; color: string }[] = [
  { id: "muhurtham", label: TA.muhurtham, ...MUHURTHAM_STYLE },
  { id: "viratham", label: TA.viratham, symbol: "★", color: "var(--tc-gold)" },
  { id: "kari", label: TA.kari, ...KARI_STYLE },
];

const pad2 = (n: number) => String(n).padStart(2, "0");

/**
 * `/ta/calendar`: the Tamil wall-calendar layout requested in #108 (bilingual
 * headings, Tamil date per cell, festival pictures, wedding-muhurtham and
 * Kari Naal cards). State and the month / day fetches stay in `CalendarPage`;
 * this view only adds the month's marriage-muhurtham scan.
 */
export function TamilCalendarView({
  date,
  setDate,
  today,
  loc,
  month,
  monthLoading,
  day,
  dayLoading,
  selectedCell,
  error,
  controls,
  dayTitle,
  panchangUrl,
  festivalName,
}: {
  date: string;
  setDate: (iso: string) => void;
  today: string;
  loc: LocationChoice;
  month: MonthCalendarResponse | null;
  monthLoading: boolean;
  day: PanchangData | null;
  dayLoading: boolean;
  selectedCell?: MonthCalendarDay;
  error: string | null;
  controls: ReactNode;
  dayTitle: string;
  panchangUrl: string;
  festivalName: (f: { id: string; name: string }) => string;
}) {
  const { t, href } = useI18n();
  const year = +date.slice(0, 4);
  const monthNo = +date.slice(5, 7);
  const monthOnScreen = month && month.year === year && month.month === monthNo ? month : null;

  // Marriage muhurtham for the month: same scanner and thresholds as the
  // /marriage-muhurat-<year> landing pages, for the chosen place.
  const [muhurtham, setMuhurtham] = useState<MuhurtaResult[] | null>(null);
  const [muhurthamFor, setMuhurthamFor] = useState("");
  const [muhurthamFailed, setMuhurthamFailed] = useState(false);
  const muhurthamKey = `${year}-${monthNo}|${loc.latitude}|${loc.longitude}|${loc.timezone ?? ""}`;
  const muhurthamReq = useRef(0);
  const lastKey = useRef("");
  useEffect(() => {
    if (lastKey.current === muhurthamKey) return;
    lastKey.current = muhurthamKey;
    const id = ++muhurthamReq.current;
    const last = new Date(Date.UTC(year, monthNo, 0)).getUTCDate();
    setMuhurthamFailed(false);
    findMuhurtas({
      purpose: "marriage",
      start_date: `${year}-${pad2(monthNo)}-01`,
      end_date: `${year}-${pad2(monthNo)}-${pad2(last)}`,
      latitude: loc.latitude,
      longitude: loc.longitude,
      timezone: loc.timezone,
      birth_rashi_id: null,
      birth_nakshatra_id: null,
      min_score: 60,
      limit: 40,
    })
      .then((res) => {
        if (id !== muhurthamReq.current) return;
        const days = res.muhurtas
          .filter((m) => m.muhurta_window)
          .sort((a, b) => a.date.localeCompare(b.date));
        setMuhurtham(days);
        setMuhurthamFor(muhurthamKey);
      })
      .catch(() => {
        if (id !== muhurthamReq.current) return;
        setMuhurtham([]);
        setMuhurthamFor(muhurthamKey);
        setMuhurthamFailed(true);
      });
  }, [muhurthamKey, year, monthNo, loc]);

  const muhurthamReady = muhurthamFor === muhurthamKey;
  const muhurthamDates = useMemo(
    () => new Set(muhurthamReady && muhurtham ? muhurtham.map((m) => m.date) : []),
    [muhurtham, muhurthamReady],
  );

  const [filters, setFilters] = useState<Set<TamilFilter>>(() => new Set());
  const toggle = (f: TamilFilter) =>
    setFilters((prev) => {
      const next = new Set(prev);
      if (next.has(f)) next.delete(f);
      else next.add(f);
      return next;
    });

  // Tamil months the Gregorian month straddles, e.g. "கார்த்திகை - மார்கழி".
  const tamilMonths = useMemo(() => {
    const seen: string[] = [];
    for (const d of monthOnScreen?.days ?? []) {
      if (d.in_month && !seen.includes(d.tamil.month.ta)) seen.push(d.tamil.month.ta);
    }
    return seen.join(" - ");
  }, [monthOnScreen]);
  const tamilYear = day?.tamil_calendar?.tamil_year.name_ta;
  const subtitle = [tamilYear, tamilMonths].filter(Boolean).join(" • ");

  return (
    <section
      data-testid="calendar-view"
      className="tamil-cal mt-3 sm:mt-4 mb-8 rounded-xl p-2 sm:p-4 space-y-3"
      style={{ background: "var(--tc-bg)" }}
    >
      <header className="tc-card p-3 sm:p-4 grid grid-cols-1 lg:grid-cols-3 gap-3 items-center">
        <div className="flex items-center gap-3 min-w-0">
          <span
            aria-hidden="true"
            className="grid place-items-center w-10 h-10 shrink-0 rounded-lg"
            style={{ background: "var(--indigo-soft)", color: "var(--tc-blue)" }}
          >
            <svg
              viewBox="0 0 24 24"
              width="22"
              height="22"
              fill="none"
              stroke="currentColor"
              strokeWidth="1.8"
            >
              <rect x="3.5" y="5" width="17" height="15" rx="2" />
              <path d="M3.5 9.5h17M8 3v4M16 3v4" strokeLinecap="round" />
            </svg>
          </span>
          <h1 className="text-title font-bold text-ink leading-tight">
            {TA.title} <span className="font-semibold text-ink-soft">• {TA.titleEn}</span>
          </h1>
        </div>

        <div className="text-center min-w-0">
          <div className="flex items-center justify-center gap-2">
            <button
              type="button"
              className="btn-ghost px-2.5"
              onClick={() => setDate(addMonths(date, -1))}
              aria-label={t("calendar_prev_month")}
              data-testid="calendar-month-prev"
            >
              <span aria-hidden="true">‹</span>
            </button>
            <p
              className="text-heading font-bold min-w-0 truncate"
              style={{ color: "var(--tc-blue)" }}
              data-testid="calendar-month-title"
              aria-live="polite"
            >
              {TA_MONTH.format(utcNoon(date))}
            </p>
            <button
              type="button"
              className="btn-ghost px-2.5"
              onClick={() => setDate(addMonths(date, 1))}
              aria-label={t("calendar_next_month")}
              data-testid="calendar-month-next"
            >
              <span aria-hidden="true">›</span>
            </button>
          </div>
          {subtitle && <p className="text-mini text-ink-soft truncate">{subtitle}</p>}
          <button
            type="button"
            className="mt-1.5 inline-flex items-center gap-1 rounded-full border px-3 py-1 text-mini font-medium text-ink hover:shadow-[var(--shadow-lift)] disabled:opacity-60"
            style={{ borderColor: "var(--tc-line)", background: "var(--tc-card)" }}
            onClick={() => setDate(today)}
            disabled={date === today}
            data-testid="calendar-today-pill"
          >
            {TA.today} ({TA.todayEn})
          </button>
        </div>

        <div
          role="group"
          aria-label={TA.filters}
          className="flex flex-wrap justify-center lg:justify-end gap-1.5"
          data-testid="calendar-filters"
        >
          {FILTERS.map((f) => {
            const on = filters.has(f.id);
            return (
              <button
                key={f.id}
                type="button"
                aria-pressed={on}
                onClick={() => toggle(f.id)}
                data-testid={`calendar-filter-${f.id}`}
                className="inline-flex items-center gap-1 rounded-full border px-3 py-1 text-mini font-medium text-ink transition-colors"
                style={{
                  borderColor: on ? f.color : "var(--tc-line)",
                  background: on ? "var(--tc-amber-soft)" : "var(--tc-card)",
                  boxShadow: on ? `0 0 0 1px ${f.color}` : undefined,
                }}
              >
                <span aria-hidden="true" style={{ color: f.color }}>
                  {f.symbol}
                </span>
                {f.label}
              </button>
            );
          })}
        </div>
      </header>

      <div className="tc-card p-3 sm:p-4">{controls}</div>

      {error && (
        <div className="tc-card p-4 text-meta" style={{ color: "var(--danger)" }} role="alert">
          {error}
        </div>
      )}

      <div className="grid grid-cols-1 xl:grid-cols-12 gap-3 xl:gap-4 items-start">
        <div className="xl:col-span-8 space-y-3 min-w-0">
          <div className="tc-card p-1.5 sm:p-3">
            <TamilMonthGrid
              data={month}
              selected={date}
              today={today}
              loading={monthLoading}
              onSelect={setDate}
              muhurtham={muhurthamDates}
              filters={filters}
              festivalName={festivalName}
            />
          </div>

          {day ? (
            <div className={dayLoading ? "opacity-60 transition-opacity" : "transition-opacity"}>
              <DailyPanchangam
                data={day}
                day={selectedCell}
                title={dayTitle}
                festivalName={festivalName}
              />
              <p className="mt-3 text-center">
                <a
                  className="btn-ghost inline-flex"
                  href={panchangUrl}
                  data-testid="calendar-full-panchang"
                >
                  {t("calendar_full_panchang")}
                </a>
              </p>
            </div>
          ) : (
            !error && (
              <div className="tc-card p-10 grid place-items-center">
                <MandalaLoader />
              </div>
            )
          )}
        </div>

        <aside className="xl:col-span-4 space-y-3 min-w-0" data-testid="calendar-sidebar">
          <AuspiciousDaysCard
            days={muhurthamFailed ? null : muhurthamReady ? muhurtham : null}
            loading={!muhurthamReady}
            failed={muhurthamFailed}
            onSelect={setDate}
            moreHref={href("/muhurta?purpose=marriage")}
          />
          {monthOnScreen && (
            <>
              <FastingCard data={monthOnScreen} onSelect={setDate} festivalName={festivalName} />
              <CautionCard days={monthOnScreen.days} onSelect={setDate} />
              <TamilLegend markers={monthOnScreen.markers} />
            </>
          )}
          {day && <RasiPalan data={day} />}
          {monthOnScreen && (
            <SpecificationsPanel place={loc.place_name} location={monthOnScreen.location} />
          )}
        </aside>
      </div>
    </section>
  );
}

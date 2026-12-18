import { useEffect, useMemo, useRef, useState } from "react";

import { useI18n } from "@/i18n";
import { CitySearch } from "@/components/common/CitySearch";
import { MandalaLoader } from "@/components/common/MandalaLoader";
import { DatePicker } from "@/components/ui/date-picker";
import {
  MonthlySummary,
  RasiPalan,
  SpecificationsPanel,
  SymbolLegend,
} from "@/components/calendar/CalendarSidebar";
import { DailyPanchangam } from "@/components/calendar/DailyPanchangam";
import { MonthlyCalendar } from "@/components/calendar/MonthlyCalendar";
import { TamilCalendarView } from "@/components/calendar/tamil/TamilCalendarView";
import { addDays, addMonths, utcNoon } from "@/components/calendar/markers";
import { fetchMonthCalendar, fetchPanchang } from "@/lib/api";
import { localeFor, todayISOInTz } from "@/lib/format";
import { parseDate, readSearch, round4, shareUrlFor } from "@/lib/urlState";
import type { LocationChoice, MonthCalendarResponse, PanchangData } from "@/types/api";

// Same range as the festival engine behind the month grid.
const MIN_DATE = "1900-01-01";
const MAX_DATE = "2100-12-31";
const clampDate = (iso: string) => (iso < MIN_DATE ? MIN_DATE : iso > MAX_DATE ? MAX_DATE : iso);

/**
 * Unified daily / monthly calendar (#108). One selected date drives both
 * halves: the month grid comes from `GET /api/month-calendar` (one request
 * per month), the day panel from the same `GET /api/get-panchang` the
 * Panchang page uses, so the two pages can never disagree.
 */
export function CalendarPage({ defaultLocation }: { defaultLocation: LocationChoice }) {
  const { t, lang } = useI18n();

  const [loc, setLoc] = useState<LocationChoice>(defaultLocation);
  const [date, setDateRaw] = useState<string>(
    () =>
      parseDate(readSearch().get("date")) ?? todayISOInTz(defaultLocation.timezone ?? undefined),
  );
  const setDate = (iso: string) => setDateRaw(clampDate(iso));

  const [month, setMonth] = useState<MonthCalendarResponse | null>(null);
  const [monthLoading, setMonthLoading] = useState(false);
  const [day, setDay] = useState<PanchangData | null>(null);
  const [dayLoading, setDayLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const year = +date.slice(0, 4);
  const monthNo = +date.slice(5, 7);

  // Month grid: refetched only when the month or the place changes. The key
  // guard swallows StrictMode's duplicate effect; the counter drops stale replies.
  const monthKey = useRef("");
  const monthReq = useRef(0);
  useEffect(() => {
    const key = `${year}-${monthNo}|${loc.latitude}|${loc.longitude}|${loc.timezone ?? ""}`;
    if (monthKey.current === key) return;
    monthKey.current = key;
    const id = ++monthReq.current;
    setMonthLoading(true);
    setError(null);
    fetchMonthCalendar({
      year,
      month: monthNo,
      latitude: loc.latitude,
      longitude: loc.longitude,
      timezone: loc.timezone,
    })
      .then((res) => {
        if (id === monthReq.current) setMonth(res);
      })
      .catch((e: Error) => {
        if (id !== monthReq.current) return;
        setError(e.message || t("calendar_error"));
        setMonth(null);
      })
      .finally(() => {
        if (id === monthReq.current) setMonthLoading(false);
      });
  }, [year, monthNo, loc, t]);

  const dayKey = useRef("");
  const dayReq = useRef(0);
  useEffect(() => {
    const key = `${date}|${loc.latitude}|${loc.longitude}|${loc.timezone ?? ""}`;
    if (dayKey.current === key) return;
    dayKey.current = key;
    const id = ++dayReq.current;
    setDayLoading(true);
    fetchPanchang({
      latitude: loc.latitude,
      longitude: loc.longitude,
      date,
      timezone: loc.timezone,
    })
      .then((res) => {
        if (id === dayReq.current) setDay(res);
      })
      .catch((e: Error) => {
        if (id !== dayReq.current) return;
        setError(e.message || t("calendar_error"));
        setDay(null);
      })
      .finally(() => {
        if (id === dayReq.current) setDayLoading(false);
      });
  }, [date, loc, t]);

  const tz = month?.location.timezone ?? day?.location.timezone ?? loc.timezone ?? undefined;
  const today = todayISOInTz(tz);

  const longDate = useMemo(
    () =>
      new Intl.DateTimeFormat(localeFor(lang), {
        weekday: "long",
        day: "numeric",
        month: "long",
        year: "numeric",
        timeZone: "UTC",
      }),
    [lang],
  );

  const festivalName = (f: { id: string; name: string }): string => {
    const key = `fest_${f.id}`;
    return t(key) === key ? f.name : t(key);
  };

  // The grid stays on screen while the next month loads, so match by date.
  const selectedCell = month?.days.find((d) => d.date === date);
  const monthOnScreen = month && month.year === year && month.month === monthNo ? month : null;
  const dayOnScreen = day && day.date === date ? day : null;

  const panchangUrl = shareUrlFor("/", {
    date,
    lat: round4(loc.latitude),
    lon: round4(loc.longitude),
    tz: tz ?? null,
    place: loc.place_name,
  });

  const controls = (
    <div className="grid grid-cols-1 md:grid-cols-12 gap-3 items-end">
      <div className="md:col-span-6">
        <label className="field-label">{t("date")}</label>
        <div className="flex items-stretch gap-1.5" data-testid="calendar-date-nav">
          <button
            type="button"
            className="btn-ghost px-3"
            onClick={() => setDate(addDays(date, -1))}
            disabled={date <= MIN_DATE}
            aria-label={t("calendar_prev_day")}
            data-testid="calendar-day-prev"
          >
            <span aria-hidden="true" className="rtl:-scale-x-100 inline-block">
              ‹
            </span>
          </button>
          <div className="flex-1 min-w-0">
            <DatePicker
              value={date}
              onChange={setDate}
              minYear={1900}
              maxYear={2100}
              testIdPrefix="calendar-date"
            />
          </div>
          <button
            type="button"
            className="btn-ghost px-3"
            onClick={() => setDate(addDays(date, 1))}
            disabled={date >= MAX_DATE}
            aria-label={t("calendar_next_day")}
            data-testid="calendar-day-next"
          >
            <span aria-hidden="true" className="rtl:-scale-x-100 inline-block">
              ›
            </span>
          </button>
          <button
            type="button"
            className="btn-ghost px-3"
            onClick={() => setDate(today)}
            disabled={date === today}
            data-testid="calendar-today"
          >
            {t("festivals_today")}
          </button>
        </div>
      </div>
      <div className="md:col-span-6">
        <label className="field-label">{t("place")}</label>
        <CitySearch
          value={loc.place_name}
          onSelect={(p) => setLoc({ ...p, timezone: null })}
          testIdPrefix="calendar-city"
        />
      </div>
    </div>
  );

  if (lang === "ta") {
    return (
      <TamilCalendarView
        date={date}
        setDate={setDate}
        today={today}
        loc={loc}
        month={month}
        monthLoading={monthLoading}
        day={dayOnScreen}
        dayLoading={dayLoading}
        selectedCell={selectedCell}
        error={error}
        controls={controls}
        dayTitle={longDate.format(utcNoon(date))}
        panchangUrl={panchangUrl}
        festivalName={festivalName}
      />
    );
  }

  return (
    <section data-testid="calendar-view" className="pt-3 sm:pt-4 pb-8 space-y-3">
      <div className="card p-3 sm:p-4 lg:p-5">
        <p className="eyebrow-accent">{t("calendar_eyebrow")}</p>
        <h1 className="heading-page mt-0.5">{t("calendar_title")}</h1>
        <p className="text-meta text-ink-soft mt-1">{t("calendar_subtitle")}</p>

        <div className="mt-4">{controls}</div>
      </div>

      {error && (
        <div className="card p-4 text-meta" style={{ color: "var(--danger)" }} role="alert">
          {error}
        </div>
      )}

      <div className="grid grid-cols-1 xl:grid-cols-12 gap-3 xl:gap-4 items-start">
        <div className="xl:col-span-8 space-y-3 min-w-0">
          <MonthlyCalendar
            data={month}
            monthIso={date}
            selected={date}
            today={today}
            loading={monthLoading}
            onSelect={setDate}
            onPrevMonth={() => setDate(addMonths(date, -1))}
            onNextMonth={() => setDate(addMonths(date, 1))}
            festivalName={festivalName}
          />

          {dayOnScreen ? (
            <div className={dayLoading ? "opacity-60 transition-opacity" : "transition-opacity"}>
              <DailyPanchangam
                data={dayOnScreen}
                day={selectedCell}
                title={longDate.format(utcNoon(date))}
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
              <div className="card p-10 grid place-items-center">
                <MandalaLoader />
              </div>
            )
          )}
        </div>

        <aside className="xl:col-span-4 space-y-3 min-w-0" data-testid="calendar-sidebar">
          {dayOnScreen && <RasiPalan data={dayOnScreen} />}
          {monthOnScreen && (
            <>
              <MonthlySummary data={monthOnScreen} onSelect={setDate} festivalName={festivalName} />
              <SymbolLegend markers={monthOnScreen.markers} />
              <SpecificationsPanel place={loc.place_name} location={monthOnScreen.location} />
            </>
          )}
        </aside>
      </div>
    </section>
  );
}

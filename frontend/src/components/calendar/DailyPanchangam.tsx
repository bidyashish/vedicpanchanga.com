import { useI18n } from "@/i18n";
import { useAstro } from "@/i18n/astro";
import { KeyValueGrid } from "@/components/panchang/KeyValueGrid";
import { PanchangLimbsSection } from "@/components/panchang/PanchangLimbsSection";
import { Section } from "@/components/panchang/Section";
import { SunMoonSection } from "@/components/panchang/SunMoonSection";
import { TimeBand } from "@/components/panchang/TimeBand";
import {
  FESTIVAL_STYLE,
  MARKER_STYLE,
  chandrashtamaSign,
  useMarkerLabel,
} from "@/components/calendar/markers";
import { formatTimeWithDate } from "@/lib/format";
import type { MonthCalendarDay, MuhurtaWindow, PanchangData } from "@/types/api";

/** Several windows under one heading (Dur Muhurtam, Saturn Hora). */
function WindowList({
  title,
  windows,
  color,
  tz,
  refDate,
  testId,
}: {
  title: string;
  windows: MuhurtaWindow[];
  color: string;
  tz?: string;
  refDate?: string;
  testId?: string;
}) {
  return (
    <div
      data-testid={testId}
      className="rounded-sm px-3 py-2.5 border border-s-[3px] border-parchment-200 bg-parchment-50"
      style={{ borderInlineStartColor: color }}
    >
      <p className="eyebrow-lg" style={{ color }}>
        {title}
      </p>
      {windows.length === 0 && <p className="value-strong num mt-0.5">-</p>}
      {windows.map((w, i) => (
        <p key={i} className="value-strong num mt-0.5">
          {`${formatTimeWithDate(w.start, tz, refDate)} - ${formatTimeWithDate(w.end, tz, refDate)}`}
        </p>
      ))}
    </div>
  );
}

/**
 * Full panchang of the selected day. The date summary and the timings block
 * are specific to the calendar page; Sun & Moon and the five limbs reuse the
 * sections of the Panchang page so both pages always agree.
 */
export function DailyPanchangam({
  data,
  day,
  title,
  festivalName,
}: {
  data: PanchangData;
  /** The matching month-grid cell, for its markers and festivals. */
  day?: MonthCalendarDay;
  title: string;
  festivalName: (f: { id: string; name: string }) => string;
}) {
  const { t, lang, arrow } = useI18n();
  const a = useAstro();
  const markerLabel = useMarkerLabel();
  const tz = data.location.timezone;
  const refDate = data.date;
  const at = (iso?: string) => formatTimeWithDate(iso, tz, refDate);

  const tamil = data.tamil_calendar;
  const tamilValue = tamil
    ? lang === "en"
      ? `${tamil.tamil_month.ta} ${tamil.tamil_date}, ${tamil.tamil_year.name_ta} (${tamil.tamil_month.en} ${tamil.tamil_date}, ${tamil.tamil_year.name_en})`
      : `${tamil.tamil_month.ta} ${tamil.tamil_date}, ${tamil.tamil_year.name_ta}`
    : "-";

  // A sign or pada that changes during the day is listed with its end time.
  const moonSigns = data.rashi_nakshatra.moonsign_sequence ?? [];
  const moonSignValue = moonSigns
    .map((s, i) =>
      i < moonSigns.length - 1
        ? `${a.sign(s.rashi ?? "")} (${t("upto").replace("{0}", at(s.ends_at))})`
        : a.sign(s.rashi ?? ""),
    )
    .join(` ${arrow} `);
  const padas = data.rashi_nakshatra.moon_nakshatra_padas ?? [];
  const padaValue = padas[0] ? `${a.nakshatra(padas[0].nakshatra ?? "")} · ${padas[0].pada}` : "-";

  const dur = data.inauspicious_timings.dur_muhurtam ?? [];
  const saturnHoras = [...(data.hora?.day ?? []), ...(data.hora?.night ?? [])].filter(
    (h) => h.name === "Saturn",
  );

  return (
    <div className="space-y-3" data-testid="calendar-daily">
      <Section title={title} subtitle={a.vara(data.vara.sanskrit)} testId="calendar-day-summary">
        {day && (day.markers.length > 0 || day.festivals.length > 0) && (
          <div className="flex flex-wrap gap-2 mb-3" data-testid="calendar-day-observances">
            {day.festivals.map((f) => (
              <span key={f.id} className="tag">
                <span aria-hidden="true" style={{ color: FESTIVAL_STYLE.color }}>
                  {FESTIVAL_STYLE.symbol}
                </span>
                {festivalName(f)}
              </span>
            ))}
            {day.markers.map((m) => (
              <span key={m} className="tag">
                <span aria-hidden="true" style={{ color: MARKER_STYLE[m].color }}>
                  {MARKER_STYLE[m].symbol}
                </span>
                {markerLabel(m)}
              </span>
            ))}
          </div>
        )}
        <KeyValueGrid
          rows={[
            { label: t("tamil_calendar_title"), value: tamilValue },
            { label: t("lunar_shaka"), value: a.num(data.lunar_month.shaka_samvat) },
            { label: t("limb_paksha"), value: a.paksha(data.panchang.paksha) },
            { label: t("rashi_moonsign"), value: moonSignValue || "-" },
            { label: t("rashi_nak_pada"), value: padaValue },
            {
              label: t("calendar_chandrashtama"),
              value: moonSigns
                .map((s) => a.sign(chandrashtamaSign(s.rashi ?? "")))
                .join(` ${arrow} `),
            },
          ]}
        />
      </Section>

      <SunMoonSection data={data} tz={tz} refDate={refDate} />
      <PanchangLimbsSection data={data} tz={tz} refDate={refDate} />

      <Section title={t("calendar_timings_title")} testId="calendar-timings">
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2">
          <TimeBand
            title={t("muhurta_rahu_kalam")}
            window={data.inauspicious_timings.rahu_kalam}
            color="var(--danger)"
            tz={tz}
            refDate={refDate}
            testId="calendar-rahu"
          />
          <TimeBand
            title={t("muhurta_yamaganda")}
            window={data.inauspicious_timings.yamaganda}
            color="var(--danger)"
            tz={tz}
            refDate={refDate}
            testId="calendar-yama"
          />
          <TimeBand
            title={t("muhurta_gulika")}
            window={data.inauspicious_timings.gulika_kalam}
            color="var(--accent-amber)"
            tz={tz}
            refDate={refDate}
            testId="calendar-gulika"
          />
          <TimeBand
            title={t("muhurta_abhijit_full")}
            window={data.auspicious_timings.abhijit}
            color="var(--success)"
            emptyText={t("muhurta_abhijit_none")}
            tz={tz}
            refDate={refDate}
            testId="calendar-abhijit"
          />
          <WindowList
            title={t("muhurta_dur")}
            windows={dur}
            color="var(--danger)"
            tz={tz}
            refDate={refDate}
            testId="calendar-dur"
          />
          <WindowList
            title={`${t("hora_title")} · ${a.planet("Saturn")}`}
            windows={saturnHoras}
            color="var(--accent-moon)"
            tz={tz}
            refDate={refDate}
            testId="calendar-sani-hora"
          />
        </div>
      </Section>
    </div>
  );
}

import { useI18n } from "@/i18n";
import { useAstro } from "@/i18n/astro";
import { KeyValueGrid } from "@/components/panchang/KeyValueGrid";
import { Section } from "@/components/panchang/Section";
import {
  FESTIVAL_STYLE,
  MARKER_STYLE,
  SIGN_ORDER,
  chandrashtamaSign,
  useMarkerLabel,
} from "@/components/calendar/markers";
import { formatTimeWithDate } from "@/lib/format";
import type { MonthCalendarResponse, PanchangData } from "@/types/api";

type FestivalName = (f: { id: string; name: string }) => string;

/** Dates of every observance in the month on screen, tappable to select. */
export function MonthlySummary({
  data,
  onSelect,
  festivalName,
}: {
  data: MonthCalendarResponse;
  onSelect: (iso: string) => void;
  festivalName: FestivalName;
}) {
  const { t } = useI18n();
  const markerLabel = useMarkerLabel();
  const days = data.days.filter((d) => d.in_month);
  const rows = data.markers
    .map((m) => ({ m, hits: days.filter((d) => d.markers.includes(m)) }))
    .filter((r) => r.hits.length > 0);
  const festivals = days.flatMap((d) => d.festivals.map((f) => ({ d, f })));

  return (
    <Section title={t("calendar_summary_title")} testId="calendar-summary">
      <ul className="space-y-1.5">
        {rows.map(({ m, hits }) => (
          <li key={m} className="flex items-baseline justify-between gap-3">
            <span className="text-meta text-ink-soft">
              <span aria-hidden="true" className="me-1.5" style={{ color: MARKER_STYLE[m].color }}>
                {MARKER_STYLE[m].symbol}
              </span>
              {markerLabel(m)}
            </span>
            <span className="flex flex-wrap justify-end gap-1">
              {hits.map((d) => (
                <button
                  key={d.date}
                  type="button"
                  className="tag num hover:bg-parchment-100"
                  onClick={() => onSelect(d.date)}
                >
                  {d.day}
                </button>
              ))}
            </span>
          </li>
        ))}
      </ul>
      {festivals.length > 0 && (
        <>
          <p className="eyebrow mt-4 mb-1.5">{t("nav_festivals")}</p>
          <ul className="space-y-1">
            {festivals.map(({ d, f }) => (
              <li key={`${d.date}-${f.id}`}>
                <button
                  type="button"
                  className="w-full flex items-baseline gap-2 text-start text-meta hover:underline"
                  onClick={() => onSelect(d.date)}
                >
                  <span className="num font-semibold text-ink w-6 shrink-0 text-end">{d.day}</span>
                  <span className={f.major ? "text-ink font-medium" : "text-ink-soft"}>
                    {festivalName(f)}
                  </span>
                </button>
              </li>
            ))}
          </ul>
        </>
      )}
    </Section>
  );
}

export function SymbolLegend({ markers }: { markers: MonthCalendarResponse["markers"] }) {
  const { t } = useI18n();
  const markerLabel = useMarkerLabel();
  return (
    <Section title={t("calendar_legend_title")} testId="calendar-legend">
      <ul className="grid grid-cols-2 gap-x-4 gap-y-1.5 text-meta text-ink-soft">
        {markers.map((m) => (
          <li key={m} className="flex items-baseline gap-1.5 min-w-0">
            <span aria-hidden="true" style={{ color: MARKER_STYLE[m].color }}>
              {MARKER_STYLE[m].symbol}
            </span>
            <span className="truncate">{markerLabel(m)}</span>
          </li>
        ))}
        <li className="flex items-baseline gap-1.5 min-w-0">
          <span aria-hidden="true" style={{ color: FESTIVAL_STYLE.color }}>
            {FESTIVAL_STYLE.symbol}
          </span>
          <span className="truncate">{t("nav_festivals")}</span>
        </li>
      </ul>
      <p className="meta mt-3">{t("calendar_legend_note")}</p>
    </Section>
  );
}

export function SpecificationsPanel({
  place,
  location,
}: {
  place: string;
  location: MonthCalendarResponse["location"];
}) {
  const { t } = useI18n();
  return (
    <Section title={t("calendar_specs_title")} testId="calendar-specs">
      <KeyValueGrid
        rows={[
          { label: t("place"), value: place },
          { label: t("timezone"), value: location.timezone },
          { label: t("ayanamsa"), value: t("cal_lahiri_ayanamsa") },
        ]}
      />
      <p className="meta mt-3">{t("calendar_specs_note")}</p>
    </Section>
  );
}

/**
 * Moon strength for each birth sign on the selected day (Chandrabalam and
 * Chandrashtama). Computed from the Moon's sign; it is not a written forecast.
 */
export function RasiPalan({ data }: { data: PanchangData }) {
  const { t } = useI18n();
  const a = useAstro();
  const tz = data.location.timezone;
  const segments = data.chandrabalam?.segments ?? [];
  return (
    <Section
      title={t("calendar_rasi_title")}
      subtitle={t("calendar_rasi_sub")}
      testId="calendar-rasi"
    >
      <div className="space-y-4">
        {segments.map((seg, i) => {
          const good = new Set(seg.good_rashis.map((r) => r.rashi));
          const avoid = chandrashtamaSign(seg.rashi);
          const until =
            i === segments.length - 1
              ? t("balam_next_sunrise")
              : t("upto").replace("{0}", formatTimeWithDate(seg.ends_at, tz, data.date));
          return (
            <div key={i}>
              <p className="eyebrow num mb-1.5">
                {t("rashi_moonsign")}: {a.sign(seg.rashi)} · {until}
              </p>
              <ul className="grid grid-cols-2 gap-1.5">
                {SIGN_ORDER.map((sign) => {
                  const state = sign === avoid ? "avoid" : good.has(sign) ? "good" : "plain";
                  const color =
                    state === "avoid"
                      ? "var(--danger)"
                      : state === "good"
                        ? "var(--success)"
                        : "var(--ink-muted)";
                  return (
                    <li
                      key={sign}
                      data-state={state}
                      className="flex items-center justify-between gap-2 rounded-sm border border-parchment-200 bg-parchment-50 px-2 py-1.5 min-w-0"
                    >
                      <span className="text-meta font-medium text-ink truncate">
                        {a.sign(sign)}
                      </span>
                      <span className="text-mini shrink-0" style={{ color }}>
                        {state === "avoid"
                          ? t("calendar_chandrashtama")
                          : t(`calendar_rasi_${state}`)}
                      </span>
                    </li>
                  );
                })}
              </ul>
            </div>
          );
        })}
      </div>
    </Section>
  );
}

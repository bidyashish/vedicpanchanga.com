import type { ReactNode } from "react";

import { useI18n } from "@/i18n";
import {
  FESTIVAL_STYLE,
  MARKER_STYLE,
  useMarkerLabel,
  utcNoon,
} from "@/components/calendar/markers";
import { KARI_STYLE, MUHURTHAM_STYLE, TA, VIRATHAM } from "@/components/calendar/tamil/strings";
import type { MonthCalendarDay, MonthCalendarResponse, MuhurtaResult } from "@/types/api";

const TA_DAY_MONTH = new Intl.DateTimeFormat("ta-IN", {
  day: "numeric",
  month: "short",
  timeZone: "UTC",
});

type FestivalName = (f: { id: string; name: string }) => string;

function Card({
  title,
  titleEn,
  tone,
  testId,
  children,
}: {
  title: string;
  titleEn: string;
  tone?: "cream";
  testId: string;
  children: ReactNode;
}) {
  return (
    <section
      className="tc-card p-3 sm:p-4"
      data-testid={testId}
      style={
        tone === "cream"
          ? { background: "var(--tc-cream)", borderColor: "var(--tc-gold)" }
          : undefined
      }
    >
      <h2 className="text-meta font-semibold text-ink mb-2">
        {title} <span className="font-normal text-ink-soft">• {titleEn}</span>
      </h2>
      {children}
    </section>
  );
}

function DayButton({
  d,
  onSelect,
  children,
}: {
  d: { date: string };
  onSelect: (iso: string) => void;
  children?: ReactNode;
}) {
  return (
    <button
      type="button"
      className="num hover:underline focus-visible:underline"
      onClick={() => onSelect(d.date)}
    >
      {children ?? +d.date.slice(8)}
    </button>
  );
}

/** Marriage-muhurtham days of the month, split by paksha. */
export function AuspiciousDaysCard({
  days,
  loading,
  failed,
  onSelect,
  moreHref,
}: {
  days: MuhurtaResult[] | null;
  loading: boolean;
  failed: boolean;
  onSelect: (iso: string) => void;
  moreHref: string;
}) {
  const { t } = useI18n();
  const by = (paksha: string) => (days ?? []).filter((m) => m.paksha.startsWith(paksha));
  const rows = [
    { label: TA.valarpirai, list: by("Shukla") },
    { label: TA.theipirai, list: by("Krishna") },
  ];
  return (
    <Card
      title={TA.auspiciousTitle}
      titleEn={TA.auspiciousTitleEn}
      tone="cream"
      testId="calendar-muhurtham"
    >
      {failed ? (
        <p className="text-mini" style={{ color: "var(--danger)" }}>
          {t("calendar_error")}
        </p>
      ) : days === null || loading ? (
        <p className="text-mini text-ink-soft">{TA.loading}</p>
      ) : days.length === 0 ? (
        <p className="text-mini text-ink-soft">{TA.noMuhurtham}</p>
      ) : (
        <ul className="space-y-1 text-meta text-ink">
          {rows
            .filter((r) => r.list.length > 0)
            .map((r) => (
              <li key={r.label}>
                <span className="text-ink-soft">{r.label}: </span>
                {r.list.map((m, i) => (
                  <span key={m.date}>
                    {i > 0 && ", "}
                    <DayButton d={m} onSelect={onSelect} />
                  </span>
                ))}
              </li>
            ))}
        </ul>
      )}
      <p className="text-tiny text-ink-muted mt-2">
        {TA.muhurthamNote}{" "}
        <a className="underline" href={moreHref}>
          {TA.muhurthamMore}
        </a>
      </p>
    </Card>
  );
}

/** Vratham markers and festivals of the month in date order. */
export function FastingCard({
  data,
  onSelect,
  festivalName,
}: {
  data: MonthCalendarResponse;
  onSelect: (iso: string) => void;
  festivalName: FestivalName;
}) {
  const markerLabel = useMarkerLabel();
  const rows = data.days
    .filter((d) => d.in_month)
    .flatMap((d) => [
      ...d.markers
        .filter((m) => VIRATHAM.has(m))
        .map((m) => ({ d, key: m, text: markerLabel(m), ...MARKER_STYLE[m] })),
      ...d.festivals.map((f) => ({
        d,
        key: f.id,
        text: festivalName(f),
        ...FESTIVAL_STYLE,
        major: f.major,
      })),
    ]);
  return (
    <Card title={TA.fastingTitle} titleEn={TA.fastingTitleEn} testId="calendar-summary">
      <ul className="space-y-1">
        {rows.map((r) => (
          <li key={`${r.d.date}-${r.key}`}>
            <button
              type="button"
              className="w-full flex items-baseline gap-2 text-start text-meta hover:underline"
              onClick={() => onSelect(r.d.date)}
            >
              <span
                aria-hidden="true"
                className="w-4 shrink-0 text-center"
                style={{ color: r.color }}
              >
                {r.symbol}
              </span>
              <span className="num text-ink-soft shrink-0">
                {TA_DAY_MONTH.format(utcNoon(r.d.date))}:
              </span>
              <span className={"major" in r && r.major ? "text-ink font-medium" : "text-ink"}>
                {r.text}
              </span>
            </button>
          </li>
        ))}
      </ul>
    </Card>
  );
}

export function CautionCard({
  days,
  onSelect,
}: {
  days: MonthCalendarDay[];
  onSelect: (iso: string) => void;
}) {
  const kari = days.filter((d) => d.in_month && d.tamil.kari_naal);
  const month = kari.length ? TA_DAY_MONTH.formatToParts(utcNoon(kari[0].date)) : [];
  const monthName = month.find((p) => p.type === "month")?.value ?? "";
  return (
    <Card title={TA.cautionTitle} titleEn={TA.cautionTitleEn} testId="calendar-kari">
      {kari.length === 0 ? (
        <p className="text-mini text-ink-soft">{TA.noKari}</p>
      ) : (
        <div
          className="rounded-md border-s-4 px-3 py-2"
          style={{ background: "var(--tc-amber-soft)", borderColor: "var(--tc-gold)" }}
        >
          <p className="text-meta font-semibold" style={{ color: "var(--tc-gold-text)" }}>
            {monthName}{" "}
            {kari.map((d, i) => (
              <span key={d.date}>
                {i > 0 && ", "}
                <DayButton d={d} onSelect={onSelect} />
              </span>
            ))}
          </p>
          <p className="text-tiny text-ink-soft mt-0.5">{TA.cautionNote}</p>
        </div>
      )}
    </Card>
  );
}

export function TamilLegend({ markers }: { markers: MonthCalendarResponse["markers"] }) {
  const { t } = useI18n();
  const markerLabel = useMarkerLabel();
  const items = [
    { key: "muhurtham", text: TA.muhurtham, ...MUHURTHAM_STYLE },
    { key: "kari", text: TA.kari, ...KARI_STYLE },
    { key: "festival", text: TA.festival, ...FESTIVAL_STYLE },
    ...markers.map((m) => ({ key: m, text: markerLabel(m), ...MARKER_STYLE[m] })),
  ];
  return (
    <Card title={TA.legendTitle} titleEn={TA.legendTitleEn} testId="calendar-legend">
      <ul className="grid grid-cols-2 gap-x-3 gap-y-1.5 text-mini text-ink-soft">
        {items.map((it) => (
          <li key={it.key} className="flex items-baseline gap-1.5 min-w-0">
            <span aria-hidden="true" style={{ color: it.color }}>
              {it.symbol}
            </span>
            <span className="truncate">{it.text}</span>
          </li>
        ))}
      </ul>
      <p className="text-tiny text-ink-muted mt-3">{t("calendar_legend_note")}</p>
    </Card>
  );
}

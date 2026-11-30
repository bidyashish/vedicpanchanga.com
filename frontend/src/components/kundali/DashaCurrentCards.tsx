import { ArrowRight } from "lucide-react";
import { useId } from "react";

import { DatePicker } from "@/components/ui/date-picker";
import { useI18n } from "@/i18n";
import { MAX_LEVEL, type Period } from "@/lib/dasha";
import { PlanetIcon, showsTime, useDashaFormat } from "./DashaParts";

interface Props {
  /** Periods running on the reference date, Mahadasha first (empty when
   * the date is outside the chart's cycle). */
  path: Period[];
  refDate: string;
  onRefDateChange: (iso: string) => void;
  minYear: number;
  maxYear: number;
  timezone?: string;
}

/** The five periods running on the "As on" date, as connected cards. */
export function DashaCurrentCards({
  path,
  refDate,
  onRefDateChange,
  minYear,
  maxYear,
  timezone,
}: Props) {
  const { t } = useI18n();
  const f = useDashaFormat(timezone);
  const headingId = useId();

  return (
    <section className="card min-w-0 p-3 sm:p-4" aria-labelledby={headingId}>
      <div className="mb-3 flex flex-wrap items-center justify-between gap-x-4 gap-y-2">
        <div className="flex flex-wrap items-center gap-2">
          <h4 id={headingId} className="label-strong">
            {t("dasha_current_title")}
          </h4>
          {path.length > 0 && (
            <span className="inline-flex items-center gap-1.5 rounded-full border border-leaf/50 bg-leaf/15 px-2 py-0.5 text-mini font-medium text-ink">
              <span aria-hidden="true" className="h-2 w-2 rounded-full bg-leaf" />
              {t("dasha_active")}
            </span>
          )}
        </div>
        <div className="flex items-center gap-2">
          <span className="label">{t("dasha_as_on")}</span>
          <div className="w-44">
            <DatePicker
              value={refDate}
              onChange={onRefDateChange}
              testIdPrefix="dasha-as-on"
              minYear={minYear}
              maxYear={maxYear}
            />
          </div>
        </div>
      </div>

      {path.length === 0 ? (
        <p className="meta" role="status">
          {t("dasha_out_of_range")}
        </p>
      ) : (
        <ol className="flex items-stretch gap-1 overflow-x-auto p-1" data-testid="dasha-current">
          {path.map((p, i) => {
            const level = i + 1;
            const isDeepest = level === MAX_LEVEL;
            return (
              <li key={level} className="flex min-w-36 flex-1 items-center gap-1">
                <div
                  className={[
                    "h-full flex-1 rounded-lg border p-2.5",
                    isDeepest
                      ? "border-leaf/50 bg-leaf/10"
                      : "border-parchment-200 bg-parchment-100",
                  ].join(" ")}
                >
                  <div className="text-mini text-ink-soft">{f.levelName(level)}</div>
                  <div className="mt-1 flex items-center gap-2">
                    <PlanetIcon lord={p.lord} large />
                    <span className="text-lg font-semibold leading-tight text-ink">
                      {f.planet(p.lord)}
                    </span>
                  </div>
                  <div className="num mt-2 text-mini text-ink-soft tabular-nums">
                    <div className="whitespace-nowrap">{f.date(p.start)} -</div>
                    <div className="whitespace-nowrap">{f.date(p.end)}</div>
                    {showsTime(level) && (
                      <div>
                        {f.time(p.start)} - {f.time(p.end)}
                      </div>
                    )}
                  </div>
                  <div className="num mt-1 text-mini font-semibold text-ink">
                    {f.duration(p.years)}
                  </div>
                </div>
                {!isDeepest && (
                  <ArrowRight
                    className="h-4 w-4 shrink-0 text-ink-muted rtl:rotate-180"
                    aria-hidden="true"
                  />
                )}
              </li>
            );
          })}
        </ol>
      )}
    </section>
  );
}

import { useId } from "react";

import { useI18n } from "@/i18n";
import type { MahadashaNode } from "@/lib/dasha";
import { FOCUS_RING, LordName, useDashaFormat, type NakLords } from "./DashaParts";

interface Props {
  mahadashas: MahadashaNode[];
  selected: number;
  activeIndex: number | undefined;
  onSelect: (index: number) => void;
  nakLords?: NakLords;
  timezone?: string;
}

/** The nine Mahadashas: a sidebar when there is room, a horizontally
 * scrolling selector otherwise. */
export function DashaMahadashaList({
  mahadashas,
  selected,
  activeIndex,
  onSelect,
  nakLords,
  timezone,
}: Props) {
  const { t } = useI18n();
  const f = useDashaFormat(timezone);
  const headingId = useId();

  return (
    <section className="card min-w-0 p-3" aria-labelledby={headingId}>
      <h4 id={headingId} className="label-strong mb-2 px-1">
        {t("dasha_periods_title")} <span className="num">({mahadashas.length})</span>
      </h4>
      <ul className="relative flex gap-2 overflow-x-auto p-1 @4xl:flex-col @4xl:overflow-visible">
        {mahadashas.map((md, i) => {
          const isSelected = i === selected;
          const isActive = i === activeIndex;
          return (
            <li key={`${md.lord}-${md.start}`} className="shrink-0 @4xl:shrink">
              <button
                type="button"
                data-testid={`dasha-md-${i}`}
                aria-pressed={isSelected}
                onClick={() => onSelect(i)}
                className={[
                  "flex min-h-11 w-full min-w-44 items-center gap-2 rounded-lg border px-2.5 py-2 text-start transition-colors",
                  FOCUS_RING,
                  isSelected
                    ? "border-saffron bg-saffron/10"
                    : "border-parchment-200 hover:bg-parchment-100",
                ].join(" ")}
              >
                <span className="min-w-0 flex-1">
                  <span className="flex items-center gap-1.5">
                    <span className="font-semibold text-ink">
                      <LordName lord={md.lord} nakLords={nakLords} />
                    </span>
                    {isActive && (
                      <>
                        <span
                          aria-hidden="true"
                          className="inline-block h-2 w-2 shrink-0 rounded-full bg-leaf"
                        />
                        <span className="sr-only">({t("dasha_active")})</span>
                      </>
                    )}
                    <span className="num ms-auto shrink-0 rounded-md bg-parchment-100 px-1.5 py-0.5 text-mini font-semibold text-ink-soft">
                      {f.duration(md.years)}
                    </span>
                  </span>
                  <span className="num block whitespace-nowrap text-mini text-ink-soft tabular-nums">
                    {f.date(md.start)} - {f.date(md.end)}
                  </span>
                </span>
              </button>
            </li>
          );
        })}
      </ul>
    </section>
  );
}

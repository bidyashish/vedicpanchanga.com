import { ChevronRight } from "lucide-react";

import { useI18n } from "@/i18n";
import { MAX_LEVEL, childPeriods, statusOf, type MahadashaNode, type Period } from "@/lib/dasha";
import {
  FOCUS_RING,
  LevelBadge,
  LordName,
  StatusBadge,
  showsTime,
  useDashaFormat,
  type NakLords,
} from "./DashaParts";

interface Row {
  period: Period;
  path: number[];
  siblings: Period[];
}

interface Props {
  mahadashas: MahadashaNode[];
  selected: number;
  /** Keys (`pathKey`) of the expanded rows. */
  expanded: ReadonlySet<string>;
  onToggle: (key: string) => void;
  /** Reference instant, UTC ms. */
  at: number;
  /** Houses per dasha lord, from the chart engine. */
  benefitHouses?: Record<string, number[]>;
  nakLords?: NakLords;
  /** Birth instant, UTC ms; enables the "Age at Start" column. */
  birth?: number;
  timezone?: string;
}

export const pathKey = (path: number[]) => path.join(".");

/** Flatten the selected Mahadasha's branch into table rows. Children are
 * generated only for expanded rows. */
function visibleRows(
  mahadashas: MahadashaNode[],
  selected: number,
  expanded: ReadonlySet<string>,
): Row[] {
  const rows: Row[] = [];
  const visit = (period: Period, path: number[], siblings: Period[]) => {
    rows.push({ period, path, siblings });
    if (path.length >= MAX_LEVEL || !expanded.has(pathKey(path))) return;
    const children = childPeriods(mahadashas, path, period);
    children.forEach((child, i) => visit(child, [...path, i], children));
  };
  if (mahadashas[selected]) visit(mahadashas[selected], [selected], mahadashas);
  return rows;
}

const HEAD = "px-2 py-2 text-start text-mini font-semibold whitespace-nowrap text-ink-soft";
// The seven-column table needs about 900px (more in Tamil / Russian);
// below that each row stacks its details under the name instead.
const WIDE_ONLY = "hidden @4xl:table-cell";
const CELL = `${WIDE_ONLY} num px-2 py-2 align-middle text-start whitespace-nowrap tabular-nums`;

/** Expandable five-level hierarchy for the selected Mahadasha. */
export function DashaTree({
  mahadashas,
  selected,
  expanded,
  onToggle,
  at,
  benefitHouses,
  nakLords,
  birth,
  timezone,
}: Props) {
  const { t } = useI18n();
  const f = useDashaFormat(timezone);
  const rows = visibleRows(mahadashas, selected, expanded);

  return (
    <section className="card @container min-w-0 overflow-x-auto p-1 sm:p-2">
      <table className="w-full border-collapse text-start" data-testid="dasha-tree">
        <caption className="sr-only">{t("dasha_tree_caption")}</caption>
        <thead>
          <tr className="border-b border-parchment-200">
            <th scope="col" className={HEAD}>
              {t("dasha_col_level")}
            </th>
            <th scope="col" className={`${HEAD} ${WIDE_ONLY}`}>
              {t("dasha_from")}
            </th>
            <th scope="col" className={`${HEAD} ${WIDE_ONLY}`}>
              {t("dasha_to")}
            </th>
            <th scope="col" className={`${HEAD} ${WIDE_ONLY}`}>
              {t("dasha_duration")}
            </th>
            {birth !== undefined && (
              <th scope="col" className={`${HEAD} ${WIDE_ONLY}`}>
                {t("dasha_age")}
              </th>
            )}
            {benefitHouses && (
              <th scope="col" className={`${HEAD} ${WIDE_ONLY}`}>
                {t("dasha_benefit_bhavas")}
              </th>
            )}
            <th scope="col" className={HEAD}>
              {t("dasha_status")}
            </th>
          </tr>
        </thead>
        <tbody className="text-meta">
          {rows.map(({ period, path, siblings }) => {
            const level = path.length;
            const key = pathKey(path);
            const status = statusOf(siblings, path[level - 1], level, at);
            const isOpen = expanded.has(key);
            const houses = benefitHouses?.[period.lord]?.join(" | ") ?? "-";
            const withTime = showsTime(level);
            const name = (
              <>
                <LevelBadge level={level} />
                <span className="font-semibold text-ink">
                  {f.levelName(level)} - <LordName lord={period.lord} nakLords={nakLords} />
                </span>
              </>
            );
            return (
              <tr
                key={key}
                data-testid={`dasha-row-${key}`}
                aria-current={status === "current" ? "true" : undefined}
                className={[
                  "border-b border-parchment-200 last:border-0",
                  status === "current" ? "bg-leaf/10" : "",
                ].join(" ")}
              >
                <th scope="row" className="p-0 text-start font-normal">
                  <div className="flex items-stretch">
                    {path.slice(1).map((_, depth) => (
                      <span
                        key={depth}
                        aria-hidden="true"
                        className="ms-3.5 w-1.5 shrink-0 border-s border-dotted border-parchment-300 @4xl:w-3"
                      />
                    ))}
                    <div className="min-w-0 flex-1 px-1 py-1">
                      {level < MAX_LEVEL ? (
                        <button
                          type="button"
                          aria-expanded={isOpen}
                          onClick={() => onToggle(key)}
                          className={`flex min-h-9 w-full items-center gap-2 rounded-md px-1 text-start hover:bg-parchment-100 ${FOCUS_RING}`}
                        >
                          <ChevronRight
                            aria-hidden="true"
                            className={[
                              "h-4 w-4 shrink-0 text-ink-muted transition-transform",
                              isOpen ? "rotate-90" : "rtl:rotate-180",
                            ].join(" ")}
                          />
                          {name}
                        </button>
                      ) : (
                        <div className="flex min-h-9 items-center gap-2 px-1">
                          <span className="w-4 shrink-0" />
                          {name}
                        </div>
                      )}
                      <div className="num px-1 ps-7 pb-1 text-mini text-ink-soft tabular-nums @4xl:hidden">
                        <div>
                          {f.date(period.start)}
                          {withTime && <> {f.time(period.start)}</>} - {f.date(period.end)}
                          {withTime && <> {f.time(period.end)}</>}
                        </div>
                        <div>
                          {f.duration(period.years)}
                          {birth !== undefined && (
                            <>
                              {" · "}
                              <span className="whitespace-nowrap">
                                {t("dasha_age")}: {f.age(birth, period.start)}
                              </span>
                            </>
                          )}
                          {benefitHouses && (
                            <>
                              {" · "}
                              <span className="whitespace-nowrap">
                                {t("dasha_benefit_bhavas")}: {houses}
                              </span>
                            </>
                          )}
                        </div>
                      </div>
                    </div>
                  </div>
                </th>
                <td className={CELL}>
                  {f.date(period.start)}
                  {withTime && (
                    <div className="text-mini text-ink-soft">{f.time(period.start)}</div>
                  )}
                </td>
                <td className={CELL}>
                  {f.date(period.end)}
                  {withTime && <div className="text-mini text-ink-soft">{f.time(period.end)}</div>}
                </td>
                <td className={CELL}>{f.duration(period.years)}</td>
                {birth !== undefined && <td className={CELL}>{f.age(birth, period.start)}</td>}
                {benefitHouses && <td className={CELL}>{houses}</td>}
                <td className="px-2 py-2 align-middle text-start">
                  <StatusBadge status={status} />
                </td>
              </tr>
            );
          })}
        </tbody>
      </table>
      {nakLords && <p className="meta px-2 py-2">{t("dasha_nak_lord_note")}</p>}
    </section>
  );
}

import { useId, useMemo, useState } from "react";

import { useI18n } from "@/i18n";
import {
  MAX_LEVEL,
  activePath,
  buildMahadashas,
  isoDateInTz,
  parseUtc,
  periodsAlong,
  zonedNoon,
} from "@/lib/dasha";
import type { DashaPeriod, Mahadasha, Planet } from "@/types/api";
import { DashaCurrentCards } from "./DashaCurrentCards";
import { DashaMahadashaList } from "./DashaMahadashaList";
import { DashaTree, pathKey } from "./DashaTree";

interface Props {
  dasha: DashaPeriod[];
  dashaAntar?: Mahadasha[];
  /** Houses per dasha lord (`chart.dasha_benefit_houses`). */
  benefitHouses?: Record<string, number[]>;
  /** Chart planets: each dasha lord is shown with its nakshatra lord. */
  planets?: Planet[];
  /** Birth instant (`chart.birth.utc_time`) for the "Age at Start" column. */
  birthUtc?: string;
  /** Chart timezone: every date shown, and the "As on" date, is read in it. */
  timezone?: string;
}

/** Keys of the rows that must be open for `path` to be visible (L1-L4). */
function ancestorKeys(path: number[]): string[] {
  return path.slice(0, MAX_LEVEL - 1).map((_, i) => pathKey(path.slice(0, i + 1)));
}

/** Five-level Vimshottari Dasha viewer (#107): Mahadasha selector, the
 * periods running on a reference date, and an expandable hierarchy. */
export function DashaViewer({
  dasha,
  dashaAntar,
  benefitHouses,
  planets,
  birthUtc,
  timezone,
}: Props) {
  const { t } = useI18n();
  const headingId = useId();
  const mahadashas = useMemo(() => buildMahadashas(dasha, dashaAntar), [dasha, dashaAntar]);
  const nakLords = useMemo(
    () => planets && Object.fromEntries(planets.map((p) => [p.name, p.nakshatra_lord])),
    [planets],
  );
  const birth = birthUtc ? parseUtc(birthUtc) : undefined;

  // "Now" is fixed for the life of the component so statuses do not shift
  // under the reader; any other reference date is taken at local noon.
  const [now] = useState(() => Date.now());
  const today = isoDateInTz(now, timezone);
  const [refDate, setRefDate] = useState(today);
  const at = refDate === today ? now : zonedNoon(refDate, timezone);

  const active = useMemo(() => activePath(mahadashas, at), [mahadashas, at]);
  const [selected, setSelected] = useState(active[0] ?? 0);
  const [expanded, setExpanded] = useState(() => new Set(ancestorKeys(active)));

  // A new chart or reference date re-anchors the view on the running
  // branch. Rows the reader opened stay open unless the chart itself changed.
  const [anchor, setAnchor] = useState({ mahadashas, at });
  if (anchor.mahadashas !== mahadashas || anchor.at !== at) {
    const kept = anchor.mahadashas === mahadashas ? expanded : [];
    setAnchor({ mahadashas, at });
    setSelected(active[0] ?? 0);
    setExpanded(new Set([...kept, ...ancestorKeys(active)]));
  }

  if (!mahadashas.length) return null;

  const select = (index: number) => {
    setSelected(index);
    setExpanded((prev) => new Set(prev).add(pathKey([index])));
  };

  const toggle = (key: string) =>
    setExpanded((prev) => {
      const next = new Set(prev);
      if (!next.delete(key)) next.add(key);
      return next;
    });

  const yearOf = (ms: number) => Number(isoDateInTz(ms, timezone).slice(0, 4));

  return (
    <section data-testid="dasha-table" className="@container" aria-labelledby={headingId}>
      <h3 id={headingId} className="heading-section mb-3">
        {t("dasha_title")}
      </h3>
      <div className="grid items-start gap-4 @4xl:grid-cols-[17rem_minmax(0,1fr)]">
        <DashaMahadashaList
          mahadashas={mahadashas}
          selected={selected}
          activeIndex={active[0]}
          onSelect={select}
          nakLords={nakLords}
          timezone={timezone}
        />
        <div className="min-w-0 space-y-4">
          <DashaCurrentCards
            path={periodsAlong(mahadashas, active)}
            refDate={refDate}
            onRefDateChange={setRefDate}
            minYear={yearOf(mahadashas[0].start)}
            maxYear={yearOf(mahadashas[mahadashas.length - 1].end)}
            nakLords={nakLords}
            timezone={timezone}
          />
          <DashaTree
            mahadashas={mahadashas}
            selected={selected}
            expanded={expanded}
            onToggle={toggle}
            at={at}
            benefitHouses={benefitHouses}
            nakLords={nakLords}
            birth={birth}
            timezone={timezone}
          />
        </div>
      </div>
    </section>
  );
}

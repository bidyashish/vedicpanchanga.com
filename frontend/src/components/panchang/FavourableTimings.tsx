import { useI18n } from "@/i18n";
import { useAstro } from "@/i18n/astro";
import { formatTime, hoursToHM } from "@/lib/format";
import { useEventName } from "@/components/panchang/heatEventName";
import type { FavourableWindow, HeatCategory } from "@/lib/auspiciousHeatmap";

// "Favourable timings" list (issue #92 follow-up): the Good Time spans the
// auspicious-time planner finds by exclusion (the day minus the Inauspicious
// Windows, Tyajyam Avoidables and Special Avoidables), one row per rising
// Lagna and running Nakshatra, best ranked first with the favourable
// indicators that earned the rank. Shared by the panchang heatmap card and
// the Muhurta result cards so both pages read the same.

const CAT_COLOR: Record<HeatCategory, string> = {
  "highly-auspicious": "#1b5e20",
  auspicious: "#7cb342",
  neutral: "#8d6e00",
  inauspicious: "#ef6c00",
  "highly-inauspicious": "#b71c1c",
};

const CAT_LABEL_KEY: Record<HeatCategory, string> = {
  "highly-auspicious": "heat_cat_highly_auspicious",
  auspicious: "heat_cat_auspicious",
  neutral: "heat_cat_neutral",
  inauspicious: "heat_cat_inauspicious",
  "highly-inauspicious": "heat_cat_highly_inauspicious",
};

const iso = (ms: number) => new Date(ms).toISOString();

export function FavourableTimingsList({
  windows,
  tz,
  onSelectTime,
  testId = "favourable-timings",
}: {
  windows: FavourableWindow[];
  tz?: string;
  // When given, each row is a button that jumps the planner to that time.
  onSelectTime?: (ms: number) => void;
  testId?: string;
}) {
  const { t } = useI18n();
  const a = useAstro();
  const nameOf = useEventName();
  if (windows.length === 0)
    return (
      <p className="meta" data-testid={`${testId}-empty`}>
        {t("heat_fav_none")}
      </p>
    );
  return (
    <ul className="divide-y divide-parchment-200" data-testid={testId}>
      {windows.map((w) => {
        const color = CAT_COLOR[w.category];
        const inner = (
          <>
            <span className="min-w-0 truncate">
              <span className="text-mini num text-ink-soft me-1.5">{w.rank}.</span>
              <span className="font-serif text-ink">{w.lagna ? a.sign(w.lagna) : "-"}</span>
              {w.nakshatra && (
                <span className="text-meta text-ink-soft" data-testid={`${testId}-nakshatra`}>
                  {" "}
                  · {t("limb_nakshatra")}:{" "}
                  <span className="font-serif text-ink">{a.nakshatra(w.nakshatra)}</span>
                </span>
              )}
            </span>
            <span className="value num whitespace-nowrap">
              {formatTime(iso(w.startMs), tz)} - {formatTime(iso(w.endMs), tz)}
            </span>
            <span className="text-mini num text-ink-soft whitespace-nowrap">
              {hoursToHM((w.endMs - w.startMs) / 3_600_000)}
            </span>
            <span
              className="eyebrow-lg px-2 py-0.5 rounded-full whitespace-nowrap justify-self-start sm:justify-self-end"
              style={{ color, backgroundColor: `color-mix(in oklab, ${color} 16%, transparent)` }}
            >
              {t(CAT_LABEL_KEY[w.category])}
            </span>
            {w.indicators.length > 0 && (
              <span className="col-span-full text-mini text-ink-soft">
                {w.indicators
                  .map((h) => {
                    const name = nameOf(h);
                    return name ? `${t(h.labelKey)}: ${name}` : t(h.labelKey);
                  })
                  .join(", ")}
              </span>
            )}
          </>
        );
        const cls =
          "grid grid-cols-[1fr_auto] sm:grid-cols-[1fr_auto_4.5rem_auto] items-center gap-x-3 gap-y-0.5 py-1.5 w-full text-start";
        return (
          <li key={w.startMs} style={{ boxShadow: `inset 3px 0 0 ${color}` }} className="ps-3">
            {onSelectTime ? (
              <button
                type="button"
                onClick={() => onSelectTime(w.startMs)}
                className={`${cls} hover:bg-parchment-100/60 focus:outline-none focus-visible:ring-2 focus-visible:ring-saffron rounded-2xs`}
              >
                {inner}
              </button>
            ) : (
              <div className={cls}>{inner}</div>
            )}
          </li>
        );
      })}
    </ul>
  );
}

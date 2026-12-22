import { useI18n } from "@/i18n";
import { useAstro } from "@/i18n/astro";
import { FOCUS_RING } from "@/components/kundali/DashaParts";
import { isolateLtr } from "@/lib/format";
import { planetColor } from "@/lib/planets";
import type { DrishtiData, FriendshipCode, Friendships, Planet } from "@/types/api";

interface Props {
  planets: Planet[];
  ascendant: Planet;
  drishti?: DrishtiData;
  friendships?: Friendships;
  onSelectPlanet?: (abbr: string) => void;
}

type DignityLevel =
  | "exalted"
  | "moola"
  | "own"
  | "great_friend"
  | "friend"
  | "neutral"
  | "enemy"
  | "great_enemy"
  | "debilitated";

const DIGNITY_STYLE: Record<DignityLevel, { fg: string; bg: string }> = {
  exalted: { fg: "var(--success)", bg: "color-mix(in oklab, var(--success) 16%, transparent)" },
  moola: { fg: "var(--success)", bg: "color-mix(in oklab, var(--success) 12%, transparent)" },
  own: { fg: "var(--primary)", bg: "color-mix(in oklab, var(--primary) 14%, transparent)" },
  great_friend: {
    fg: "var(--primary)",
    bg: "color-mix(in oklab, var(--primary) 12%, transparent)",
  },
  friend: { fg: "var(--primary)", bg: "color-mix(in oklab, var(--primary) 10%, transparent)" },
  neutral: { fg: "var(--ink-soft)", bg: "color-mix(in oklab, var(--ink-soft) 12%, transparent)" },
  enemy: {
    fg: "var(--accent-amber)",
    bg: "color-mix(in oklab, var(--accent-amber) 16%, transparent)",
  },
  great_enemy: { fg: "var(--danger)", bg: "color-mix(in oklab, var(--danger) 12%, transparent)" },
  debilitated: { fg: "var(--danger)", bg: "color-mix(in oklab, var(--danger) 14%, transparent)" },
};

const FRIENDSHIP_TO_DIGNITY: Record<string, DignityLevel> = {
  GF: "great_friend",
  F: "friend",
  N: "neutral",
  E: "enemy",
  GE: "great_enemy",
};

function deriveDignity(p: Planet, friendships: Friendships | undefined): DignityLevel | null {
  if (p.abbr === "As" || p.abbr === "Lg") return null;
  if (p.exalted) return "exalted";
  if (p.moolatrikona) return "moola";
  if (p.own_sign) return "own";
  if (p.debilitated) return "debilitated";
  if (!friendships) return null;
  const comp = friendships.composite[p.name];
  if (!comp) return null;
  const code = comp[p.sign_lord] as FriendshipCode;
  return FRIENDSHIP_TO_DIGNITY[code] ?? null;
}

// The body column stays put while the other ten scroll sideways.
const STICKY = "sticky start-0 z-10 bg-parchment-50";

interface Badge {
  label: string;
  fg: string;
  bg: string;
}

function statusBadges(
  p: Planet,
  t: (k: string) => string,
  a: { planet: (n: string) => string },
): Badge[] {
  const out: Badge[] = [];
  const amber = "var(--accent-amber)";
  const amberBg = "color-mix(in oklab, var(--accent-amber) 16%, transparent)";
  const danger = "var(--danger)";
  const dangerBg = "color-mix(in oklab, var(--danger) 14%, transparent)";
  const success = "var(--success)";
  const successBg = "color-mix(in oklab, var(--success) 14%, transparent)";
  const primary = "var(--primary)";
  const primaryBg = "color-mix(in oklab, var(--primary) 14%, transparent)";

  if (p.retrograde) out.push({ label: t("pill_retrograde"), fg: amber, bg: amberBg });
  if (p.combust) out.push({ label: t("pill_combust"), fg: danger, bg: dangerBg });
  if (p.vargottama) out.push({ label: t("pd_vargottama"), fg: primary, bg: primaryBg });
  if (p.digbala) out.push({ label: t("pd_digbala"), fg: amber, bg: amberBg });
  if (p.pushkara_bhaga) out.push({ label: t("pd_pushkara_bhaga"), fg: success, bg: successBg });
  if (p.pushkara_navamsa) out.push({ label: t("pd_pushkara_navamsa"), fg: success, bg: successBg });
  if (p.neecha_bhanga) out.push({ label: t("pd_neecha_bhanga"), fg: primary, bg: primaryBg });
  if (p.parivartana) {
    const w = p.parivartana_with ? ` (${a.planet(p.parivartana_with)})` : "";
    out.push({ label: `${t("pd_parivartana")}${w}`, fg: primary, bg: primaryBg });
  }
  if (p.mrityu_bhaga) out.push({ label: t("pd_mrityu_bhaga"), fg: danger, bg: dangerBg });
  if (p.gandanta) out.push({ label: t("pd_gandanta"), fg: danger, bg: dangerBg });
  if (p.graha_yuddha) {
    const w = p.graha_yuddha_with ? ` (${a.planet(p.graha_yuddha_with)})` : "";
    out.push({ label: `${t("pd_graha_yuddha")}${w}`, fg: danger, bg: dangerBg });
  }
  return out;
}

export function PlanetsTable({ planets, ascendant, drishti, friendships, onSelectPlanet }: Props) {
  const { t } = useI18n();
  const a = useAstro();
  const rows = [ascendant, ...planets];
  const cols = [
    "col_sign",
    "col_degree",
    "col_sign_lord",
    "col_nakshatra",
    "col_nak_lord",
    "col_pada",
    "col_house",
    "col_dignity",
    "col_aspects",
    "col_status",
  ];
  return (
    <div data-testid="planets-table" className="card p-2 sm:p-3 lg:p-4">
      <h3 className="heading-section mb-3">{t("graha_positions")}</h3>
      <div className="overflow-x-auto">
        <table className="w-full text-start border-collapse">
          <caption className="sr-only">{t("graha_positions")}</caption>
          <thead>
            <tr className="border-b border-parchment-200">
              <th scope="col" className={`table-head py-2 pe-3 ${STICKY}`}>
                {t("col_body")}
              </th>
              {cols.map((key) => (
                <th key={key} scope="col" className="table-head py-2 pe-3 last:pe-0">
                  {t(key)}
                </th>
              ))}
            </tr>
          </thead>
          <tbody className="text-meta">
            {rows.map((p) => {
              const dignity = deriveDignity(p, friendships);
              const badges = statusBadges(p, t, a);
              return (
                <tr
                  key={p.name}
                  className={`border-b border-parchment-200 last:border-0${onSelectPlanet ? " cursor-pointer hover:bg-parchment-50 transition-colors" : ""}`}
                  onClick={onSelectPlanet ? () => onSelectPlanet(p.abbr) : undefined}
                >
                  <th
                    scope="row"
                    className={`py-1 pe-3 font-semibold whitespace-nowrap text-start ${STICKY}`}
                    style={{ color: planetColor(p.abbr) }}
                  >
                    {onSelectPlanet ? (
                      <button
                        type="button"
                        aria-haspopup="dialog"
                        onClick={(e) => {
                          e.stopPropagation();
                          onSelectPlanet(p.abbr);
                        }}
                        className={`min-h-9 rounded-md px-1 text-start underline decoration-dotted underline-offset-4 ${FOCUS_RING}`}
                      >
                        {a.planet(p.name)}
                      </button>
                    ) : (
                      a.planet(p.name)
                    )}
                  </th>
                  <td className="py-2 pe-3 whitespace-nowrap text-start">{a.sign(p.sign)}</td>
                  <td className="py-2 pe-3 num whitespace-nowrap tabular-nums text-start">
                    {isolateLtr(a.num(p.dms))}
                  </td>
                  <td className="py-2 pe-3 whitespace-nowrap text-start">
                    {a.planet(p.sign_lord)}
                  </td>
                  <td className="py-2 pe-3 whitespace-nowrap text-start">
                    {a.nakshatra(p.nakshatra)}
                  </td>
                  <td className="py-2 pe-3 whitespace-nowrap text-start">
                    {a.planet(p.nakshatra_lord)}
                  </td>
                  <td className="py-2 pe-3 num whitespace-nowrap tabular-nums text-start">
                    {a.num(p.nakshatra_pada)}
                  </td>
                  <td className="py-2 pe-3 num whitespace-nowrap tabular-nums text-start">
                    {a.num(p.house ?? "-")}
                  </td>
                  <td className="py-2 pe-3 whitespace-nowrap text-start">
                    {dignity && (
                      <span
                        className="inline-block rounded-2xs px-2 py-0.5 text-mini font-bold"
                        style={{
                          color: DIGNITY_STYLE[dignity].fg,
                          backgroundColor: DIGNITY_STYLE[dignity].bg,
                        }}
                      >
                        {t(`dignity_${dignity}`)}
                      </span>
                    )}
                  </td>
                  <td className="py-2 pe-3 num whitespace-nowrap tabular-nums text-start">
                    {drishti?.by_planet[p.abbr]?.aspected_houses.map((h) => a.num(h)).join(", ") ??
                      "-"}
                  </td>
                  <td className="py-2 text-start">
                    <div className="flex flex-wrap gap-1">
                      {badges.map((b) => (
                        <span
                          key={b.label}
                          className="inline-block rounded-2xs px-2 py-0.5 text-mini font-bold whitespace-nowrap"
                          style={{ color: b.fg, backgroundColor: b.bg }}
                        >
                          {b.label}
                        </span>
                      ))}
                    </div>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </div>
  );
}

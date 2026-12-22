import { useI18n } from "@/i18n";
import { VedicChart } from "@/components/kundali/VedicChart";
import { useAstro } from "@/i18n/astro";
import { isolateLtr } from "@/lib/format";
import { planetColor } from "@/lib/planets";
import type { JaiminiChart, Karaka } from "@/types/api";

interface Props {
  karakas?: Karaka[];
  karakamsa?: JaiminiChart;
  swamsa?: JaiminiChart;
}

export function JaiminiSection({ karakas, karakamsa, swamsa }: Props) {
  const { t } = useI18n();
  const a = useAstro();
  if (!karakas?.length && !karakamsa && !swamsa) return null;

  return (
    <div data-testid="jaimini-section" className="card p-4 sm:p-5 space-y-5">
      <div>
        <h3 className="heading-section">{t("jaimini_title")}</h3>
        <p className="meta">{t("jaimini_subtitle")}</p>
      </div>

      {karakas && karakas.length > 0 && (
        <div className="overflow-x-auto -mx-4 px-4 sm:mx-0 sm:px-0">
          <table className="w-full text-start border-collapse">
            <caption className="sr-only">{t("jaimini_title")}</caption>
            <thead>
              <tr className="border-b border-parchment-200">
                <th scope="col" className="table-head py-2 pe-3 w-16">
                  {t("karaka_rank")}
                </th>
                <th scope="col" className="table-head py-2 pe-3">
                  {t("karaka_role")}
                </th>
                <th scope="col" className="table-head py-2 pe-3">
                  {t("karaka_planet")}
                </th>
                <th scope="col" className="table-head py-2 pe-3">
                  {t("karaka_sign")}
                </th>
                <th scope="col" className="table-head py-2">
                  {t("karaka_degree")}
                </th>
              </tr>
            </thead>
            <tbody className="text-meta">
              {karakas.map((k) => (
                <tr key={k.abbr} className="border-b border-parchment-200 last:border-0">
                  <th
                    scope="row"
                    className="py-2 pe-3 num font-semibold text-saffron whitespace-nowrap text-start"
                  >
                    {k.abbr}
                  </th>
                  <td className="py-2 pe-3 whitespace-nowrap text-start">{a.karaka(k.title)}</td>
                  <td
                    className="py-2 pe-3 font-semibold whitespace-nowrap text-start"
                    style={{ color: planetColor(k.planet_abbr) }}
                  >
                    {a.planet(k.planet)}
                  </td>
                  <td className="py-2 pe-3 whitespace-nowrap text-start">{a.sign(k.sign)}</td>
                  <td className="py-2 num whitespace-nowrap tabular-nums text-start">
                    {isolateLtr(a.num(k.dms))}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {(karakamsa || swamsa) && (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          {karakamsa && (
            <VedicChart
              houseMap={karakamsa.chart}
              ascSign={karakamsa.lagna_sign}
              title={t("karakamsa_title")}
              testId="karakamsa-chart"
            />
          )}
          {swamsa && (
            <VedicChart
              houseMap={swamsa.chart}
              ascSign={swamsa.lagna_sign}
              title={t("swamsa_title")}
              testId="swamsa-chart"
            />
          )}
        </div>
      )}
    </div>
  );
}

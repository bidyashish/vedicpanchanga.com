import { useI18n } from "@/i18n";
import { useAstro } from "@/i18n/astro";
import type { Ashtakavarga } from "@/types/api";

const STICKY = "sticky start-0 z-10 bg-parchment-50";
const PLANET_ORDER = ["Sun", "Moon", "Mars", "Mercury", "Jupiter", "Venus", "Saturn"];

export function AshtakavargaTable({ ashtakavarga }: { ashtakavarga: Ashtakavarga }) {
  const { t } = useI18n();
  const a = useAstro();
  if (!ashtakavarga) return null;
  const { bav, sav } = ashtakavarga;
  return (
    <div data-testid="ashtakavarga-table" className="card p-4 sm:p-5">
      <h3 className="heading-section">{t("ashtakavarga_title")}</h3>
      <p className="meta mb-3">{t("ashtakavarga_sub")}</p>
      <div className="overflow-x-auto">
        <table className="w-full text-center border-collapse">
          <caption className="sr-only">{t("ashtakavarga_title")}</caption>
          <thead>
            <tr className="border-b border-parchment-200">
              <th scope="col" className={`table-head py-2 px-2 ${STICKY}`}>
                {t("th_planet")}
              </th>
              {Array.from({ length: 12 }, (_, i) => i + 1).map((s) => (
                <th key={s} scope="col" className="table-head py-2 px-2 !text-center">
                  {a.signShort(s)}
                </th>
              ))}
              <th scope="col" className="table-head py-2 px-2 !text-center">
                {t("th_total")}
              </th>
            </tr>
          </thead>
          <tbody className="text-meta">
            {PLANET_ORDER.map((p) => {
              const row = bav[p] ?? [];
              const tot = row.reduce((a, b) => a + b, 0);
              return (
                <tr key={p} className="border-b border-parchment-200">
                  <th
                    scope="row"
                    className={`py-2 px-2 text-start font-semibold text-ink ${STICKY}`}
                  >
                    {a.planet(p)}
                  </th>
                  {row.map((v, i) => (
                    <td key={i} className="py-2 px-2 num">
                      {a.num(v)}
                    </td>
                  ))}
                  <td className="py-2 px-2 num font-bold text-saffron">{a.num(tot)}</td>
                </tr>
              );
            })}
          </tbody>
          <tfoot className="text-meta">
            <tr className="border-t border-parchment-300 bg-parchment-100">
              <th
                scope="row"
                className="sticky start-0 z-10 bg-parchment-100 py-2.5 px-2 text-start font-bold text-saffron"
              >
                {t("sav")}
              </th>
              {sav.map((v, i) => (
                <td key={i} className="py-2.5 px-2 num font-bold text-ink">
                  {a.num(v)}
                </td>
              ))}
              <td className="py-2.5 px-2 num font-bold text-saffron">
                {a.num(sav.reduce((x, y) => x + y, 0))}
              </td>
            </tr>
          </tfoot>
        </table>
      </div>
    </div>
  );
}

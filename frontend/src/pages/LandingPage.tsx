import { useEffect, useMemo, useState, type ReactNode } from "react";
import { useI18n } from "@/i18n";
import { useAstro } from "@/i18n/astro";
import { MandalaLoader } from "@/components/common/MandalaLoader";
import { fetchFestivals, findMuhurtas } from "@/lib/api";
import { formatTimeWithDate, localeFor } from "@/lib/format";
import {
  LANDING_CITY,
  landingPath,
  muhuratRequests,
  shapeEkadashi,
  shapeFestival,
  shapeMuhurat,
  type LandingData,
  type LandingRoute,
  type MuhuratDay,
} from "@/lib/landing";
import { landingSnapshot } from "@/lib/prerenderData";
import type { FestivalEvent } from "@/types/api";

const TZ = LANDING_CITY.timezone;
const city = { latitude: LANDING_CITY.latitude, longitude: LANDING_CITY.longitude, timezone: TZ };

/** Browser fallback when the page was not prerendered (dev, or another year). */
async function loadLandingData(route: LandingRoute): Promise<LandingData> {
  if (route.kind === "muhurat") {
    const parts = await Promise.all(muhuratRequests(route.purpose, route.year).map(findMuhurtas));
    return shapeMuhurat(parts.flatMap((p) => p.muhurtas));
  }
  if (route.kind === "ekadashi") {
    return shapeEkadashi(await fetchFestivals({ year: route.year, ...city }));
  }
  const years = [route.year - 1, route.year, route.year + 1];
  const responses = await Promise.all(years.map((year) => fetchFestivals({ year, ...city })));
  return shapeFestival(route.id, route.year, responses);
}

const utcNoon = (iso: string) => new Date(`${iso.slice(0, 10)}T12:00:00Z`);
const fill = (s: string, ...args: Array<string | number>) =>
  args.reduce<string>((out, a, i) => out.replace(`{${i}}`, String(a)), s);

const linkClass = "text-saffron hover:text-saffron-dark hover:underline";

export function LandingPage({ route }: { route: LandingRoute }) {
  const { t, lang, href } = useI18n();
  const astro = useAstro();
  const path = landingPath(route);
  const [data, setData] = useState<LandingData | null>(() => landingSnapshot(path));
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    if (data) return;
    let live = true;
    loadLandingData(route)
      .then((d) => live && setData(d))
      .catch(() => live && setFailed(true));
    return () => {
      live = false;
    };
    // One route per mount: App keys this page by path.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const fmt = useMemo(() => {
    const l = localeFor(lang);
    return {
      dayWeekday: new Intl.DateTimeFormat(l, {
        day: "numeric",
        month: "short",
        weekday: "short",
        timeZone: "UTC",
      }),
      month: new Intl.DateTimeFormat(l, { month: "long", year: "numeric", timeZone: "UTC" }),
      long: new Intl.DateTimeFormat(l, {
        weekday: "long",
        day: "numeric",
        month: "long",
        year: "numeric",
        timeZone: "UTC",
      }),
    };
  }, [lang]);

  const range = (start: string | undefined, end: string | undefined, refDate: string) =>
    `${formatTimeWithDate(start, TZ, refDate)} - ${formatTimeWithDate(end, TZ, refDate)}`;
  const festName = (id: string) => t(`fest_${id}`);
  const y = route.year;

  let title: string;
  let intro: string;
  if (route.kind === "muhurat") {
    const key = route.purpose === "marriage" ? "landing_marriage" : "landing_griha";
    title = fill(t(`${key}_title`), y);
    intro = fill(t(`${key}_intro`), y);
  } else if (route.kind === "ekadashi") {
    title = fill(t("landing_ekadashi_title"), y);
    intro = fill(t("landing_ekadashi_intro"), y);
  } else {
    title = fill(t("landing_festival_title"), festName(route.id), y);
    const first = data?.kind === "festival" ? data.events[0] : undefined;
    intro = first
      ? fill(
          t("landing_festival_intro"),
          festName(route.id),
          y,
          fmt.long.format(utcNoon(first.date)),
        )
      : "";
  }

  const yearLinks = (hrefFor: (year: number) => string): ReactNode => (
    <p className="text-meta text-ink-soft">
      {t("landing_other_years")}:{" "}
      {[y - 1, y + 1].map((year, i) => (
        <span key={year}>
          {i > 0 && " · "}
          <a href={href(hrefFor(year))} className={linkClass}>
            {year}
          </a>
        </span>
      ))}
    </p>
  );

  return (
    <article className="py-6 space-y-6 max-w-3xl mx-auto" data-testid="landing-page">
      <header className="text-center space-y-2">
        <h1 className="font-serif text-2xl sm:text-3xl text-ink font-semibold tracking-tight">
          {title}
        </h1>
        {intro && <p className="text-meta text-ink-soft leading-relaxed">{intro}</p>}
        <p className="text-mini text-ink-soft">
          {fill(t("landing_city_note"), t("landing_city_delhi"))}
        </p>
      </header>

      {!data && !failed && (
        <div className="flex justify-center py-10">
          <MandalaLoader size={48} />
        </div>
      )}
      {failed && <p className="meta text-center">{t("landing_not_found")}</p>}

      {data?.kind === "muhurat" && route.kind === "muhurat" && (
        <>
          <p className="text-center font-serif text-lg text-ink" data-testid="landing-count">
            {fill(t("landing_count"), data.days.length, y)}
          </p>
          {monthsOf(y).map((month) => {
            const days = data.days.filter((d) => d.date.startsWith(month));
            return (
              <section key={month} className="card p-4 sm:p-5">
                <h2 className="heading-section">{fmt.month.format(utcNoon(`${month}-01`))}</h2>
                {days.length === 0 ? (
                  <p className="meta mt-2">{t("landing_no_dates")}</p>
                ) : (
                  <div className="relative overflow-x-auto mt-2">
                    <table className="w-full text-sm">
                      <thead>
                        <tr className="border-b border-parchment-200">
                          <th scope="col" className="table-head py-1.5 pe-3">
                            {t("date")}
                          </th>
                          <th scope="col" className="table-head py-1.5 pe-3">
                            {t("muhurta_window")}
                          </th>
                          <th scope="col" className="table-head py-1.5 pe-3">
                            {t("festivals_nakshatra_span")}
                          </th>
                          <th scope="col" className="table-head py-1.5">
                            {t("festivals_tithi_span")}
                          </th>
                        </tr>
                      </thead>
                      <tbody>
                        {days.map((d: MuhuratDay) => (
                          <tr
                            key={d.date}
                            className="border-b border-parchment-200/60 last:border-0"
                          >
                            <th
                              scope="row"
                              className="py-1.5 pe-3 text-start font-serif font-normal text-ink whitespace-nowrap"
                            >
                              {fmt.dayWeekday.format(utcNoon(d.date))}
                              {d.kharmas && " *"}
                            </th>
                            <td className="py-1.5 pe-3 num text-ink">
                              {range(d.start, d.end, d.date)}
                            </td>
                            <td className="py-1.5 pe-3 text-ink">{astro.nakshatra(d.nakshatra)}</td>
                            <td className="py-1.5 text-ink">{astro.tithi(d.tithi)}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </section>
            );
          })}
          {data.days.some((d) => d.kharmas) && (
            <p className="text-mini text-ink-soft">* {t("landing_kharmas_note")}</p>
          )}
          <div className="text-center space-y-3">
            <a
              href={href(`/muhurta?purpose=${route.purpose}`)}
              className="btn-primary inline-block"
            >
              {t("landing_find_city")}
            </a>
            {yearLinks((year) => landingPath({ ...route, year }))}
          </div>
        </>
      )}

      {data?.kind === "ekadashi" && (
        <>
          <section className="card p-4 sm:p-5">
            <div className="relative overflow-x-auto">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-parchment-200">
                    <th scope="col" className="table-head py-1.5 pe-3">
                      {t("date")}
                    </th>
                    <th scope="col" className="table-head py-1.5 pe-3">
                      {t("landing_ekadashi_name")}
                    </th>
                    <th scope="col" className="table-head py-1.5 pe-3">
                      {t("festivals_tithi_span")}
                    </th>
                    <th scope="col" className="table-head py-1.5">
                      {t("festivals_parana")}
                    </th>
                  </tr>
                </thead>
                <tbody>
                  {data.events.map((e) => (
                    <tr
                      key={e.date}
                      className="border-b border-parchment-200/60 last:border-0 align-top"
                    >
                      <th
                        scope="row"
                        className="py-1.5 pe-3 text-start font-serif font-normal text-ink whitespace-nowrap"
                      >
                        {fmt.dayWeekday.format(utcNoon(e.date))}
                      </th>
                      <td className="py-1.5 pe-3 text-ink">{festName(e.id)}</td>
                      <td className="py-1.5 pe-3 num text-ink">
                        {range(e.starts, e.ends, e.date)}
                      </td>
                      <td className="py-1.5 num text-ink">
                        {e.parana ? range(e.parana.start, e.parana.end, e.date) : "-"}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </section>
          <div className="text-center space-y-3">
            <a href={href("/festivals")} className="btn-primary inline-block">
              {t("landing_all_festivals")}
            </a>
            {yearLinks((year) => landingPath({ kind: "ekadashi", year }))}
          </div>
        </>
      )}

      {data?.kind === "festival" && route.kind === "festival" && (
        <>
          {data.events.length === 0 && <p className="meta text-center">{t("landing_not_found")}</p>}
          {data.events.map((e) => (
            <section key={e.date} className="card p-4 sm:p-5" data-testid="landing-festival-day">
              <h2 className="heading-section">{fmt.long.format(utcNoon(e.date))}</h2>
              <dl className="mt-2 text-sm">
                {timingRows(e, t, range).map(([label, value]) => (
                  <div
                    key={label}
                    className="flex flex-wrap justify-between gap-x-4 py-1.5 border-b border-parchment-200/60 last:border-0"
                  >
                    <dt className="text-ink-soft">{label}</dt>
                    <dd className="num text-ink">{value}</dd>
                  </div>
                ))}
              </dl>
              <p className="mt-3 text-meta">
                <a
                  href={href(
                    `/?date=${e.date}&lat=${city.latitude}&lon=${city.longitude}&tz=${encodeURIComponent(TZ)}&place=${encodeURIComponent(LANDING_CITY.place_name)}`,
                  )}
                  className={linkClass}
                >
                  {t("landing_day_panchang")}
                </a>
              </p>
            </section>
          ))}
          {data.others.length > 0 && (
            <section className="card p-4 sm:p-5">
              <h2 className="heading-section">
                {fill(t("landing_festival_years"), festName(route.id))}
              </h2>
              <ul className="mt-2 text-sm space-y-1">
                {data.others.map((o) => (
                  <li key={o.date}>
                    <a
                      href={href(landingPath({ kind: "festival", id: route.id, year: o.year }))}
                      className={linkClass}
                    >
                      {festName(route.id)} {o.year}
                    </a>
                    {": "}
                    <span className="text-ink">{fmt.long.format(utcNoon(o.date))}</span>
                  </li>
                ))}
              </ul>
            </section>
          )}
          <div className="text-center">
            <a href={href("/festivals")} className="btn-primary inline-block">
              {t("landing_all_festivals")}
            </a>
          </div>
        </>
      )}
    </article>
  );
}

function monthsOf(year: number): string[] {
  return Array.from({ length: 12 }, (_, i) => `${year}-${String(i + 1).padStart(2, "0")}`);
}

/** Sunrise / sunset plus whatever timings the festival engine gives the day. */
function timingRows(
  e: FestivalEvent,
  t: (key: string) => string,
  range: (start: string | undefined, end: string | undefined, refDate: string) => string,
): Array<[string, string]> {
  const rows: Array<[string, string]> = [];
  if (e.starts && e.ends) {
    const label =
      e.kind === "eclipse"
        ? t("festivals_eclipse")
        : e.kind === "nakshatra"
          ? t("festivals_nakshatra_span")
          : t("festivals_tithi_span");
    rows.push([label, range(e.starts, e.ends, e.date)]);
  }
  if (e.muhurta) {
    const key = `festivals_kala_${e.muhurta.kala}`;
    rows.push([
      t(key) === key ? t("festivals_kala_muhurta") : t(key),
      range(e.muhurta.start, e.muhurta.end, e.date),
    ]);
  }
  if (e.parana) rows.push([t("festivals_parana"), range(e.parana.start, e.parana.end, e.date)]);
  if (e.instant) {
    rows.push([
      e.kind === "eclipse" ? t("festivals_eclipse_max") : t("festivals_moment"),
      formatTimeWithDate(e.instant, TZ, e.date),
    ]);
  }
  rows.push([t("sunrise"), formatTimeWithDate(e.sunrise, TZ, e.date)]);
  rows.push([t("sunset"), formatTimeWithDate(e.sunset, TZ, e.date)]);
  return rows;
}

import { useI18n } from "@/i18n";
import { KeyValueGrid } from "@/components/panchang/KeyValueGrid";
import { Section } from "@/components/panchang/Section";
import { useAstro } from "@/i18n/astro";
import type { PanchangData } from "@/types/api";

export function TamilCalendarSection({ data }: { data: PanchangData }) {
  const { t, lang } = useI18n();
  const a = useAstro();
  // The API ships Tamil values with an English twin; the twin only helps
  // in English mode.
  const showEn = lang === "en";
  const tamil = data.tamil_calendar;
  if (!tamil) return null;
  return (
    <Section
      title={t("tamil_calendar_title")}
      subtitle={t("tamil_calendar_sub")}
      testId="section-tamil-calendar"
    >
      <p className="text-meta mb-3" data-testid="tamil-summary">
        <span className="num font-medium" style={{ color: "var(--accent-sun)" }}>
          {tamil.tamil_month.ta} {a.num(tamil.tamil_date)}
        </span>
        <span className="text-ink-soft">, </span>
        <span className="font-medium">{tamil.tamil_year.name_ta} ஆண்டு</span>
      </p>
      {(tamil.nokku_naal || tamil.kari_naal || tamil.thaniya_naal) && (
        <div className="mb-3" data-testid="tamil-day-badges">
          <p className="eyebrow mb-1.5">{t("tamil_nokku_label")}</p>
          <div className="flex flex-wrap gap-2">
            {tamil.nokku_naal && (
              <span
                className="tag"
                data-testid="badge-nokku"
                title={t(`nokku_${tamil.nokku_naal.type}_desc`)}
              >
                <span aria-hidden="true" style={{ color: "var(--accent-sun)" }}>
                  {tamil.nokku_naal.arrow}
                </span>
                {showEn ? `${tamil.nokku_naal.ta} · ${tamil.nokku_naal.en}` : tamil.nokku_naal.ta}
              </span>
            )}
            {tamil.kari_naal && (
              <span
                className="tag"
                data-testid="badge-kari-naal"
                style={{ color: "var(--danger)", borderColor: "var(--danger)" }}
                title={t("kari_naal_desc")}
              >
                {showEn ? `கரிநாள் · ${t("kari_naal_badge")}` : t("kari_naal_badge")}
              </span>
            )}
            {tamil.thaniya_naal && (
              <span
                className="tag"
                data-testid="badge-thaniya-naal"
                style={{ color: "var(--danger)", borderColor: "var(--danger)" }}
                title={t("thaniya_naal_desc")}
              >
                {showEn ? `தனிய நாள் · ${t("thaniya_naal_badge")}` : t("thaniya_naal_badge")}
              </span>
            )}
          </div>
          <p className="text-mini text-ink-soft mt-1.5">
            {[
              tamil.nokku_naal ? t(`nokku_${tamil.nokku_naal.type}_desc`) : null,
              tamil.kari_naal ? t("kari_naal_desc") : null,
              tamil.thaniya_naal ? t("thaniya_naal_desc") : null,
            ]
              .filter(Boolean)
              .join(" · ")}
          </p>
        </div>
      )}
      <KeyValueGrid
        rows={[
          {
            label: t("tamil_weekday"),
            value: showEn ? `${tamil.week_day.ta} (${tamil.week_day.en})` : tamil.week_day.ta,
          },
          {
            label: t("tamil_month_label"),
            value: showEn
              ? `${tamil.tamil_month.ta} · ${tamil.tamil_month.en}`
              : tamil.tamil_month.ta,
          },
          {
            label: t("tamil_date_label"),
            value: a.num(tamil.tamil_date),
          },
          {
            label: t("tamil_year_label"),
            value: showEn
              ? `${tamil.tamil_year.name_ta} · ${tamil.tamil_year.name_en} (${a.num(tamil.tamil_year.id)}/${a.num(60)})`
              : `${tamil.tamil_year.name_ta} (${a.num(tamil.tamil_year.id)}/${a.num(60)})`,
          },
        ]}
      />
    </Section>
  );
}

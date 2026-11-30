import { useI18n } from "@/i18n";
import { KeyValueGrid } from "@/components/panchang/KeyValueGrid";
import { Section } from "@/components/panchang/Section";
import { useAstro } from "@/i18n/astro";
import type { PanchangData } from "@/types/api";

export function CalendarsSection({ data }: { data: PanchangData }) {
  const { t } = useI18n();
  const a = useAstro();
  return (
    <Section title={t("calendars_title")} testId="section-calendars">
      <KeyValueGrid
        rows={[
          { label: t("cal_kaliyuga"), value: a.num(data.calendars.kali_year) },
          {
            label: t("cal_kali_ahargana"),
            value: `${a.num(data.calendars.kali_ahargana_days.toLocaleString())} ${t("cal_days")}`,
          },
          {
            label: t("cal_julian_day"),
            value: a.num(data.calendars.julian_day.toFixed(2)),
          },
          {
            label: t("cal_modified_julian"),
            value: a.num(data.calendars.modified_julian_day.toLocaleString()),
          },
          {
            label: t("cal_rata_die"),
            value: a.num(data.calendars.rata_die.toLocaleString()),
          },
          {
            label: t("cal_lahiri_ayanamsa"),
            value: a.num(`${data.calendars.ayanamsha_lahiri.toFixed(6)}°`),
          },
          {
            label: t("cal_national_civil"),
            value: `${a.lunarMonth(data.calendars.national_civil_date.month)} ${a.num(data.calendars.national_civil_date.day)}, ${a.num(data.calendars.national_civil_date.shaka_year)} ${t("cal_saka")}`,
          },
          {
            label: t("cal_national_nirayana"),
            value: `${a.lunarMonth(data.calendars.national_nirayana_date.month)} ${a.num(data.calendars.national_nirayana_date.day)}, ${a.num(data.calendars.national_nirayana_date.shaka_year)} ${t("cal_saka")}`,
          },
        ]}
      />
    </Section>
  );
}

import { useI18n } from "@/i18n";
import { Section } from "@/components/panchang/Section";
import { TimeCard } from "@/components/panchang/TimeCard";
import { formatTime, formatTimeWithDate } from "@/lib/format";
import type { PanchangData } from "@/types/api";

export function SunMoonSection({
  data,
  tz,
  refDate,
}: {
  data: PanchangData;
  tz?: string;
  refDate?: string;
}) {
  const { t } = useI18n();
  return (
    <Section title={t("section_sun_moon")} testId="section-sun-moon">
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-2">
        <TimeCard
          label={t("sunrise")}
          value={formatTime(data.sun_moon.sunrise, tz)}
          color="var(--accent-sun)"
          icon="☀"
          testId="sunrise-block"
        />
        <TimeCard
          label={t("sunset")}
          value={formatTime(data.sun_moon.sunset, tz)}
          color="var(--accent-sun)"
          icon="◐"
          testId="sunset-block"
        />
        <TimeCard
          label={t("moonrise")}
          value={formatTimeWithDate(data.sun_moon.moonrise, tz, refDate)}
          color="var(--accent-moon)"
          icon="☾"
          testId="moonrise-block"
        />
        <TimeCard
          label={t("moonset")}
          value={formatTimeWithDate(data.sun_moon.moonset, tz, refDate)}
          color="var(--accent-moon)"
          icon="○"
          testId="moonset-block"
        />
      </div>
    </Section>
  );
}

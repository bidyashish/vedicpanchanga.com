import { useI18n } from "@/i18n";
import { LimbCol } from "@/components/panchang/LimbCol";
import { Section } from "@/components/panchang/Section";
import { TransitList } from "@/components/panchang/TransitList";
import { useAstro } from "@/i18n/astro";
import type { PanchangData } from "@/types/api";

export function PanchangLimbsSection({
  data,
  tz,
  refDate,
}: {
  data: PanchangData;
  tz?: string;
  refDate?: string;
}) {
  const { t, lang } = useI18n();
  const a = useAstro();
  // The API ships Tamil values with an English twin; the twin only helps
  // in English mode.
  const showEn = lang === "en";
  return (
    <Section
      title={t("section_panchang_limbs")}
      subtitle={t("section_panchang_limbs_sub")}
      testId="section-panchang-limbs"
    >
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-x-6 gap-y-4">
        <LimbCol label={t("limb_tithi")} accent="var(--accent-sun)">
          <TransitList
            items={data.panchang.tithi_sequence}
            tz={tz}
            refDate={refDate}
            labelFn={(x) => a.tithi(x.name ?? "")}
            accent="var(--accent-sun)"
          />
        </LimbCol>
        <LimbCol label={t("limb_nakshatra")} accent="var(--accent-amber)">
          <TransitList
            items={data.panchang.nakshatra_sequence}
            tz={tz}
            refDate={refDate}
            labelFn={(x) => a.nakshatra(x.name ?? "")}
            accent="var(--accent-amber)"
          />
        </LimbCol>
        <LimbCol label={t("limb_yoga")} accent="var(--accent-moon)">
          <TransitList
            items={data.panchang.yoga_sequence}
            tz={tz}
            refDate={refDate}
            labelFn={(x) => a.yoga(x.name ?? "")}
            accent="var(--accent-moon)"
          />
        </LimbCol>
        <LimbCol label={t("limb_karana")} accent="var(--accent-moon)">
          <TransitList
            items={data.panchang.karana_sequence}
            tz={tz}
            refDate={refDate}
            labelFn={(k) => {
              const name = a.karana(k.name ?? "");
              return k.is_bhadra ? `${name} (${t("bhadra")})` : name;
            }}
            accent="var(--accent-moon)"
          />
        </LimbCol>
        <LimbCol label={t("limb_vara")} accent="var(--accent-sun)">
          <p className="value-strong">
            <span style={{ color: "var(--accent-sun)" }}>{a.vara(data.vara.sanskrit)}</span>
            {showEn && (
              <>
                {" "}
                <span className="text-ink-soft font-normal">({data.vara.english})</span>
              </>
            )}
          </p>
        </LimbCol>
        <LimbCol label={t("limb_paksha")} accent="var(--accent-moon)">
          <p className="value-strong">{a.paksha(data.panchang.paksha)}</p>
        </LimbCol>
      </div>
    </Section>
  );
}

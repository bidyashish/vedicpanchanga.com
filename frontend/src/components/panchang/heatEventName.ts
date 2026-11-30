import { useI18n } from "@/i18n";
import { useAstro } from "@/i18n/astro";
import type { HeatNameKind } from "@/lib/auspiciousHeatmap";

// Localize a heatmap event's backend name by its kind (planet, nakshatra,
// dosha code, ...). Returns undefined when the event carries no name.
export function useEventName() {
  const { t } = useI18n();
  const a = useAstro();
  return (e: { name?: string; nameKind?: HeatNameKind }): string | undefined => {
    if (!e.name) return undefined;
    switch (e.nameKind) {
      case "planet":
        return a.planet(e.name);
      case "gowri":
        return a.gowri(e.name);
      case "nakshatra":
        return a.nakshatra(e.name);
      case "tithi":
        return a.tithi(e.name);
      case "karana":
        return a.karana(e.name);
      case "yoga":
        return a.yoga(e.name);
      case "yogam":
        return a.yogam(e.name);
      case "sign":
        return a.sign(e.name);
      case "dosha":
        return t(`dosha_${e.name}`);
      default:
        return e.name;
    }
  };
}

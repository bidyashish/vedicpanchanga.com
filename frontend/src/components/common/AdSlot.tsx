import { useEffect } from "react";
import { useAuth } from "@/auth";
import { useI18n } from "@/i18n";
import { ADSENSE_CLIENT } from "@/lib/adsense";

/**
 * One fixed, in-page AdSense display unit. Renders nothing until its slot id
 * is configured (`VITE_ADSENSE_SLOT_*`), for Premium users, or before the
 * session is known. The loader script itself is injected by App.tsx; the
 * `push` below just queues the unit for it.
 */
export function AdSlot({ slot, testId }: { slot?: string; testId?: string }) {
  const { t } = useI18n();
  const { status, isPremium } = useAuth();
  const show = Boolean(slot) && status === "ready" && !isPremium;

  useEffect(() => {
    if (!show) return;
    try {
      (window.adsbygoogle = window.adsbygoogle || []).push({});
    } catch {
      // Already filled (Strict Mode double effect) - nothing to do.
    }
  }, [show]);

  if (!show) return null;
  return (
    <aside className="ad-slot mx-auto my-6 w-full max-w-3xl" data-testid={testId}>
      <p className="ad-slot-label meta mb-1 text-center">{t("ad_label")}</p>
      <ins
        className="adsbygoogle"
        style={{ display: "block" }}
        data-ad-client={ADSENSE_CLIENT}
        data-ad-slot={slot}
        data-ad-format="auto"
        data-full-width-responsive="true"
      />
    </aside>
  );
}

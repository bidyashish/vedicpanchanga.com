// Google AdSense.
//
// Two fixed in-page display units (`components/common/AdSlot.tsx`): one in
// the middle of the panchang page and one above the footer of every monetized
// page. Each renders only when its slot id is set (`VITE_ADSENSE_SLOT_*`), so
// with no ids configured the site shows whatever Auto ads the AdSense
// dashboard has enabled and nothing else.
//
// Overlay formats (vignettes, anchors) cannot be switched off from code:
// turn them off in the AdSense dashboard (Ads > By site > vedicpanchanga.com
// > Edit > Overlay formats). Do not add CSS that hides served ads - hidden
// ads count as invalid impressions and put the account at risk. Hiding an
// *unfilled* unit (see index.css) is the documented exception.
//
// The script is injected lazily (3 s after mount, on an idle callback) from
// App.tsx and only on monetized routes, so first paint and LCP are never
// blocked by the ad request.
export const ADSENSE_CLIENT = "ca-pub-5806576477282997";
export const AD_SLOT_IN_CONTENT = import.meta.env.VITE_ADSENSE_SLOT_IN_CONTENT || undefined;
export const AD_SLOT_FOOTER = import.meta.env.VITE_ADSENSE_SLOT_FOOTER || undefined;

const ADSENSE_SRC = `https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=${ADSENSE_CLIENT}`;

let injected = false;

export function loadAdSense(): void {
  if (injected) return;
  if (document.querySelector('script[src*="adsbygoogle.js"]')) {
    injected = true;
    return;
  }
  const s = document.createElement("script");
  s.async = true;
  s.crossOrigin = "anonymous";
  s.src = ADSENSE_SRC;
  document.head.appendChild(s);
  injected = true;
}

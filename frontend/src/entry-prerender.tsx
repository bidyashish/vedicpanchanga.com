// Build-time entry for scripts/prerender.mjs - never shipped to the browser.
// Renders the app shell + page for one route to static HTML so crawlers that
// do not run JavaScript still get real content and the right <head>.
import { prerender } from "react-dom/static";
import App, { DEFAULT_LOCATION, hasLangUrls, seoForView, VIEW_PATH } from "@/App";
import { AuthProvider } from "@/auth";
import { I18nProvider } from "@/i18n";
import {
  LANDING_SNAPSHOT_ID,
  PANCHANG_SNAPSHOT_ID,
  setLandingSnapshot,
  setPanchangSnapshot,
} from "@/lib/prerenderData";

export { DEFAULT_LOCATION, PANCHANG_SNAPSHOT_ID, setPanchangSnapshot, VIEW_PATH };
export { hasLangUrls, seoForView };
export { URL_LANGS, withLang } from "@/i18n/paths";
export { LANDING_SNAPSHOT_ID, setLandingSnapshot };
export {
  LANDING_CITY,
  landingPath,
  landingSeo,
  majorFestivalIds,
  muhuratRequests,
  shapeEkadashi,
  shapeFestival,
  shapeMuhurat,
} from "@/lib/landing";

export async function renderApp(): Promise<string> {
  const { prelude } = await prerender(
    <I18nProvider>
      <AuthProvider>
        <App />
      </AuthProvider>
    </I18nProvider>,
  );
  return new Response(prelude).text();
}

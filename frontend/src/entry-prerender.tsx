// Build-time entry for scripts/prerender.mjs - never shipped to the browser.
// Renders the app shell + page for one route to static HTML so crawlers that
// do not run JavaScript still get real content and the right <head>.
import { prerender } from "react-dom/static";
import App, { SEO_BY_VIEW, VIEW_PATH } from "@/App";
import { AuthProvider } from "@/auth";
import { I18nProvider } from "@/i18n";

export { SEO_BY_VIEW, VIEW_PATH };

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

// Per-language URLs. English lives at the root (`/kundali`); every other
// selectable language has the same pages under its own prefix
// (`/hi/kundali`, `/ta/`), so search engines can index each language.
// No imports here: lib/ and the prerender script use this without pulling in
// the locale dictionaries.

/** Languages with a URL prefix: every id in LANGUAGES except "en". */
export const URL_LANGS = [
  "hi",
  "ta",
  "bn",
  "ne",
  "zh",
  "ja",
  "es",
  "de",
  "pt",
  "fr",
  "ru",
  "ar",
  "he",
] as const;

export type UrlLang = (typeof URL_LANGS)[number];

const PREFIXED = new Set<string>(URL_LANGS);

/** `/hi/kundali` -> { lang: "hi", path: "/kundali" }; `/kundali` -> lang null. */
export function splitLangPath(pathname: string): { lang: UrlLang | null; path: string } {
  const m = /^\/([a-z]{2})(\/.*)?$/.exec(pathname);
  if (m && PREFIXED.has(m[1])) return { lang: m[1] as UrlLang, path: m[2] || "/" };
  return { lang: null, path: pathname };
}

/** Prefix an app path (may carry a query string) for a language. */
export function withLang(lang: string, path: string): string {
  if (!PREFIXED.has(lang)) return path;
  return path === "/" ? `/${lang}/` : `/${lang}${path}`;
}

/** The language the current URL asks for, or null (root = no preference). */
export function urlLang(): UrlLang | null {
  return typeof window === "undefined" ? null : splitLangPath(window.location.pathname).lang;
}

/** An app path in the language of the current URL, for code outside React
 * (I18nProvider keeps the URL prefix and the language in step; components
 * should prefer `useI18n().href`). */
export function localHref(path: string): string {
  return withLang(urlLang() ?? "en", path);
}

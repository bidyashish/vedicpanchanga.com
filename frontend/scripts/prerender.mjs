// Post-build step (`npm run build`): writes dist/<route>.html for every route
// with that route's <title>, description, canonical and social tags plus the
// server-rendered page, so crawlers get per-URL HTML without running
// JavaScript. The browser still boots the normal SPA on top.
//
// nginx serves these through `try_files $uri $uri.html $uri/ /index.html`
// (infra/setup-vps.sh). Flat files, not <route>/index.html: a directory would
// make nginx 301 `/kundali` to `/kundali/`, away from the canonical URL.
// Unknown paths fall back to dist/index.html (the panchang page) as before.
//
// Home page: when the backend answers at PRERENDER_BACKEND_URL (default
// http://127.0.0.1:8001, i.e. the running service on the server), today's
// panchang for the default city is rendered into index.html and embedded as a
// JSON data block (see src/lib/prerenderData.ts). dist/prerender-date.txt
// records that date; infra/auto-update-cron.sh rebuilds when it goes stale.
// Without a backend the home page is prerendered as an empty shell.
//
// Search landing pages (src/lib/landing.ts): with a backend, the marriage and
// Griha Pravesh muhurat pages, the Ekadashi page and one page per major
// festival are written for this year and the next, each with its data
// embedded, and their URLs are appended to dist/sitemap.xml. Without a
// backend they are skipped (the SPA still serves those URLs client-side).
//
// Languages (src/i18n/paths.ts): English is written at the root; every other
// language gets the same pages under dist/<lang>/ (`/hi/kundali` is
// dist/hi/kundali.html, `/hi/` is dist/hi/index.html) with <html lang dir>,
// translated head tags, its own canonical and hreflang links to all the
// others. The language URLs are appended to dist/sitemap.xml. Privacy and
// Terms are English text: their language copies keep the English canonical
// and stay out of the sitemap.
import { mkdir, readFile, rm, writeFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { build } from "vite";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const dist = path.join(root, "dist");
const ssrOut = path.join(root, "node_modules/.cache/prerender");

// Minimal browser globals the app touches while rendering (effects never run
// on the server, so nothing else is needed).
const location = { pathname: "/", hash: "", search: "" };
globalThis.window = globalThis;
globalThis.location = location;
globalThis.history = { replaceState() {}, pushState() {} };
globalThis.localStorage = { getItem: () => null, setItem() {}, removeItem() {} };
globalThis.document = { documentElement: { lang: "en", dir: "ltr" } };

await build({
  root,
  logLevel: "warn",
  build: { ssr: "src/entry-prerender.tsx", outDir: ssrOut, emptyOutDir: true },
});
const {
  renderApp,
  DEFAULT_LOCATION,
  PANCHANG_SNAPSHOT_ID,
  setPanchangSnapshot,
  VIEW_PATH,
  hasLangUrls,
  seoForView,
  URL_LANGS,
  withLang,
  LANDING_CITY,
  LANDING_SNAPSHOT_ID,
  landingPath,
  landingSeo,
  majorFestivalIds,
  muhuratRequests,
  setLandingSnapshot,
  shapeEkadashi,
  shapeFestival,
  shapeMuhurat,
} = await import(pathToFileURL(path.join(ssrOut, "entry-prerender.js")).href);

const base = process.env.PRERENDER_BACKEND_URL ?? "http://127.0.0.1:8001";
// The backend may require an API key (backend/auth.py, API_KEYS). The build is
// the site's own frontend, so it identifies itself the way the browser does:
// with the site's Origin, which auth.py exempts by default. Set
// PRERENDER_ORIGIN when AUTH_EXEMPT_ORIGINS was changed, or PRERENDER_API_KEY
// to send a key instead.
const authHeaders = {
  Origin: process.env.PRERENDER_ORIGIN ?? "https://vedicpanchanga.com",
  ...(process.env.PRERENDER_API_KEY ? { "X-API-Key": process.env.PRERENDER_API_KEY } : {}),
};

/** Today's panchang for the default city, or null when no backend answers. */
async function fetchPanchangSnapshot() {
  const timezone = DEFAULT_LOCATION.timezone;
  // en-CA formats as YYYY-MM-DD; "today" is the default city's date.
  const date = new Intl.DateTimeFormat("en-CA", { timeZone: timezone }).format(new Date());
  const qs = new URLSearchParams({
    latitude: String(DEFAULT_LOCATION.latitude),
    longitude: String(DEFAULT_LOCATION.longitude),
    date,
    detailed: "true",
    timezone,
  });
  try {
    const res = await fetch(`${base}/api/get-panchang?${qs}`, {
      headers: authHeaders,
      signal: AbortSignal.timeout(15000),
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    return await res.json();
  } catch (e) {
    console.warn(
      `prerender: no panchang snapshot (${base}: ${e.message}); home page stays a shell`,
    );
    return null;
  }
}
const snapshot = await fetchPanchangSnapshot();
setPanchangSnapshot(snapshot);

const esc = (s) =>
  s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");

/** Replace the `content` of one <meta> (or `href` of the canonical link). */
function setTag(html, selector, attr, value) {
  const re = new RegExp(`(<(?:meta|link)\\s[^>]*?${selector}[^>]*?${attr}=")[^"]*(")`, "s");
  if (!re.test(html)) throw new Error(`prerender: tag not found: ${selector}`);
  return html.replace(re, (_, a, b) => a + esc(value) + b);
}

function applyHead(html, seo) {
  html = html.replace(/<title>.*?<\/title>/s, `<title>${esc(seo.title)}</title>`);
  html = setTag(html, 'name="description"', "content", seo.description);
  html = setTag(html, 'rel="canonical"', "href", seo.canonical);
  html = setTag(html, 'property="og:title"', "content", seo.title);
  html = setTag(html, 'property="og:description"', "content", seo.description);
  html = setTag(html, 'property="og:url"', "content", seo.canonical);
  html = setTag(html, 'name="twitter:title"', "content", seo.title);
  html = setTag(html, 'name="twitter:description"', "content", seo.description);
  if (seo.keywords) html = setTag(html, 'name="keywords"', "content", seo.keywords);
  if (seo.noindex) html = setTag(html, 'name="robots"', "content", "noindex, follow");
  if (seo.alternates?.length) {
    const links = seo.alternates
      .map((a) => `<link rel="alternate" hreflang="${a.hreflang}" href="${esc(a.href)}" />`)
      .join("\n    ");
    html = html.replace("</head>", () => `  ${links}\n  </head>`);
  }
  return html;
}

const LANGS = ["en", ...URL_LANGS];
const RTL = new Set(["ar", "he"]);
const OG_LOCALE = {
  hi: "hi_IN",
  ta: "ta_IN",
  bn: "bn_IN",
  ne: "ne_NP",
  zh: "zh_CN",
  ja: "ja_JP",
  es: "es_ES",
  de: "de_DE",
  pt: "pt_BR",
  fr: "fr_FR",
  ru: "ru_RU",
  ar: "ar_AR",
  he: "he_IL",
};

/** <html lang dir> and og:locale for one language's copy of the template. */
function forLang(html, lang) {
  if (lang === "en") return html;
  html = html.replace(
    '<html lang="en">',
    () => `<html lang="${lang}"${RTL.has(lang) ? ' dir="rtl"' : ""}>`,
  );
  return setTag(html, 'property="og:locale"', "content", OG_LOCALE[lang]);
}

/** dist file for a route in a language (flat files, see the header). */
function fileFor(lang, routePath) {
  const rel = routePath === "/" ? "index.html" : `${routePath}.html`;
  return path.join(dist, lang === "en" ? "" : lang, rel);
}

/** URLs of the non-English copies, appended to the sitemap at the end. */
const langUrls = [];

const template = await readFile(path.join(dist, "index.html"), "utf8");
const ROOT = '<div id="root"></div>';
if (!template.includes(ROOT))
  throw new Error("prerender: root element not found in dist/index.html");
if (!template.includes('<html lang="en">'))
  throw new Error("prerender: <html lang> not found in dist/index.html");

let count = 0;
for (const lang of LANGS) {
  for (const [view, routePath] of Object.entries(VIEW_PATH)) {
    const seo = seoForView(view, lang);
    // Signed-in / noindex pages: one English file with an empty root, nothing
    // to show a crawler (their language URLs fall back to the SPA).
    if (seo.noindex && lang !== "en") continue;
    let html = applyHead(forLang(template, lang), seo);
    if (!seo.noindex) {
      location.pathname = withLang(lang, routePath);
      const body = await renderApp();
      html = html.replace(ROOT, () => `<div id="root">${body}</div>`);
      if (routePath === "/" && snapshot) {
        // "<" is escaped so the JSON can never close the script element.
        const json = JSON.stringify(snapshot).replace(/</g, "\\u003c");
        html = html.replace(
          "</body>",
          () =>
            `<script type="application/json" id="${PANCHANG_SNAPSHOT_ID}">${json}</script></body>`,
        );
      }
    }
    const file = fileFor(lang, routePath);
    await mkdir(path.dirname(file), { recursive: true });
    await writeFile(file, html);
    if (lang !== "en" && hasLangUrls(view)) langUrls.push(seo.canonical);
    count += 1;
  }
}
if (snapshot) await writeFile(path.join(dist, "prerender-date.txt"), `${snapshot.date}\n`);

// ---- Search landing pages ----
async function api(pathAndQuery, body) {
  const res = await fetch(`${base}/api${pathAndQuery}`, {
    method: body ? "POST" : "GET",
    headers: body ? { ...authHeaders, "Content-Type": "application/json" } : authHeaders,
    body: body ? JSON.stringify(body) : undefined,
    signal: AbortSignal.timeout(180000),
  });
  if (!res.ok) throw new Error(`HTTP ${res.status} for ${pathAndQuery}`);
  return res.json();
}

/** [route, data] for every landing page of this year and the next. */
async function landingPages() {
  const thisYear = Number(
    new Intl.DateTimeFormat("en-CA", { timeZone: LANDING_CITY.timezone, year: "numeric" }).format(
      new Date(),
    ),
  );
  const years = [thisYear, thisYear + 1];
  const place = new URLSearchParams({
    latitude: String(LANDING_CITY.latitude),
    longitude: String(LANDING_CITY.longitude),
    timezone: LANDING_CITY.timezone,
  });
  const festivals = new Map();
  for (const y of [thisYear - 1, ...years, thisYear + 2]) {
    festivals.set(y, await api(`/festivals?year=${y}&${place}`));
  }
  const pages = [];
  for (const year of years) {
    for (const purpose of ["marriage", "griha_pravesh"]) {
      const results = [];
      // One request at a time: each scans four months of panchang.
      for (const req of muhuratRequests(purpose, year)) {
        results.push(...(await api("/find-muhurta", req)).muhurtas);
      }
      pages.push([{ kind: "muhurat", purpose, year }, shapeMuhurat(results)]);
    }
    pages.push([{ kind: "ekadashi", year }, shapeEkadashi(festivals.get(year))]);
    for (const id of majorFestivalIds(festivals.get(year))) {
      const around = [year - 1, year, year + 1].map((y) => festivals.get(y));
      pages.push([{ kind: "festival", id, year }, shapeFestival(id, year, around)]);
    }
  }
  return pages;
}

async function appendToSitemap(urls) {
  const sitemapFile = path.join(dist, "sitemap.xml");
  const entries = urls
    .map(
      (u) =>
        `  <url>\n    <loc>${esc(u)}</loc>\n    <changefreq>weekly</changefreq>\n    <priority>0.7</priority>\n  </url>\n`,
    )
    .join("");
  const sitemap = await readFile(sitemapFile, "utf8");
  await writeFile(
    sitemapFile,
    sitemap.replace("</urlset>", () => `${entries}</urlset>`),
  );
}

let landingCount = 0;
try {
  const pages = await landingPages();
  const urls = [];
  for (const [route, data] of pages) {
    const routePath = landingPath(route);
    setLandingSnapshot(routePath, data);
    const json = JSON.stringify({ path: routePath, data }).replace(/</g, "\\u003c");
    for (const lang of LANGS) {
      const seo = landingSeo(route, lang);
      location.pathname = withLang(lang, routePath);
      const body = await renderApp();
      const html = applyHead(forLang(template, lang), seo)
        .replace(ROOT, () => `<div id="root">${body}</div>`)
        .replace(
          "</body>",
          () =>
            `<script type="application/json" id="${LANDING_SNAPSHOT_ID}">${json}</script></body>`,
        );
      const file = fileFor(lang, routePath);
      await mkdir(path.dirname(file), { recursive: true });
      await writeFile(file, html);
      urls.push(seo.canonical);
    }
  }
  setLandingSnapshot("", null);
  await appendToSitemap(urls);
  landingCount = urls.length;
} catch (e) {
  console.warn(`prerender: landing pages skipped (${base}: ${e.message})`);
}
await appendToSitemap(langUrls);

await rm(ssrOut, { recursive: true, force: true });
console.log(
  `prerendered ${count} routes in ${LANGS.length} languages` +
    (snapshot ? `, home page panchang for ${snapshot.date}` : "") +
    (landingCount ? `, ${landingCount} landing pages` : ""),
);

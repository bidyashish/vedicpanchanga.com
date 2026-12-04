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
  SEO_BY_VIEW,
  setPanchangSnapshot,
  VIEW_PATH,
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
  return html;
}

const template = await readFile(path.join(dist, "index.html"), "utf8");
const ROOT = '<div id="root"></div>';
if (!template.includes(ROOT))
  throw new Error("prerender: root element not found in dist/index.html");

let count = 0;
for (const [view, routePath] of Object.entries(VIEW_PATH)) {
  const seo = SEO_BY_VIEW[view];
  let html = applyHead(template, seo);
  // Signed-in / noindex pages keep an empty root: nothing to show a crawler.
  if (!seo.noindex) {
    location.pathname = routePath;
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
  const file = path.join(dist, routePath === "/" ? "index.html" : `${routePath}.html`);
  await mkdir(path.dirname(file), { recursive: true });
  await writeFile(file, html);
  count += 1;
}
if (snapshot) await writeFile(path.join(dist, "prerender-date.txt"), `${snapshot.date}\n`);

// ---- Search landing pages ----
async function api(pathAndQuery, body) {
  const res = await fetch(`${base}/api${pathAndQuery}`, {
    method: body ? "POST" : "GET",
    headers: body ? { "Content-Type": "application/json" } : undefined,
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

let landingCount = 0;
try {
  const pages = await landingPages();
  const urls = [];
  for (const [route, data] of pages) {
    const routePath = landingPath(route);
    const seo = landingSeo(route);
    setLandingSnapshot(routePath, data);
    location.pathname = routePath;
    const body = await renderApp();
    const json = JSON.stringify({ path: routePath, data }).replace(/</g, "\\u003c");
    const html = applyHead(template, seo)
      .replace(ROOT, () => `<div id="root">${body}</div>`)
      .replace(
        "</body>",
        () => `<script type="application/json" id="${LANDING_SNAPSHOT_ID}">${json}</script></body>`,
      );
    const file = path.join(dist, `${routePath}.html`);
    await mkdir(path.dirname(file), { recursive: true });
    await writeFile(file, html);
    urls.push(seo.canonical);
  }
  setLandingSnapshot("", null);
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
  landingCount = urls.length;
} catch (e) {
  console.warn(`prerender: landing pages skipped (${base}: ${e.message})`);
}

await rm(ssrOut, { recursive: true, force: true });
console.log(
  `prerendered ${count} routes` +
    (snapshot ? `, home page panchang for ${snapshot.date}` : "") +
    (landingCount ? `, ${landingCount} landing pages` : ""),
);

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
} = await import(pathToFileURL(path.join(ssrOut, "entry-prerender.js")).href);

/** Today's panchang for the default city, or null when no backend answers. */
async function fetchPanchangSnapshot() {
  const base = process.env.PRERENDER_BACKEND_URL ?? "http://127.0.0.1:8001";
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
await rm(ssrOut, { recursive: true, force: true });
console.log(
  `prerendered ${count} routes` + (snapshot ? `, home page panchang for ${snapshot.date}` : ""),
);

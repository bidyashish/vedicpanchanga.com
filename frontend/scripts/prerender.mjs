// Post-build step (`npm run build`): writes dist/<route>.html for every route
// with that route's <title>, description, canonical and social tags plus the
// server-rendered page, so crawlers get per-URL HTML without running
// JavaScript. The browser still boots the normal SPA on top.
//
// nginx serves these through `try_files $uri $uri.html $uri/ /index.html`
// (infra/setup-vps.sh). Flat files, not <route>/index.html: a directory would
// make nginx 301 `/kundali` to `/kundali/`, away from the canonical URL.
// Unknown paths fall back to dist/index.html (the panchang page) as before.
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
const { renderApp, SEO_BY_VIEW, VIEW_PATH } = await import(
  pathToFileURL(path.join(ssrOut, "entry-prerender.js")).href
);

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
  }
  const file = path.join(dist, routePath === "/" ? "index.html" : `${routePath}.html`);
  await mkdir(path.dirname(file), { recursive: true });
  await writeFile(file, html);
  count += 1;
}
await rm(ssrOut, { recursive: true, force: true });
console.log(`prerendered ${count} routes`);

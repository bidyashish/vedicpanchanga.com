// Generates the iOS app's bundled translation resources from the web app's
// sources, so both clients share one set of translations.
//
//   node ios/scripts/gen-i18n.mjs          (or: make ios-i18n)
//
// Reads (never writes) under frontend/src:
//   i18n/locales/<lang>.ts   UI strings            -> <lang>.json "ui"
//   i18n/astro.ts            planet / sign / ... names -> <lang>.json "astro", "signShort"
//   lib/vargas.ts            divisional-chart names -> <lang>.json "vargaNames", "vargaSubs"
//   pages/articles/*.tsx     /learn/* article layouts -> articles.json
//   lib/festivalThemes.ts    festival glyph + gradient -> festival-themes.json
//
// Needs Node 23.6+ (built-in TypeScript type stripping) and no dependencies.
// The .ts files are imported for real rather than regex-parsed; a small
// loader hook stubs the React-only "@/i18n" import and re-exports the two
// module-private dictionaries.

import { registerHooks } from "node:module";
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const SRC = join(HERE, "..", "..", "frontend", "src");
const OUT = join(HERE, "..", "VedicPanchanga", "Resources", "i18n");

const LANGS = [
  "en", "hi", "ta", "bn", "ne", "zh", "ja", "es", "de", "pt", "fr", "ru", "ar", "fa", "he",
];

const STUB = "data:text/javascript,export const useI18n = () => ({ lang: 'en' });";
const EXTRA_EXPORTS = {
  "astro.ts": "\nexport { DICTS as __DICTS, SIGN_SHORT_I18N as __SIGN_SHORT };\n",
  "vargas.ts": "\nexport { DICTS as __DICTS, NAMES_EN as __NAMES_EN };\n",
  "festivalThemes.ts": "\nexport { THEMES as __THEMES };\n",
};

registerHooks({
  resolve(specifier, context, nextResolve) {
    if (specifier === "@/i18n") return { url: STUB, shortCircuit: true };
    return nextResolve(specifier, context);
  },
  load(url, context, nextLoad) {
    const result = nextLoad(url, context);
    const extra = EXTRA_EXPORTS[url.split("/").pop()];
    if (!extra || !url.startsWith("file:")) return result;
    return { ...result, source: String(result.source) + extra };
  },
});

const load = (rel) => import(pathToFileURL(join(SRC, rel)).href);

const astro = await load("i18n/astro.ts");
const vargas = await load("lib/vargas.ts");
const themes = await load("lib/festivalThemes.ts");

mkdirSync(OUT, { recursive: true });
const write = (name, value) =>
  writeFileSync(join(OUT, name), JSON.stringify(value, null, 1) + "\n");

const en = (await load("i18n/locales/en.ts")).default;
for (const lang of LANGS) {
  const ui = (await load(`i18n/locales/${lang}.ts`)).default;
  const missing = Object.keys(en).filter((k) => !(k in ui));
  if (missing.length) {
    throw new Error(`${lang}.ts is missing ${missing.length} keys, e.g. ${missing[0]}`);
  }
  const varga = vargas.__DICTS[lang];
  write(`${lang}.json`, {
    ui,
    astro: astro.__DICTS[lang] ?? {},
    signShort: astro.__SIGN_SHORT[lang === "ne" ? "hi" : lang] ?? [],
    vargaNames: varga?.names ?? (lang === "en" ? vargas.__NAMES_EN : {}),
    vargaSubs: varga?.subs ?? {},
  });
}

// ── /learn/* articles ────────────────────────────────────────────────────
// Each article is JSX that only arranges t() keys, so its layout can be read
// off the source in order: Section titles, paragraphs, list items, FAQ
// questions and richText() links.

const ARTICLE_SLUGS = {
  WhatIsKundali: "kundali",
  NinePlanets: "planets",
  UnderstandingPanchang: "panchang",
  VimshottariDasha: "dasha",
  Nakshatras: "nakshatras",
  MoonSignVsSunSign: "rashi",
  DivisionalCharts: "vargas",
};

const TOKEN = new RegExp(
  [
    String.raw`<(ul|ol)\b`, // 1 list open
    String.raw`</(ul|ol)>`, // 2 list close
    String.raw`<Section title=\{t\("([a-z0-9_]+)"\)\}`, // 3 heading
    String.raw`richText\(\s*t\("([a-z0-9_]+)"\),\s*\[([\s\S]*?)\]\s*,?\s*\)`, // 4,5 rich
    String.raw`(PLANET_GUIDE)\.map`, // 6 planet guide block
    String.raw`(font-semibold)">\{t\("([a-z0-9_]+)"\)\}`, // 7,8 bold line
    String.raw`\{t\("([a-z0-9_]+)"\)\}`, // 9 plain text
  ].join("|"),
  "g",
);

function parseArticle(file) {
  const source = readFileSync(join(SRC, "pages", "articles", file), "utf8");
  const title = /title=\{t\("([a-z0-9_]+)"\)\}/.exec(source)?.[1];
  const intro = /intro=\{t\("([a-z0-9_]+)"\)\}/.exec(source)?.[1];
  // Body starts after the <ArticleLayout ...> opening tag (skips crumbs).
  const body = source.slice(source.indexOf(">", source.indexOf("crumbs=") + 1));
  const blocks = [];
  let list = null;
  let skipUntil = -1;
  for (const m of body.matchAll(TOKEN)) {
    if (m.index < skipUntil) continue;
    const kind = list === "ul" ? "bullet" : list === "ol" ? "number" : "paragraph";
    if (m[1]) list = m[1];
    else if (m[2]) list = null;
    else if (m[3]) blocks.push({ kind: "heading", key: m[3] });
    else if (m[4]) {
      const links = [...m[5].matchAll(/label:\s*t\("([a-z0-9_]+)"\),\s*href:\s*"([^"]+)"/g)].map(
        (l) => ({ label: l[1], href: l[2] }),
      );
      blocks.push({ kind, key: m[4], links });
    } else if (m[6]) {
      blocks.push({ kind: "planetGuide" });
      // Skip the t() calls inside the .map() body up to the next Section.
      const next = body.indexOf("<Section", m.index);
      skipUntil = next === -1 ? body.length : next;
    } else if (m[7]) blocks.push({ kind: "bold", key: m[8] });
    else if (m[9]) blocks.push({ kind, key: m[9] });
  }
  if (!title || !intro || blocks.length === 0) throw new Error(`could not parse ${file}`);
  for (const b of blocks) {
    if (b.key && !(b.key in en)) throw new Error(`${file}: unknown key ${b.key}`);
  }
  return { title, intro, blocks };
}

const articles = [];
for (const file of readdirSync(join(SRC, "pages", "articles")).sort()) {
  const slug = ARTICLE_SLUGS[file.replace(/\.tsx$/, "")];
  if (slug) articles.push({ slug, ...parseArticle(file) });
}
if (articles.length !== Object.keys(ARTICLE_SLUGS).length) {
  throw new Error("an article page was added or renamed; update ARTICLE_SLUGS");
}
write("articles.json", articles);

write("festival-themes.json", themes.__THEMES);

console.log(
  `ios i18n: ${LANGS.length} locales x ${Object.keys(en).length} keys, ` +
    `${articles.length} articles, ${Object.keys(themes.__THEMES).length} festival themes -> ${OUT}`,
);

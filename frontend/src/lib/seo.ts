import { URL_LANGS, withLang } from "@/i18n/paths";

const SITE = "https://vedicpanchanga.com";

export type RouteSeo = {
  title: string;
  description: string;
  canonical: string;
  keywords?: string;
  noindex?: boolean;
  /** hreflang links: the same page in every language (absent = one URL only). */
  alternates?: Array<{ hreflang: string; href: string }>;
};

/** The hreflang set for an app path: English at the root (also x-default)
 * plus one URL per prefixed language. */
export function langAlternates(path: string): Array<{ hreflang: string; href: string }> {
  return [
    { hreflang: "en", href: SITE + path },
    ...URL_LANGS.map((l) => ({ hreflang: l, href: SITE + withLang(l, path) })),
    { hreflang: "x-default", href: SITE + path },
  ];
}

function setMeta(name: string, content: string, attr: "name" | "property" = "name") {
  let el = document.head.querySelector<HTMLMetaElement>(`meta[${attr}="${name}"]`);
  if (!el) {
    el = document.createElement("meta");
    el.setAttribute(attr, name);
    document.head.appendChild(el);
  }
  el.setAttribute("content", content);
}

function setLink(rel: string, href: string) {
  let el = document.head.querySelector<HTMLLinkElement>(`link[rel="${rel}"]`);
  if (!el) {
    el = document.createElement("link");
    el.setAttribute("rel", rel);
    document.head.appendChild(el);
  }
  el.setAttribute("href", href);
}

export function applySeo({
  title,
  description,
  canonical,
  keywords,
  noindex,
  alternates,
}: RouteSeo) {
  document.title = title;
  setMeta("description", description);
  setMeta("og:title", title, "property");
  setMeta("og:description", description, "property");
  setMeta("og:url", canonical, "property");
  setMeta("og:type", "website", "property");
  setMeta("og:site_name", "Vedic Panchanga", "property");
  setMeta("og:image", "https://vedicpanchanga.com/og-image.png", "property");
  setMeta("twitter:card", "summary_large_image");
  setMeta("twitter:title", title);
  setMeta("twitter:description", description);
  setMeta("twitter:image", "https://vedicpanchanga.com/og-image.png");
  setLink("canonical", canonical);
  document.head.querySelectorAll('link[rel="alternate"][hreflang]').forEach((el) => el.remove());
  for (const a of alternates ?? []) {
    const el = document.createElement("link");
    el.rel = "alternate";
    el.hreflang = a.hreflang;
    el.href = a.href;
    document.head.appendChild(el);
  }
  if (keywords) setMeta("keywords", keywords);
  setMeta(
    "robots",
    noindex ? "noindex, follow" : "index, follow, max-image-preview:large, max-snippet:-1",
  );
}

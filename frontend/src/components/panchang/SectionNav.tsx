import { useEffect, useState } from "react";
import { useI18n } from "@/i18n";

interface Item {
  id: string;
  label: string;
}

/** Sticky "jump to section" strip for the long Panchang page. The list is
 * read from the rendered sections, so the ones a day or a location does not
 * have (Tamil calendar, Gowri, Tyajyam ...) never show a dead chip.
 * Buttons, not `#hash` links: the app treats a URL hash as a legacy route. */
export function SectionNav({ watch }: { watch: unknown }) {
  const { t, lang } = useI18n();
  const [items, setItems] = useState<Item[]>([]);

  useEffect(() => {
    const found: Item[] = [];
    document.querySelectorAll<HTMLElement>("section[id^='section-']").forEach((el) => {
      const label = el.querySelector("h3")?.textContent?.trim();
      if (label) found.push({ id: el.id, label });
    });
    setItems(found);
  }, [watch, lang]);

  if (items.length < 2) return null;
  return (
    <nav
      aria-label={t("panchang_jump_nav")}
      data-testid="panchang-section-nav"
      className="sticky top-12 sm:top-14 z-20 -mx-1 overflow-x-auto rounded-md border border-parchment-200 bg-parchment-50/95 px-2 py-1.5 backdrop-blur"
    >
      <ul className="flex gap-1.5">
        {items.map((item) => (
          <li key={item.id} className="shrink-0">
            <button
              type="button"
              onClick={() =>
                document.getElementById(item.id)?.scrollIntoView({ behavior: "smooth" })
              }
              className="min-h-8 whitespace-nowrap rounded-full border border-parchment-200 bg-parchment-100 px-3 text-mini font-medium text-ink hover:border-saffron hover:text-saffron focus:outline-none focus-visible:ring-2 focus-visible:ring-saffron"
            >
              {item.label}
            </button>
          </li>
        ))}
      </ul>
    </nav>
  );
}

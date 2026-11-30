import { useEffect, useId, useRef, useState } from "react";
import { geocode } from "@/lib/api";
import type { LocationChoice, NominatimResult } from "@/types/api";
import { MandalaLoader } from "@/components/common/MandalaLoader";

export function CitySearch({
  value,
  onSelect,
  label,
  placeholder,
  testIdPrefix = "city-search",
}: {
  value?: string;
  onSelect: (loc: LocationChoice) => void;
  label?: string;
  placeholder?: string;
  testIdPrefix?: string;
}) {
  const [query, setQuery] = useState(value ?? "");
  const [results, setResults] = useState<NominatimResult[]>([]);
  const [open, setOpen] = useState(false);
  const [loading, setLoading] = useState(false);
  const debounceRef = useRef<number | undefined>(undefined);
  const boxRef = useRef<HTMLDivElement | null>(null);
  const inputId = useId();

  useEffect(() => setQuery(value ?? ""), [value]);

  useEffect(() => {
    const handler = (e: MouseEvent) => {
      if (boxRef.current && !boxRef.current.contains(e.target as Node)) setOpen(false);
    };
    document.addEventListener("mousedown", handler);
    return () => document.removeEventListener("mousedown", handler);
  }, []);

  const onChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const v = e.target.value;
    setQuery(v);
    setOpen(true);
    if (debounceRef.current) window.clearTimeout(debounceRef.current);
    if (v.length < 2) {
      setResults([]);
      return;
    }
    debounceRef.current = window.setTimeout(async () => {
      setLoading(true);
      const res = await geocode(v, 6);
      setResults(res);
      setLoading(false);
    }, 400);
  };

  const choose = (r: NominatimResult) => {
    setQuery(r.display_name);
    setOpen(false);
    onSelect({
      place_name: r.display_name,
      latitude: parseFloat(r.lat),
      longitude: parseFloat(r.lon),
      timezone: null,
    });
  };

  return (
    <div className="relative" ref={boxRef}>
      {label && (
        <label className="field-label" htmlFor={inputId}>
          {label}
        </label>
      )}
      <div className="relative">
        <input
          data-testid={`${testIdPrefix}-input`}
          id={inputId}
          type="text"
          value={query}
          onChange={onChange}
          onKeyDown={(e) => e.key === "Escape" && setOpen(false)}
          onFocus={() => query.length >= 2 && setOpen(true)}
          placeholder={placeholder ?? "Search city…"}
          className="field"
        />
        {loading && (
          <div className="absolute end-3 top-1/2 -translate-y-1/2 text-crimson">
            <MandalaLoader size={18} />
          </div>
        )}
      </div>
      {open && results.length > 0 && (
        <ul
          data-testid={`${testIdPrefix}-results`}
          className="absolute z-30 mt-1 w-full bg-parchment-50 border border-parchment-200 rounded-sm shadow-lift max-h-64 overflow-auto"
        >
          {results.map((r, i) => (
            <li key={r.place_id} className="border-b border-parchment-200/50 last:border-0">
              <button
                type="button"
                data-testid={`${testIdPrefix}-option-${i}`}
                onClick={() => choose(r)}
                className="w-full px-3 py-2 text-start text-sm text-ink hover:bg-parchment-100 focus:outline-none focus-visible:bg-parchment-100"
              >
                {r.display_name}
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

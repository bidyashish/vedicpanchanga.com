import { useEffect, useRef } from "react";
import type { KeyboardEvent } from "react";

import { addDays } from "@/components/calendar/markers";

const KEY_STEP: Record<string, number> = {
  ArrowUp: -7,
  ArrowDown: 7,
  PageUp: -28,
  PageDown: 28,
};

/**
 * Roving-tabindex keyboard model shared by the month grids: arrow keys move
 * the selection a day / week, Page Up / Down a month, and the newly selected
 * cell (`[data-date]` inside `gridRef`) takes focus - also when the move
 * crossed into another month and the grid was re-fetched (`data` changed).
 */
export function useGridKeyboard(selected: string, onSelect: (iso: string) => void, data: unknown) {
  const gridRef = useRef<HTMLDivElement>(null);
  const refocus = useRef(false);

  useEffect(() => {
    if (!refocus.current) return;
    const el = gridRef.current?.querySelector<HTMLButtonElement>(`[data-date="${selected}"]`);
    if (el) {
      el.focus();
      refocus.current = false;
    }
  }, [selected, data]);

  const onKeyDown = (e: KeyboardEvent<HTMLDivElement>) => {
    // The grid mirrors in RTL, so the left arrow moves forward in time there.
    const forward = document.documentElement.dir === "rtl" ? "ArrowLeft" : "ArrowRight";
    const back = forward === "ArrowLeft" ? "ArrowRight" : "ArrowLeft";
    const step = KEY_STEP[e.key] ?? (e.key === forward ? 1 : e.key === back ? -1 : 0);
    if (!step) return;
    e.preventDefault();
    refocus.current = true;
    onSelect(addDays(selected, step));
  };

  return { gridRef, onKeyDown };
}

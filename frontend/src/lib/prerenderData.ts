// Today's panchang for the default city, captured by scripts/prerender.mjs at
// build time. The build renders the home page from it (so crawlers get real
// content) and embeds it in dist/index.html as a JSON data block, which lets
// the browser paint the page before its own request returns.
import type { PanchangData } from "@/types/api";

export const PANCHANG_SNAPSHOT_ID = "prerender-panchang";

let snapshot: PanchangData | null | undefined;
let fromBuild = false;

/** Build time only (entry-prerender): the snapshot to render the home page with. */
export function setPanchangSnapshot(data: PanchangData | null): void {
  snapshot = data;
  fromBuild = true;
}

/**
 * The embedded snapshot when it is still right for this visit: same calendar
 * date as `today` and the same place. Null otherwise (the page then loads
 * normally).
 */
export function panchangSnapshot(
  today: string,
  latitude: number,
  longitude: number,
): PanchangData | null {
  if (snapshot === undefined) {
    snapshot = null;
    try {
      const text = document.getElementById(PANCHANG_SNAPSHOT_ID)?.textContent;
      if (text) snapshot = JSON.parse(text) as PanchangData;
    } catch {
      snapshot = null;
    }
  }
  if (!snapshot) return null;
  const samePlace =
    Math.abs(snapshot.location.latitude - latitude) < 0.001 &&
    Math.abs(snapshot.location.longitude - longitude) < 0.001;
  if (!samePlace) return null;
  return fromBuild || snapshot.date === today ? snapshot : null;
}

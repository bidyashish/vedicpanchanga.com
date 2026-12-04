// Today's panchang for the default city, captured by scripts/prerender.mjs at
// build time. The build renders the home page from it (so crawlers get real
// content) and embeds it in dist/index.html as a JSON data block, which lets
// the browser paint the page before its own request returns.
import type { LandingData } from "@/lib/landing";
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

// ---- Search landing pages (src/lib/landing.ts) ----
// Same idea: the build renders each landing page from its data and embeds
// that data in the page, keyed by path so it is never used for another URL.

export const LANDING_SNAPSHOT_ID = "prerender-landing";

interface LandingSnapshot {
  path: string;
  data: LandingData;
}

let landing: LandingSnapshot | null | undefined;

/** Build time only: the data to render the landing page at `path` with. */
export function setLandingSnapshot(path: string, data: LandingData | null): void {
  landing = data ? { path, data } : null;
}

export function landingSnapshot(path: string): LandingData | null {
  if (landing === undefined) {
    landing = null;
    try {
      const text = document.getElementById(LANDING_SNAPSHOT_ID)?.textContent;
      if (text) landing = JSON.parse(text) as LandingSnapshot;
    } catch {
      landing = null;
    }
  }
  return landing && landing.path === path ? landing.data : null;
}

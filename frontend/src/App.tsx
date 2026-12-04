import { lazy, Suspense, useEffect, useRef, useState } from "react";
import { TopBar } from "@/components/shell/TopBar";
import { NotificationBanner } from "@/components/shell/NotificationBanner";
import { Footer } from "@/components/shell/Footer";
import { MandalaLoader } from "@/components/common/MandalaLoader";
import { applySeo } from "@/lib/seo";
import { fetchGeoIP } from "@/lib/api";
import { AD_SLOT_FOOTER, loadAdSense } from "@/lib/adsense";
import { AdSlot } from "@/components/common/AdSlot";
import { loadGtag } from "@/lib/gtag";
import { landingPath, landingSeo, parseLandingPath } from "@/lib/landing";
import { useAuth } from "@/auth";
import { AuthModal } from "@/components/account/AuthModal";
import type { LocationChoice } from "@/types/api";

const KundaliPage = lazy(() =>
  import("@/pages/KundaliPage").then((m) => ({ default: m.KundaliPage })),
);
const PanchangPage = lazy(() =>
  import("@/pages/PanchangPage").then((m) => ({ default: m.PanchangPage })),
);
const MuhurtaPage = lazy(() =>
  import("@/pages/MuhurtaPage").then((m) => ({ default: m.MuhurtaPage })),
);
const TransitsPage = lazy(() =>
  import("@/pages/TransitsPage").then((m) => ({ default: m.TransitsPage })),
);
const FestivalsPage = lazy(() =>
  import("@/pages/FestivalsPage").then((m) => ({ default: m.FestivalsPage })),
);
const CalendarPage = lazy(() =>
  import("@/pages/CalendarPage").then((m) => ({ default: m.CalendarPage })),
);
const FrequencyPage = lazy(() =>
  import("@/pages/FrequencyPage").then((m) => ({ default: m.FrequencyPage })),
);
const PrivacyPage = lazy(() =>
  import("@/pages/PrivacyPage").then((m) => ({ default: m.PrivacyPage })),
);
const TermsPage = lazy(() => import("@/pages/TermsPage").then((m) => ({ default: m.TermsPage })));
const AccountPage = lazy(() =>
  import("@/pages/AccountPage").then((m) => ({ default: m.AccountPage })),
);
const LandingPage = lazy(() =>
  import("@/pages/LandingPage").then((m) => ({ default: m.LandingPage })),
);
const WhatIsKundali = lazy(() =>
  import("@/pages/articles/WhatIsKundali").then((m) => ({ default: m.WhatIsKundali })),
);
const NinePlanets = lazy(() =>
  import("@/pages/articles/NinePlanets").then((m) => ({ default: m.NinePlanets })),
);
const UnderstandingPanchang = lazy(() =>
  import("@/pages/articles/UnderstandingPanchang").then((m) => ({
    default: m.UnderstandingPanchang,
  })),
);
const VimshottariDasha = lazy(() =>
  import("@/pages/articles/VimshottariDasha").then((m) => ({ default: m.VimshottariDasha })),
);
const Nakshatras = lazy(() =>
  import("@/pages/articles/Nakshatras").then((m) => ({ default: m.Nakshatras })),
);
const MoonSignVsSunSign = lazy(() =>
  import("@/pages/articles/MoonSignVsSunSign").then((m) => ({ default: m.MoonSignVsSunSign })),
);
const DivisionalCharts = lazy(() =>
  import("@/pages/articles/DivisionalCharts").then((m) => ({ default: m.DivisionalCharts })),
);

export type View =
  | "kundali"
  | "panchang"
  | "muhurta"
  | "transits"
  | "festivals"
  | "calendar"
  | "frequency"
  | "privacy"
  | "terms"
  | "account"
  | "learn-kundali"
  | "learn-planets"
  | "learn-panchang"
  | "learn-dasha"
  | "learn-nakshatras"
  | "learn-rashi"
  | "learn-vargas";

// The search landing pages (lib/landing.ts) are one extra view whose path
// carries its own parameters, so it has no entry in VIEW_PATH / SEO_BY_VIEW.
type AppView = View | "landing";

const MONETIZED_VIEWS = new Set<AppView>([
  "landing",
  "panchang",
  "kundali",
  "muhurta",
  "transits",
  "festivals",
  "calendar",
  "frequency",
  "learn-kundali",
  "learn-planets",
  "learn-panchang",
  "learn-dasha",
  "learn-nakshatras",
  "learn-rashi",
  "learn-vargas",
]);

const SITE = "https://vedicpanchanga.com";

export const VIEW_PATH: Record<View, string> = {
  panchang: "/",
  kundali: "/kundali",
  muhurta: "/muhurta",
  transits: "/transits",
  festivals: "/festivals",
  calendar: "/calendar",
  frequency: "/frequency",
  privacy: "/privacy",
  terms: "/terms",
  account: "/account",
  "learn-kundali": "/learn/kundali",
  "learn-planets": "/learn/planets",
  "learn-panchang": "/learn/panchang",
  "learn-dasha": "/learn/dasha",
  "learn-nakshatras": "/learn/nakshatras",
  "learn-rashi": "/learn/rashi",
  "learn-vargas": "/learn/vargas",
};

export const SEO_BY_VIEW: Record<
  View,
  { title: string; description: string; canonical: string; keywords?: string; noindex?: boolean }
> = {
  panchang: {
    title: "Vedic Panchanga - Free Drik Panchang, Kundali & Muhurta Calculator",
    description:
      "Free Vedic Panchanga calculator: daily Drik Panchang, North & South Indian Kundali (birth chart), Vimshottari Dasha, divisional charts, and Muhurta finder. Sidereal Lahiri, Swiss Ephemeris precision.",
    canonical: `${SITE}/`,
    keywords:
      "vedic panchanga, drik panchang, panchang today, tithi, nakshatra, yoga, karana, sunrise sunset, hindu calendar, jyotisha",
  },
  kundali: {
    title: "Free Kundali - North & South Indian Birth Chart Calculator · Vedic Panchanga",
    description:
      "Generate a Kundali (Vedic birth chart) in North or South Indian style: planetary positions, 16 divisional charts, Vimshottari Dasha, Ashtakavarga. Lahiri ayanamsa, Swiss Ephemeris precision.",
    canonical: `${SITE}/kundali`,
    keywords:
      "kundali, birth chart, vedic astrology, jyotish, navamsa, vimshottari dasha, ashtakavarga, divisional charts, north indian chart, south indian chart, planetary positions",
  },
  muhurta: {
    title: "Muhurta Finder - Auspicious Timings for Any Undertaking · Vedic Panchanga",
    description:
      "Find auspicious muhurta windows by purpose, date range and location. Purpose-based scoring with explainable reasons; native filters for Chandrabalam and Tarabalam.",
    canonical: `${SITE}/muhurta`,
    keywords:
      "muhurta, shubh muhurat, auspicious time, vedic timing, chandrabalam, tarabalam, electional astrology, griha pravesh muhurat, vivah muhurat",
  },
  transits: {
    title: "Planetary Transits - Sign, Nakshatra & Retrograde Timeline · Vedic Panchanga",
    description:
      "Year-long Vedic planetary transit timeline: sign ingresses, nakshatra changes, retrograde stations for all 12 planets including Uranus, Neptune, Pluto. Sidereal Lahiri.",
    canonical: `${SITE}/transits`,
    keywords:
      "planetary transits, gochar, saturn transit, jupiter transit, rahu ketu transit, retrograde planets, nakshatra transit, vedic astrology transits",
  },
  festivals: {
    title: "Hindu Festival Calendar - Exact Dates & Puja Timings for Your City · Vedic Panchanga",
    description:
      "Hindu festival calendar computed for your city: Diwali, Holi, Navratri, Durga Puja, Ekadashi, Sankranti, eclipses and Pitru Paksha Shraddha dates with exact local tithi and puja timings, in 15 languages.",
    canonical: `${SITE}/festivals`,
    keywords:
      "hindu festivals, hindu calendar, festival dates by city, pitru paksha shraddha dates, ekadashi dates, navratri dates, diwali date, holi date, sankranti dates, adhika masa, chaturmas, hindu vrat calendar",
  },
  calendar: {
    title: "Tamil Daily & Monthly Calendar - Panchangam, Tithi, Nakshatra · Vedic Panchanga",
    description:
      "Tamil and Hindu calendar for your city: a month grid with Tamil date, tithi, nakshatra, Pradosham, Ekadashi, Shashti, Krittikai and festival markers, plus the full daily Panchangam with Rahu Kalam, Yamagandam, Gulikai and Chandrashtama.",
    canonical: `${SITE}/calendar`,
    keywords:
      "tamil calendar, tamil daily calendar, tamil monthly calendar, tamil panchangam, pradosham dates, ekadashi dates, sashti viratham, krittikai, amavasai, pournami, rahu kalam today, chandrashtama",
  },
  frequency: {
    title:
      "Free Healing Frequency Generator - Solfeggio, Chakra, OM & Navagraha Tones · Vedic Panchanga",
    description:
      "Free online healing frequency generator with Solfeggio tones (174-963 Hz), 7 Chakra frequencies, Vedic OM (136.1 Hz), Navagraha planetary tones, Schumann resonance, and White/Pink/Brown noise. Sine, square, sawtooth and triangle waveforms. No download needed.",
    canonical: `${SITE}/frequency`,
    keywords:
      "healing frequency generator, solfeggio frequencies, 528 hz, 432 hz, chakra healing tones, om frequency, 136.1 hz, navagraha frequency, schumann resonance, white noise generator, pink noise, brown noise, sound healing, meditation tones, frequency therapy, binaural tones",
  },
  privacy: {
    title: "Privacy Policy · Vedic Panchanga",
    description: "How vedicpanchanga.com handles your data.",
    canonical: `${SITE}/privacy`,
  },
  terms: {
    title: "Terms of Use · Vedic Panchanga",
    description: "Terms governing the use of vedicpanchanga.com.",
    canonical: `${SITE}/terms`,
  },
  account: {
    title: "Your Account · Vedic Panchanga",
    description: "Manage your Vedic Panchanga account, saved charts and ad-free subscription.",
    canonical: `${SITE}/account`,
    noindex: true,
  },
  "learn-kundali": {
    title: "What Is a Kundali? Beginner's Guide to the Vedic Birth Chart · Vedic Panchanga",
    description:
      "A clear beginner's guide to the kundali (Vedic birth chart): what it is, how the ascendant, houses, signs and planets fit together, and how to read a janam kundali step by step.",
    canonical: `${SITE}/learn/kundali`,
    keywords:
      "what is a kundali, janam kundali, vedic birth chart, lagna, ascendant, rashi, houses in astrology, how to read kundali",
  },
  "learn-planets": {
    title: "The 9 Planets (Navagraha) in Vedic Astrology · Vedic Panchanga",
    description:
      "A complete beginner's guide to the nine planets (navagraha) in Vedic astrology: what the Sun, Moon, Mars, Mercury, Jupiter, Venus, Saturn, Rahu and Ketu signify in a kundali.",
    canonical: `${SITE}/learn/planets`,
    keywords:
      "navagraha, nine planets vedic astrology, grahas, planet significations, karaka, benefic malefic planets",
  },
  "learn-panchang": {
    title: "Understanding Panchang: Tithi, Nakshatra, Yoga, Karana, Vara · Vedic Panchanga",
    description:
      "A beginner's guide to the panchang (Hindu almanac): what tithi, nakshatra, yoga, karana and vara mean, how they are calculated, and how to read the daily panchang.",
    canonical: `${SITE}/learn/panchang`,
    keywords:
      "what is panchang, panchanga, tithi, nakshatra, yoga, karana, vara, hindu calendar, drik panchang",
  },
  "learn-dasha": {
    title: "Vimshottari Dasha Explained: The Vedic Timeline of Your Life · Vedic Panchanga",
    description:
      "A beginner's guide to Vimshottari Dasha: how the 120-year planetary timeline works, the order and years of each mahadasha, antardasha and pratyantar sub-periods, and how to read your dasha.",
    canonical: `${SITE}/learn/dasha`,
    keywords:
      "vimshottari dasha, mahadasha, antardasha, pratyantar, planetary periods, dasha calculator, vedic astrology timeline",
  },
  "learn-nakshatras": {
    title: "The 27 Nakshatras: Your Vedic Birth Star Explained · Vedic Panchanga",
    description:
      "A beginner's guide to the 27 nakshatras (lunar mansions): what your janma nakshatra or birth star means, the four padas, and how nakshatras drive dasha, matching and muhurta.",
    canonical: `${SITE}/learn/nakshatras`,
    keywords:
      "nakshatra, 27 nakshatras, lunar mansions, birth star, janma nakshatra, pada, vedic astrology star",
  },
  "learn-rashi": {
    title: "Moon Sign vs Sun Sign: Why Vedic Astrology Uses the Moon · Vedic Panchanga",
    description:
      "Why your Vedic Moon sign (Chandra Rashi) differs from your Western Sun sign: the sidereal vs tropical zodiac, the ayanamsa, and which sign to read for what.",
    canonical: `${SITE}/learn/rashi`,
    keywords:
      "moon sign vs sun sign, chandra rashi, rashi, sidereal vs tropical, ayanamsa, vedic vs western astrology",
  },
  "learn-vargas": {
    title: "Divisional Charts (Vargas) Explained: Navamsa D9, D10 and More · Vedic Panchanga",
    description:
      "A beginner's guide to Vedic divisional charts (vargas): what D1, D9 Navamsa, D10 and other D-charts are for, how they are calculated, and why the Navamsa is so important.",
    canonical: `${SITE}/learn/vargas`,
    keywords:
      "divisional charts, vargas, navamsa, d9 chart, d10 chart, dashamsa, vargottama, vedic astrology",
  },
};

export const DEFAULT_LOCATION: LocationChoice = {
  place_name: "Ujjain, Madhya Pradesh, India",
  latitude: 23.1765,
  longitude: 75.7885,
  timezone: "Asia/Kolkata",
};

function viewFromPath(): AppView {
  const path = window.location.pathname.replace(/\/+$/, "") || "/";
  switch (path) {
    case "/kundali":
      return "kundali";
    case "/muhurta":
      return "muhurta";
    case "/transits":
      return "transits";
    case "/festivals":
      return "festivals";
    case "/calendar":
      return "calendar";
    case "/frequency":
      return "frequency";
    case "/privacy":
      return "privacy";
    case "/terms":
      return "terms";
    case "/account":
      return "account";
    case "/learn/kundali":
      return "learn-kundali";
    case "/learn/planets":
      return "learn-planets";
    case "/learn/panchang":
      return "learn-panchang";
    case "/learn/dasha":
      return "learn-dasha";
    case "/learn/nakshatras":
      return "learn-nakshatras";
    case "/learn/rashi":
      return "learn-rashi";
    case "/learn/vargas":
      return "learn-vargas";
    case "/panchang":
      return "panchang";
    case "/":
      return "panchang";
    default:
      return parseLandingPath(path) ? "landing" : "panchang";
  }
}

// Migrate any old hash-style URL (`/#panchang`) to the new clean path on
// first load so external links and indexed search results don't break.
function migrateHashOnce(): View | null {
  const hash = window.location.hash.replace("#", "");
  if (!hash) return null;
  const allowed: View[] = ["kundali", "panchang", "muhurta", "transits", "frequency"];
  const v = allowed.includes(hash as View) ? (hash as View) : null;
  if (!v) return null;
  window.history.replaceState(null, "", VIEW_PATH[v] + window.location.search);
  return v;
}

function PageSkeleton() {
  return (
    <div className="pt-3 sm:pt-4 pb-8 flex items-center justify-center py-16">
      <MandalaLoader size={56} />
    </div>
  );
}

export default function App() {
  const [view, setView] = useState<AppView>(() => migrateHashOnce() ?? viewFromPath());
  // A landing page is always entered by a full page load or back / forward,
  // so the path is already right whenever the view is "landing".
  const landing = view === "landing" ? parseLandingPath(window.location.pathname) : null;
  const [sharedLocation, setSharedLocation] = useState<LocationChoice>(DEFAULT_LOCATION);
  const { status: authStatus, isPremium } = useAuth();

  // Push the new path whenever the view changes from in-app navigation.
  // Drop query params so the URL stays clean; share links are built on demand.
  useEffect(() => {
    if (view === "landing") return;
    const desiredPath = VIEW_PATH[view];
    if (window.location.pathname === desiredPath) return;
    window.history.pushState(null, "", desiredPath);
  }, [view]);

  // Browser back/forward → re-derive the view from the URL.
  useEffect(() => {
    const sync = () => setView(viewFromPath());
    window.addEventListener("popstate", sync);
    return () => window.removeEventListener("popstate", sync);
  }, []);

  const geoFetchedRef = useRef(false);
  useEffect(() => {
    if (geoFetchedRef.current) return;
    geoFetchedRef.current = true;
    fetchGeoIP().then((geo) => {
      if (geo) {
        setSharedLocation({
          place_name: geo.place_name,
          latitude: geo.latitude,
          longitude: geo.longitude,
          timezone: null,
        });
      }
    });
  }, []);

  // Keep <title>, <meta>, canonical link in sync with the current route.
  useEffect(() => {
    if (view !== "landing") applySeo(SEO_BY_VIEW[view]);
    else if (landing) applySeo(landingSeo(landing));
    // `landing` is derived from the path, which only changes with the view.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [view]);

  // Auto ads: only on monetized routes, only once the session is known, and
  // never for Premium subscribers (that is the subscription's entitlement).
  // Waiting for authStatus === "ready" means a premium user never sees ads
  // flash in before /api/auth/me answers.
  useEffect(() => {
    if (!MONETIZED_VIEWS.has(view)) return;
    if (authStatus !== "ready" || isPremium) return;
    const id = window.setTimeout(() => {
      if (window.requestIdleCallback) {
        window.requestIdleCallback(() => loadAdSense());
      } else {
        loadAdSense();
      }
    }, 3000);
    return () => window.clearTimeout(id);
  }, [view, authStatus, isPremium]);

  useEffect(() => {
    const id = window.setTimeout(() => {
      if (window.requestIdleCallback) {
        window.requestIdleCallback(() => loadGtag());
      } else {
        loadGtag();
      }
    }, 2000);
    return () => window.clearTimeout(id);
  }, []);

  useEffect(() => {
    const id = window.setTimeout(() => {
      if (window.requestIdleCallback) {
        window.requestIdleCallback(() => {
          import("@/pages/KundaliPage");
          import("@/pages/MuhurtaPage");
        });
      }
    }, 5000);
    return () => window.clearTimeout(id);
  }, []);

  return (
    <div className="parchment-bg min-h-screen flex flex-col">
      <NotificationBanner />
      <TopBar
        view={view !== "landing" ? view : landing?.kind === "muhurat" ? "muhurta" : "festivals"}
        setView={setView}
      />

      <main
        id="main-content"
        className="flex-1 max-w-screen-3xl w-full mx-auto px-3 sm:px-6 lg:px-8"
      >
        <Suspense fallback={<PageSkeleton />}>
          {view === "kundali" && (
            <KundaliPage sharedLocation={sharedLocation} onLocationChange={setSharedLocation} />
          )}
          {view === "panchang" && <PanchangPage defaultLocation={sharedLocation} />}
          {view === "muhurta" && <MuhurtaPage defaultLocation={sharedLocation} />}
          {view === "transits" && <TransitsPage defaultLocation={sharedLocation} />}
          {view === "festivals" && <FestivalsPage defaultLocation={sharedLocation} />}
          {view === "calendar" && <CalendarPage defaultLocation={sharedLocation} />}
          {view === "frequency" && <FrequencyPage />}
          {view === "privacy" && <PrivacyPage />}
          {view === "terms" && <TermsPage />}
          {view === "account" && <AccountPage />}
          {landing && <LandingPage key={landingPath(landing)} route={landing} />}
          {view === "learn-kundali" && <WhatIsKundali />}
          {view === "learn-planets" && <NinePlanets />}
          {view === "learn-panchang" && <UnderstandingPanchang />}
          {view === "learn-dasha" && <VimshottariDasha />}
          {view === "learn-nakshatras" && <Nakshatras />}
          {view === "learn-rashi" && <MoonSignVsSunSign />}
          {view === "learn-vargas" && <DivisionalCharts />}
        </Suspense>
        {MONETIZED_VIEWS.has(view) && (
          <AdSlot key={view} slot={AD_SLOT_FOOTER} testId="ad-footer" />
        )}
      </main>

      <Footer />
      <AuthModal />
    </div>
  );
}

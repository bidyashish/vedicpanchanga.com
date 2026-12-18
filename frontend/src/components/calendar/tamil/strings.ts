import type { CalendarMarker } from "@/types/api";

/**
 * Fixed bilingual (Tamil • English) labels of the Tamil wall-calendar layout.
 * That layout is only rendered for `lang === "ta"`, so these do not go
 * through the 15-locale dictionaries.
 */
export const TA = {
  title: "தமிழ் நாட்காட்டி",
  titleEn: "Tamil Calendar",
  today: "இன்று",
  todayEn: "Today",
  filters: "வடிகட்டிகள்",
  muhurtham: "சுபமுகூர்த்தம்",
  viratham: "விரதம்",
  kari: "கரிநாள்",
  festival: "பண்டிகை",
  auspiciousTitle: "சுபமுகூர்த்த நாட்கள்",
  auspiciousTitleEn: "Auspicious Days",
  valarpirai: "வளர்பிறை",
  theipirai: "தேய்பிறை",
  muhurthamNote: "திருமண முகூர்த்தம், தேர்ந்தெடுத்த ஊருக்குக் கணக்கிடப்பட்டது.",
  muhurthamMore: "முகூர்த்த நேரங்கள்",
  noMuhurtham: "இந்த மாதம் திருமண முகூர்த்த நாள் இல்லை.",
  fastingTitle: "விரத நாட்கள்",
  fastingTitleEn: "Fasting & Festivals",
  cautionTitle: "கரிநாட்கள்",
  cautionTitleEn: "Caution Days",
  cautionNote: "சுபகாரியம் தவிர்க்கவும்",
  noKari: "இந்த மாதம் கரிநாள் இல்லை.",
  legendTitle: "குறியீடுகள்",
  legendTitleEn: "Legend",
  loading: "கணக்கிடப்படுகிறது...",
} as const;

/** Markers counted as vratham (fasting) days for the filter and the list. */
export const VIRATHAM: ReadonlySet<CalendarMarker> = new Set<CalendarMarker>([
  "amavasya",
  "pournami",
  "ekadashi",
  "pradosham",
  "shivaratri",
  "sankatahara_chaturthi",
  "shashti",
  "krittikai",
]);

export const MUHURTHAM_STYLE = { symbol: "✦", color: "var(--tc-gold)" };
// Not ▲: that is the Pradosham marker.
export const KARI_STYLE = { symbol: "⚠\uFE0E", color: "var(--tc-gold-text)" };

export type TamilFilter = "muhurtham" | "viratham" | "kari";

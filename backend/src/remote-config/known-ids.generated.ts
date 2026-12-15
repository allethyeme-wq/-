// GENERATED CODE - DO NOT EDIT BY HAND.
// Source: design/tokens/remote_ids.json, themes.json, motion.json
// Regenerate with: node packages/shared/tool/generate.mjs

export const KNOWN_SECTIONS: readonly string[] = [
  "home",
  "quran",
  "adhkar",
  "namesOfAllah",
  "tasbih",
  "prayer",
  "learn",
  "hifz",
  "poetry",
  "publishQuran",
  "mediaLibrary",
  "settings"
];
export const KNOWN_FEATURES: readonly string[] = [
  "tafsir",
  "recitation",
  "repeatAyah",
  "bookmarks",
  "favorites",
  "shareImages",
  "videoCreation",
  "naturalSounds",
  "mediaDownloads",
  "quizzes",
  "memorization",
  "prayerNotifications",
  "pushNotifications",
  "adhkarShowAutoMatched",
  "reciterAlafasy",
  "reciterSudais",
  "reciterMasad"
];
export const KNOWN_BUTTONS: readonly string[] = [
  "quran.tafsir",
  "quran.play",
  "quran.favorite",
  "quran.bookmark",
  "quran.repeat",
  "adhkar.favorite",
  "adhkar.share",
  "tasbih.reset",
  "poetry.copy",
  "poetry.share",
  "poetry.favorite",
  "publish.create",
  "publish.save",
  "publish.download",
  "publish.share",
  "settings.contactDeveloper",
  "settings.themes",
  "settings.licenses"
];
export const KNOWN_THEME_IDS: readonly string[] = [
  "white",
  "ramadan",
  "ramadan_nights",
  "laylat_alqadr",
  "eid_fitr",
  "dhulqada",
  "dhulhijjah_ten",
  "arafah",
  "eid_adha",
  "hijri_new_year",
  "islamic_occasions"
];
export const BASE_THEME_ID: string = "white";
export const MOTION_RANGES: Readonly<Record<string, { min: number; max: number }>> = {
  "micro": {
    "min": 120,
    "max": 180
  },
  "button": {
    "min": 180,
    "max": 250
  },
  "page": {
    "min": 220,
    "max": 350
  },
  "overlay": {
    "min": 200,
    "max": 300
  },
  "celebrate": {
    "min": 300,
    "max": 500
  }
};
export const LIMITS = {
  "maxTexts": 300,
  "maxTextKeyLength": 64,
  "maxTextValueLength": 4000,
  "maxDeveloperFieldLength": 2000,
  "maxMessageTitleLength": 120,
  "maxMessageBodyLength": 4000,
  "maxNoteLength": 300
} as const;

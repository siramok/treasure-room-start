import { messages } from "./translations";

const languages: readonly string[] = ["es", "de", "ru", "jp", "kr", "zh", "fr"];
const preference = {
  fallback: "en",
  olderFonts: false,
};
const fonts = new Map<string, boolean>();

export function useOriginalFonts(): void {
  preference.olderFonts = true;
}

// The older bitmap fonts may only cover the currently loaded language pack. Use real glyphs from
// the translations rather than assuming a DLC implies font coverage.
export function hasMenuGlyphs(language: string): boolean {
  if (language === "en") {
    return true;
  }
  const previous = fonts.get(language);
  if (previous !== undefined) {
    return previous;
  }
  const sample = messages["Rooms"]?.[languages.indexOf(language)];
  if (sample === undefined || typeof Font === "undefined") {
    return false;
  }
  // cspell:ignore teammeatfont
  const ok = ["font/teammeatfont10.fnt", "font/teammeatfont12.fnt"].every(
    (path) => {
      const font = Font();
      font.Load(path);
      return (
        font.IsLoaded() &&
        typeof font.GetStringWidthUTF8 === "function" &&
        font.GetStringWidthUTF8(sample) > 0
      );
    },
  );
  fonts.set(language, ok);
  return ok;
}

// Afterbirth+ has no Options table. Its menu can select a supported language explicitly.
export function setFallbackLanguage(language: string): void {
  preference.fallback = language;
}

export function gameLanguage(): string {
  if (typeof Options === "undefined" || typeof Options.Language !== "string") {
    return preference.fallback;
  }
  const language = Options.Language;
  return preference.olderFonts && !hasMenuGlyphs(language) ? "en" : language;
}

export function translate(english: string, language = gameLanguage()): string {
  if (language === "en") {
    return english;
  }
  const column = languages.indexOf(language);
  const text = messages[english]?.[column];
  return text === undefined || text === "" ? english : text;
}

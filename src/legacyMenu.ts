import * as json from "json";
import { LOG_HEADER } from "./constants";
import {
  hasMenuGlyphs,
  setFallbackLanguage,
  translate,
  useOriginalFonts,
} from "./localization";
import type { RoomOption } from "./menu";
import {
  buildMenu,
  canRemoveCategory,
  config,
  CURSE_OPTIONS as curses,
  lastSearch,
  ROOM_OPTIONS as rooms,
} from "./menu";
import { ModCallback, ModConfigMenuOptionType } from "./sharedEnums";

// IsaacScript's enums include newer DLCs. Read the game's own enum tables here.
declare const _G: {
  readonly RoomType?: Readonly<Record<string, unknown>>;
  readonly LevelCurse?: Readonly<Record<string, unknown>>;
};
const roomTypes = new Set(Object.values(_G.RoomType ?? {}));
const curseTypes = new Set(Object.values(_G.LevelCurse ?? {}));
export const ROOM_OPTIONS: readonly RoomOption[] = rooms
  .filter(([key]) => key !== "enablePlanetariumRoomType")
  .map(([key, label, types, name]): RoomOption => [
    key,
    label,
    types.filter((type) => roomTypes.has(type)),
    name,
  ])
  .filter((option) => option[2].length > 0);
export const CURSE_OPTIONS: ReadonlyArray<(typeof curses)[number]> =
  curses.filter((option) => curseTypes.has(option[2]));

const languages = ["en", "jp", "kr"] as const;
const names = ["English", "Japanese", "Korean"] as const;
const defaults = merge(undefined, config);
const emptyResult = { ...lastSearch };
type Data = Record<string, unknown>;
const state: { language: number; storage?: Mod; root: Data } = {
  language: 0,
  root: {},
};

function isTable(value: unknown): value is Data {
  return type(value) === "table" && (value as Data)[1] === undefined;
}

function readData(mod: Mod): unknown {
  return mod.HasData() ? json.decode(mod.LoadData()) : {};
}

function restoreFields(
  target: object,
  source: unknown,
  initial: Readonly<Data>,
) {
  Object.assign(target, initial);
  if (!isTable(source)) {
    return;
  }
  for (const [key, base] of Object.entries(initial)) {
    const value = source[key];
    if (typeof value === typeof base) {
      Object.assign(target, { [key]: value });
    }
  }
}

// Older TRS saves may contain unrelated fields. Only merge our own namespace.
function load(mod: Mod) {
  delete state.storage;
  let data: unknown;
  try {
    data = readData(mod);
  } catch {
    Isaac.DebugString(
      `${LOG_HEADER} Could not read Afterbirth+ settings. Keeping the save intact.`,
    );
  }
  const saved = isTable(data) ? data["trsLegacy"] : undefined;
  if (isTable(data) && (saved === undefined || isTable(saved))) {
    state.root = data;
    state.storage = mod;
  }
  const settings = isTable(saved) ? saved : {};
  const value = settings["language"];
  state.language = value === 1 || value === 2 ? value : 0;
  restoreFields(config, settings["config"], defaults);
  restoreFields(lastSearch, settings["lastSearch"], emptyResult);
}

function merge(old: unknown, value: object): Data {
  return Object.assign(isTable(old) ? old : {}, value);
}

export function saveLegacyMenu(): void {
  if (state.storage === undefined) {
    return;
  }
  const saved = merge(state.root["trsLegacy"], { language: state.language });
  saved["config"] = merge(saved["config"], config);
  saved["lastSearch"] = merge(saved["lastSearch"], lastSearch);
  state.root["trsLegacy"] = saved;
  try {
    state.storage.SaveData(json.encode(state.root));
  } catch {
    delete state.storage;
    Isaac.DebugString(
      `${LOG_HEADER} Afterbirth+ settings are temporary for this run.`,
    );
  }
}
function languageRow(available: readonly number[]): ModConfigMenuSetting {
  return {
    Type: ModConfigMenuOptionType.NUMBER,
    Minimum: 0,
    Maximum: available.length - 1,
    CurrentSetting: () => Math.max(0, available.indexOf(state.language)),
    Display: () =>
      `${translate("Language")}: ${translate(names[state.language] ?? "English")}`,
    OnChange: (value) => {
      const selected = typeof value === "number" ? available[value] : undefined;
      if (selected === undefined || selected === state.language) {
        return;
      }

      state.language = selected;
      saveLegacyMenu();
    },
    Info: [translate("Applies on your next new run.")],
  };
}

export function initLegacyMenu(mod: Mod): void {
  useOriginalFonts();
  let refresh: (() => void) | undefined;
  let previous: number | undefined;
  // The reordered IsaacScript callback is unavailable in Afterbirth+.
  // eslint-disable-next-line @typescript-eslint/no-deprecated
  mod.AddCallback(ModCallback.POST_GAME_STARTED, () => {
    load(mod);
    const available = [0, 1, 2].filter((index) =>
      hasMenuGlyphs(languages[index] ?? "en"),
    );
    setFallbackLanguage(
      available.includes(state.language)
        ? (languages[state.language] ?? "en")
        : "en",
    );
    if (
      refresh === undefined ||
      (ModConfigMenu !== undefined &&
        previous !== state.language &&
        canRemoveCategory(ModConfigMenu))
    ) {
      const automatic =
        typeof Options !== "undefined" && typeof Options.Language === "string";
      refresh = buildMenu(saveLegacyMenu, {
        rooms: ROOM_OPTIONS,
        curses: CURSE_OPTIONS,
        language:
          automatic || available.length < 2
            ? undefined
            : languageRow(available),
      });
      previous = state.language;
    }
    refresh?.();
  });
}

export { config, lastSearch } from "./menu";

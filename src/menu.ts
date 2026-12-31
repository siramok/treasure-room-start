import { MCM_NAME, MOD_NAME, MOD_VERSION } from "./constants";
import { gameLanguage, translate } from "./localization";
import { LevelCurse, ModConfigMenuOptionType, RoomType } from "./sharedEnums";

// Keep the class name, save key and existing field names for 1.16 saves.
class Config {
  enabled = true;
  enableBedroomRoomType = false;
  enableCurseRoomType = false;
  enableDiceRoomType = false;
  enableLibraryRoomType = false;
  enableMinibossRoomType = false;
  enablePlanetariumRoomType = false;
  enableSacrificeRoomType = false;
  enableSecretRoomType = false;
  enableShopRoomType = false;
  enableTreasureRoomType = true;

  enableLevelCurses = true;
  enableLevelCurseBlind = false;
  enableLevelCurseDarkness = false;
  enableLevelCurseLabyrinth = false;
  enableLevelCurseLost = false;
  enableLevelCurseMaze = false;
  enableLevelCurseUnknown = false;

  enableChallenges = true;
  enableModdedCharacters = true;
  showSearchText = false;
  // Ignore the previous test build's saved default. Swapping requires an explicit opt-in.
  enableRoomSwaps = false;
  classicTreasureOdds = false;
}

export const saved = {
  persistent: {
    config: new Config(),
    lastSearch: {
      outcome: "",
      room: "",
      curse: "",
      moved: false,
      attempts: 0,
      elapsed: 0,
    },
  },
};
export const { config, lastSearch } = saved.persistent;

export const ROOM_OPTIONS = [
  ["enableTreasureRoomType", "Treasure Rooms", [RoomType.TREASURE], "Treasure"],
  [
    "enablePlanetariumRoomType",
    "Planetariums",
    [RoomType.PLANETARIUM],
    "Planetarium",
  ],
  ["enableShopRoomType", "Shops", [RoomType.SHOP], "Shop"],
  ["enableCurseRoomType", "Curse Rooms", [RoomType.CURSE], "Curse Room"],
  [
    "enableSacrificeRoomType",
    "Sacrifice Rooms",
    [RoomType.SACRIFICE],
    "Sacrifice Room",
  ],
  ["enableSecretRoomType", "Secret Rooms", [RoomType.SECRET], "Secret Room"],
  ["enableLibraryRoomType", "Libraries", [RoomType.LIBRARY], "Library"],
  [
    "enableBedroomRoomType",
    "Bedrooms",
    [RoomType.CLEAN_BEDROOM, RoomType.DIRTY_BEDROOM],
    "Bedroom",
  ],
  ["enableDiceRoomType", "Dice Rooms", [RoomType.DICE], "Dice Room"],
  ["enableMinibossRoomType", "Miniboss", [RoomType.MINI_BOSS], "Miniboss Room"],
] as const;

export const CURSE_OPTIONS = [
  ["enableLevelCurseBlind", "Curse of the Blind", LevelCurse.BLIND],
  ["enableLevelCurseDarkness", "Curse of Darkness", LevelCurse.DARKNESS],
  ["enableLevelCurseLabyrinth", "Curse of the Labyrinth", LevelCurse.LABYRINTH],
  ["enableLevelCurseLost", "Curse of the Lost", LevelCurse.LOST],
  ["enableLevelCurseMaze", "Curse of the Maze", LevelCurse.MAZE],
  ["enableLevelCurseUnknown", "Curse of the Unknown", LevelCurse.UNKNOWN],
] as const;

const DISABLED_COLOR = [0.42, 0.42, 0.42] as const;
const INK = [0, 0, 0] as const;
const HEADING_INK = [0.19, 0, 0] as const;

/** Leave a blank line for tall glyphs because MCM spaces help lines ten pixels apart. */
// eslint-disable-next-line complete/no-mutable-return -- MCM requires a mutable Info array per setting.
function menuInfo(lines: readonly string[]): ModConfigMenuSetting["Info"] {
  const language = gameLanguage();
  const translated = lines.map((line) => translate(line, language));
  const first = translated[0];
  if (
    first !== undefined &&
    translated.length > 1 &&
    (language === "jp" || language === "kr" || language === "zh")
  ) {
    return [first, "", translated.slice(1).join(language === "kr" ? " " : "")];
  }
  return translated;
}

export type RoomOption = readonly [
  (typeof ROOM_OPTIONS)[number][0],
  string,
  readonly RoomType[],
  string,
];

interface LegacyOptions {
  readonly rooms: readonly RoomOption[];
  readonly curses: ReadonlyArray<(typeof CURSE_OPTIONS)[number]>;
  readonly language: ModConfigMenuSetting | undefined;
}

export function buildMenu(
  save: () => void,
  legacy?: LegacyOptions,
  planetariumsAvailable?: () => boolean,
  plus = false,
): (() => void) | undefined {
  const menu = ModConfigMenu;
  if (menu === undefined || !hasMenuMethods(menu)) {
    return undefined;
  }

  // A Lua reload can leave our previous settings in the menu.
  if (canRemoveCategory(menu)) {
    menu.RemoveCategory(MCM_NAME);
  }

  // MCM keeps each table by reference. The typings omit its cursor and color fields.
  const dependentSettings: Array<{
    readonly available: () => boolean;
    NoCursorHere: boolean;
    Color?: readonly number[];
  }> = [];
  let confirmUntil = 0;
  let restoredUntil = 0;
  function updateSettings() {
    for (const setting of dependentSettings) {
      setting.NoCursorHere = !setting.available();
      if (setting.NoCursorHere) {
        setting.Color = DISABLED_COLOR;
      } else {
        delete setting.Color;
      }
    }
  }

  const toggle = (
    page: string,
    key: keyof Config,
    label: string,
    ...info: readonly string[]
  ): void => {
    // Old saves store the positive "allow" preference. Invert it only at the menu boundary.
    const disableCurses = key === "enableLevelCurses";
    const individualCurse = page === "Curses" && !disableCurses;
    const planetarium = key === "enablePlanetariumRoomType";
    const classic = key === "classicTreasureOdds";
    const dependent = individualCurse || planetarium || classic;
    const available = () => {
      if (classic) {
        return config.enableRoomSwaps;
      }
      if (planetarium) {
        return planetariumsAvailable?.() ?? true;
      }
      return !individualCurse || config.enableLevelCurses;
    };
    const currentSetting = () => {
      if (classic && !available()) {
        return false;
      }
      return disableCurses ? !config[key] : config[key];
    };
    const setting: ModConfigMenuSetting & {
      NoCursorHere: boolean;
      available: () => boolean;
    } = {
      available,
      NoCursorHere: false,
      Type: ModConfigMenuOptionType.BOOLEAN,
      CurrentSetting: currentSetting,
      Display: () => {
        if (planetarium && setting.NoCursorHere) {
          if (available()) {
            updateSettings();
          } else {
            return `${translate(label)}: ${translate("Locked")}`;
          }
        }
        return `${translate(label)}: ${translate(currentSetting() ? "ON" : "OFF")}`;
      },
      OnChange: (value: boolean | number | undefined) => {
        if (
          typeof value !== "boolean" ||
          currentSetting() === value ||
          !available()
        ) {
          return;
        }

        config[key] = disableCurses ? !value : value;
        confirmUntil = 0;
        restoredUntil = 0;
        if (disableCurses || key === "enableRoomSwaps") {
          updateSettings();
        }
        save();
      },
      Info: menuInfo(info),
    };
    if (dependent) {
      dependentSettings.push(setting);
    }
    menu.AddSetting(MCM_NAME, translate(page), setting);
  };

  const roomsTab = translate("Rooms");
  const rule = translate("You can start next to any room you select.");
  if (typeof menu.UpdateSubcategory === "function") {
    menu.UpdateSubcategory(MCM_NAME, roomsTab, {
      Name: roomsTab,
      Info: rule,
    });
  } else {
    // Older menus without tab help can display a single, non-selectable line.
    menu.AddText(MCM_NAME, roomsTab, rule);
  }

  const roomHelp: Partial<Record<RoomOption[0], string>> = {
    enableTreasureRoomType: "On XL, one treasure door is enough.",
    enablePlanetariumRoomType: "Very rare. Must be unlocked.",
    enableShopRoomType:
      legacy === undefined
        ? "First-floor Shops are usually unlocked."
        : "The Shop door takes one key.",
    enableSecretRoomType: "The entrance stays hidden.",
    enableLibraryRoomType: "The Library door takes one key.",
    enableBedroomRoomType: "Clean and dirty Bedrooms both count.",
    enableDiceRoomType: "The door takes two keys.",
  };
  const availableRooms = legacy?.rooms ?? ROOM_OPTIONS;
  for (const [key, label] of availableRooms) {
    const hint = roomHelp[key];
    toggle("Rooms", key, label, ...(hint === undefined ? [] : [hint]));
  }

  toggle(
    "Curses",
    "enableLevelCurses",
    "Disable Starting Curses",
    "On requests a curse-free first floor.",
    "Your choices below stay saved.",
    "Off allows the curses selected below.",
  );
  const availableCurses = legacy?.curses ?? CURSE_OPTIONS;
  for (const [key, label] of availableCurses) {
    toggle(
      "Curses",
      key,
      label,
      "Any selected curse can match.",
      "Applied when the game allows it.",
      "Leave all off for natural curses.",
    );
  }
  // IsaacScript reloads persistent choices on the first player initialization of each run.
  updateSettings();

  toggle(
    "Settings",
    "enabled",
    "Enable TRS",
    "Off leaves new runs untouched.",
    "Your room and curse choices stay saved.",
    "Continue always keeps the current floor.",
  );
  toggle(
    "Settings",
    "showSearchText",
    "Show Search Text",
    "Show progress after one second.",
    "Move or shoot to stop when prompted.",
    "Off also disables cancellation.",
  );
  toggle(
    "Settings",
    "enableRoomSwaps",
    "Allow Room Swaps",
    "Turn on to swap rooms for a faster start.",
    "Leave off to keep the floor layout.",
  );
  if (plus) {
    toggle(
      "Settings",
      "classicTreasureOdds",
      "Use Original Treasure Odds",
      "Start next to treasure less often.",
      "1 in 3 on Normal, 1 in 6 on Hard.",
      "No effect with only treasure selected.",
    );
  }
  toggle(
    "Settings",
    "enableChallenges",
    "Challenges",
    "Search compatible built-in challenges",
    ...(legacy === undefined ? ["and custom challenges that opt in."] : []),
  );
  toggle(
    "Settings",
    "enableModdedCharacters",
    "Modded Characters",
    "Turn off to skip searches for modded characters.",
  );
  if (legacy?.language !== undefined) {
    menu.AddSetting(MCM_NAME, translate("Settings"), legacy.language);
  }

  // MCM invokes OnSelect on a selectable text row with both keyboard and controller.
  const restore: ModConfigMenuSetting & {
    readonly OnSelect: (this: void) => void;
  } = {
    Type: ModConfigMenuOptionType.TEXT,
    CurrentSetting: () => false,
    OnChange: () => {
      // MCM's type definitions require this for every row. Text actions use OnSelect.
    },
    Display: (selected?: boolean) => {
      if (selected === false) {
        confirmUntil = 0;
      }
      const now = Isaac.GetTime();
      if (now < restoredUntil) {
        return translate("Defaults Restored");
      }
      return translate(
        now < confirmUntil ? "Select Again to Confirm" : "Restore Defaults",
      );
    },
    OnSelect: () => {
      const now = Isaac.GetTime();
      if (now < restoredUntil) {
        return;
      }
      if (now >= confirmUntil) {
        confirmUntil = now + 4000;
        return;
      }
      Object.assign(config, new Config());
      legacy?.language?.OnChange(0);
      updateSettings();
      save();
      confirmUntil = 0;
      restoredUntil = now + 2000;
    },
    Info: menuInfo([
      "Reset all TRS settings.",
      "Select twice to confirm.",
      "Applies on your next new run.",
    ]),
  };
  menu.AddSetting(MCM_NAME, translate("Settings"), restore);

  // A focusable heading keeps MCM from dimming every read-only row to 40% opacity.
  const readOnly = (
    page: string,
    text: string | (() => string),
    heading = false,
    title = false,
  ) => {
    const row = {
      Type: title
        ? ModConfigMenuOptionType.TITLE
        : ModConfigMenuOptionType.TEXT,
      Display: text,
      NoCursorHere: !heading,
      Color: heading ? HEADING_INK : INK,
    };
    // The framework's setting type only describes editable rows.
    const add = menu.AddSetting as (
      this: void,
      category: string,
      tab: string,
      option: ModConfigMenuSetting | typeof row,
    ) => void;
    add(MCM_NAME, page, row);
  };

  const results = translate("Result");
  // The bold title font lacks some glyphs used by translated headings.
  readOnly(results, translate("Last Search"), true);
  // Read live values because the menu is built before Isaac loads the selected save slot.
  readOnly(results, () =>
    translate(
      lastSearch.outcome === "" ? "No searches yet" : lastSearch.outcome,
    ),
  );
  const detail = (text: () => string) => {
    readOnly(results, () => (lastSearch.outcome === "" ? "" : text()));
  };
  detail(() => `${translate("Room")}: ${translate(lastSearch.room)}`);
  detail(
    () =>
      `${translate("Curse")}: ${lastSearch.curse
        .split(", ")
        .map((name) => translate(name))
        .join(", ")}`,
  );
  detail(
    () =>
      `${translate("Room relocated")}: ${translate(lastSearch.moved ? "Yes" : "No")}`,
  );
  detail(() => `${translate("Rerolls")}: ${lastSearch.attempts}`);
  detail(
    () =>
      `${translate("Search time")}: ${lastSearch.elapsed} ${translate("ms")}`,
  );

  const about = translate("About");
  readOnly(about, MOD_NAME, true, hasTitle(menu));
  readOnly(about, `${translate("Version")} ${MOD_VERSION}`);
  if (hasSpace(menu)) {
    menu.AddSpace(MCM_NAME, about);
  }
  readOnly(about, translate("Source code"));
  readOnly(about, "github.com/siramok/treasure-room-start");
  return updateSettings;
}

function hasMenuMethods(menu: Partial<ModConfigMenuInterface>): boolean {
  return (
    typeof menu.AddSetting === "function" && typeof menu.AddText === "function"
  );
}

export function canRemoveCategory(
  menu: Partial<ModConfigMenuInterface>,
): boolean {
  return typeof menu.RemoveCategory === "function";
}

function hasTitle(menu: Partial<ModConfigMenuInterface>): boolean {
  return typeof menu.AddTitle === "function";
}

function hasSpace(menu: Partial<ModConfigMenuInterface>): boolean {
  return typeof menu.AddSpace === "function";
}

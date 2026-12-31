import { Difficulty, TrinketType } from "isaac-typescript-definitions";
import { game, isRepentancePlus, ModCallbackCustom } from "isaacscript-common";
import { gameLanguage, useOriginalFonts } from "./localization";
import { buildMenu, saved } from "./menu";
import { mod } from "./mod";

export { config, CURSE_OPTIONS, lastSearch, ROOM_OPTIONS } from "./menu";

// Telescope Lens and Planetariums share achievement 406. The floor's reported spawn chance is still
// 1% on locked saves. Ignore nonstandard item definitions.
export function planetariumsAvailable(): boolean {
  if (
    game.Difficulty !== Difficulty.NORMAL &&
    game.Difficulty !== Difficulty.HARD
  ) {
    return true;
  }
  const lens = Isaac.GetItemConfig().GetTrinket(TrinketType.TELESCOPE_LENS);
  return lens?.AchievementID !== 406 || lens.IsAvailable();
}

export function initModConfigMenu(): void {
  const plusMenu = isRepentancePlus();
  if (!plusMenu) {
    useOriginalFonts();
  }
  mod.saveDataManager("modConfigMenu", saved);
  let language = gameLanguage();
  const save = () => {
    mod.saveDataManagerSave();
  };
  let refresh = buildMenu(save, undefined, planetariumsAvailable, plusMenu);
  // MCM stores page names and help text at registration. Rebuild them when the language changes at
  // the title screen, without registering another callback.
  mod.AddCallbackCustom(
    ModCallbackCustom.POST_GAME_STARTED_REORDERED,
    () => {
      if (language !== gameLanguage()) {
        language = gameLanguage();
        refresh = buildMenu(save, undefined, planetariumsAvailable, plusMenu);
      }
      refresh?.();
    },
    undefined,
  );
}

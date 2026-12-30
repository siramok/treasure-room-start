import { isRepentancePlus, ModCallbackCustom } from "isaacscript-common";
import { gameLanguage, useOriginalFonts } from "./localization";
import { buildMenu, saved } from "./menu";
import { mod } from "./mod";

export { config, CURSE_OPTIONS, lastSearch, ROOM_OPTIONS } from "./menu";

export function initModConfigMenu(): void {
  if (!isRepentancePlus()) {
    useOriginalFonts();
  }
  mod.saveDataManager("modConfigMenu", saved);
  let language = gameLanguage();
  const save = () => {
    mod.saveDataManagerSave();
  };
  let refresh = buildMenu(save);
  // MCM stores page names and help text at registration. Rebuild them when the language changes at
  // the title screen, without registering another callback.
  mod.AddCallbackCustom(
    ModCallbackCustom.POST_GAME_STARTED_REORDERED,
    () => {
      if (language !== gameLanguage()) {
        language = gameLanguage();
        refresh = buildMenu(save);
      }
      refresh?.();
    },
    undefined,
  );
}

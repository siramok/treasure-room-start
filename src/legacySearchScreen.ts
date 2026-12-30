import { MOD_NAME } from "./constants";
import { CURSE_OPTIONS, ROOM_OPTIONS } from "./legacyMenu";
import { gameLanguage, translate } from "./localization";
import { MAX_RESEEDS, wantsToStop } from "./quickStart";
import {
  describeAlternatives,
  describeCurses,
  wrapSearchText,
} from "./searchText";
import { ButtonAction } from "./sharedEnums";

export function playerInput(): boolean {
  const controller = Isaac.GetPlayer(0).ControllerIndex;
  const strength = (action: ButtonAction) =>
    Input.GetActionValue(action, controller) ** 2;
  return (
    wantsToStop(
      strength(ButtonAction.LEFT) +
        strength(ButtonAction.RIGHT) +
        strength(ButtonAction.UP) +
        strength(ButtonAction.DOWN),
      strength(ButtonAction.SHOOT_LEFT) +
        strength(ButtonAction.SHOOT_RIGHT) +
        strength(ButtonAction.SHOOT_UP) +
        strength(ButtonAction.SHOOT_DOWN),
    ) ||
    Input.IsActionPressed(ButtonAction.BOMB, controller) ||
    Input.IsActionPressed(ButtonAction.ITEM, controller) ||
    Input.IsActionPressed(ButtonAction.PILL_CARD, controller) ||
    Input.IsActionPressed(ButtonAction.DROP, controller) ||
    Input.IsActionPressed(ButtonAction.MAP, controller)
  );
}

function searchFont(): Font | undefined {
  if (typeof Font === "undefined") {
    return undefined;
  }
  const font = Font();
  // Afterbirth+ uses the original font paths, as does its version of MCM.
  // cspell:ignore teammeatfont
  font.Load("font/teammeatfont10.fnt");
  return font.IsLoaded() &&
    typeof font.GetStringWidthUTF8 === "function" &&
    typeof font.DrawStringScaledUTF8 === "function"
    ? font
    : undefined;
}

export function createOverlay(
  rooms: ReadonlySet<number>,
  curses: number | undefined,
): (attempts: number, armed: boolean) => void {
  const font = searchFont();
  const language = font === undefined ? "en" : gameLanguage();
  const local = (text: string) => translate(text, language);
  const goals: string[] = [];
  if (rooms.size > 0) {
    const names = ROOM_OPTIONS.filter((option) =>
      option[2].some((type) => rooms.has(type)),
    ).map((option) => local(option[3]));
    goals.push(describeAlternatives(names, local("or")));
  }
  if (curses !== undefined) {
    const names = CURSE_OPTIONS.filter(
      (option) => (curses & option[2]) !== 0,
    ).map(([, name]) => local(name));
    goals.push(describeCurses(names, local("or"), local("No curses")));
  }
  const widthOf = (text: string) =>
    font?.GetStringWidthUTF8(text) ?? Isaac.GetTextWidth(text);
  const shadow = KColor(0, 0, 0, 1);
  const foreground = KColor(1, 0.9, 0.65, 1);
  let width = 0;
  let lines: readonly string[] = [];
  const draw = (text: string, y: number) => {
    const w = widthOf(text);
    if (font === undefined) {
      const left = (width - w) / 2;
      Isaac.RenderText(text, left + 1, y + 1, 0, 0, 0, 1);
      Isaac.RenderText(text, left, y, 1, 1, 1, 1);
      return;
    }
    const scale = Math.min(1, (width - 24) / Math.max(1, w));
    const x = (width - w * scale) / 2;
    font.DrawStringScaledUTF8(
      text,
      x + 1,
      y + 1,
      scale,
      scale,
      shadow,
      0,
      false,
    );
    font.DrawStringScaledUTF8(text, x, y, scale, scale, foreground, 0, false);
  };
  return (attempts, armed) => {
    // GetScreenWidth/Height arrived later. The ordinary 1x1 starting room is centered.
    const room = Game().GetRoom();
    const center = room.WorldToScreenPosition(room.GetCenterPos());
    const screenWidth = Math.round(center.X * 2);
    if (width !== screenWidth) {
      width = screenWidth;
      lines = wrapSearchText(goals, width - 36, widthOf);
    }
    let y = center.Y - (lines.length + 2) * 7;
    draw(`${MOD_NAME} - ${local("Rerolls")}: ${attempts} / ${MAX_RESEEDS}`, y);
    for (const line of lines) {
      y += 14;
      draw(line, y);
    }
    draw(
      local(
        armed
          ? "Move or shoot to stop searching"
          : "Release, then move or shoot to stop",
      ),
      y + 18,
    );
  };
}

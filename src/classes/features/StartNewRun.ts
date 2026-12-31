import type { ControllerIndex, PlayerType } from "isaac-typescript-definitions";
import {
  ButtonAction,
  CallbackPriority,
  Challenge,
  CollectibleType,
  Difficulty,
  LevelCurse,
  LevelStage,
  ModCallback,
  RoomType,
} from "isaac-typescript-definitions";
import {
  Callback,
  CallbackCustom,
  ModCallbackCustom,
  ModFeature,
  PriorityCallback,
  game,
  getAdjacentRoomGridIndexes,
  isEden,
  isModdedCharacter,
  isRepentancePlus,
  isRepentogon,
} from "isaacscript-common";
import { challengeFilters, isCustomChallenge } from "../../challenges";
import {
  rollNearbyTreasure,
  shouldMoveTreasure,
  treasureDenominator,
} from "../../classicStart";
import { LOG_HEADER, MOD_NAME } from "../../constants";
import { LoadingScreen } from "../../loadingScreen";
import { gameLanguage, translate } from "../../localization";
import {
  CURSE_OPTIONS,
  ROOM_OPTIONS,
  config,
  lastSearch,
  planetariumsAvailable,
} from "../../modConfigMenu";
import { hasTreasureEntrance, moveTreasure } from "../../moveTreasure";
import {
  INITIAL_SEARCH_MS,
  MAX_RESEEDS,
  applyCurse,
  canFitAnotherReroll,
  canReseed,
  checkFloor,
  curseFilter,
  inputSlot,
  matchesCurse,
  matchesRooms,
  selectedCurse,
  wantsToStop,
  withoutLabyrinth,
} from "../../quickStart";
import {
  describeAlternatives,
  describeCurses,
  wrapSearchText,
} from "../../searchText";

const SEARCH_DETAILS_MS = 1000;
const REMAP_GAMEPADS =
  isRepentancePlus() &&
  !isRepentogon() &&
  typeof (Input as typeof Input & { GetKeyboardDeviceId?: unknown })
    .GetKeyboardDeviceId === "function";
const STANDARD_CURSES = CURSE_OPTIONS.reduce(
  (mask, option) => mask | option[2],
  0,
);
const CANCEL_ACTIONS = [
  ButtonAction.BOMB,
  ButtonAction.ITEM,
  ButtonAction.PILL_CARD,
  ButtonAction.DROP,
  ButtonAction.MAP,
] as const;

declare const TreasureRoomStartChallenges: LuaMap<string, unknown> | undefined;

function optedInChallenge(id: Challenge): boolean {
  if (
    TreasureRoomStartChallenges === undefined ||
    !isCustomChallenge(id) ||
    type(TreasureRoomStartChallenges) !== "table"
  ) {
    return false;
  }
  // Custom IDs depend on the installed mods. Resolve names after all mods have loaded.
  for (const [name, allowed] of TreasureRoomStartChallenges) {
    if (
      allowed === true &&
      typeof name === "string" &&
      Isaac.GetChallengeIdByName(name) === id
    ) {
      return true;
    }
  }
  return false;
}

interface Search {
  readonly start: number;
  readonly challenge: Challenge;
  readonly rooms: ReadonlySet<number>;
  readonly curses: number | undefined;
  readonly direct: number | undefined;
  readonly xlUnavailable?: boolean;
  readonly showProgress: boolean;
  readonly allowEden: boolean;
  readonly denominator: number | undefined;
  readonly wantNearby: boolean | undefined;
  readonly retryingPlacement: boolean;
  readonly naturalStart: boolean;
  readonly attempts: number;
  readonly placement?: number;
}

export class StartNewRun extends ModFeature {
  private search: Search | undefined;
  private forcedCurse: number | undefined;
  private curseEvaluations = 0;
  private readonly loading = new LoadingScreen();
  private hidHUD = false;
  private notice: string | undefined;
  private noticeUntil = 0;
  private ready = false;
  private quickElapsed = 0;
  private goals: readonly string[] = [];
  private goalWidth = 0;
  private showedProgress = false;
  private cancelArmed = false;

  // Isaac draws the minimap over the backdrop. Leave an already hidden HUD alone.
  private restoreHUD(): void {
    if (!this.hidHUD) {
      return;
    }
    game.GetHUD().SetVisible(true);
    this.hidHUD = false;
  }

  private showNotice(search: Search, message: string): void {
    if (!search.showProgress) {
      return;
    }
    this.notice = `TRS: ${message}`;
    // New Run can spend several seconds in the native intro before the first update.
    this.noticeUntil = 0;
  }

  private reroll(search: Search): Search | undefined {
    // A second mod can change the challenge while an extended search is in progress.
    if (
      !config.enabled ||
      game.Challenge !== search.challenge ||
      !isSupportedMode() ||
      !canReseed(game.GetNumPlayers(), search.allowEden, isEdenAt)
    ) {
      recordSearch(search, "Interrupted");
      return undefined;
    }

    // XL must be requested while Isaac is building the map. On ordinary runs, wait until the room
    // matches before adding the requested non-XL curse.
    const evaluations = this.curseEvaluations;
    this.forcedCurse =
      !search.retryingPlacement && deferCurse(search) ? 0 : search.direct;
    try {
      Isaac.ExecuteCommand("reseed");
    } finally {
      this.forcedCurse = undefined;
    }
    const next = {
      ...search,
      attempts: search.attempts + 1,
    };
    if (
      this.curseEvaluations === evaluations &&
      search.direct === LevelCurse.LABYRINTH &&
      search.curses !== undefined &&
      search.challenge === Challenge.NULL &&
      game.GetLevel().GetCurses() === 0
    ) {
      const direct = withoutLabyrinth(
        search.curses,
        LevelCurse.LABYRINTH,
        CURSE_OPTIONS.map((option) => option[2]),
        game.GetSeeds().GetStartSeed(),
      );
      Isaac.DebugString(
        `${LOG_HEADER} XL unavailable. The game skipped curse generation.`,
      );
      // Lua drops nil values from table constructors. Assign both fields directly so the XL-only
      // fallback clears the old filters on this search.
      next.direct = direct;
      next.curses = direct;
      next.xlUnavailable = direct === undefined;
    }
    return this.check(next);
  }

  private check(search: Search): Search | undefined {
    const level = game.GetLevel();
    const placement = level.GetDungeonPlacementSeed();
    const unchanged = search.attempts > 0 && placement === search.placement;
    const actual = level.GetCurses();
    const xl = (actual & LevelCurse.LABYRINTH) !== 0;
    const pending = actual === 0 && deferCurse(search);
    let cursesOK = pending || matchesCurse(search.curses, actual);
    const moving =
      config.enableRoomSwaps &&
      search.denominator !== undefined &&
      shouldMoveTreasure(placement, xl, search.denominator, search.wantNearby);
    const neighbors =
      cursesOK &&
      (moving || search.wantNearby !== undefined || search.rooms.size > 0)
        ? adjacentTypes(search.rooms)
        : [];
    let roomsOK = matchesRooms(
      search.rooms,
      neighbors,
      moving ? RoomType.TREASURE : undefined,
    );
    let moved = false;
    // Without classic placement, only trade for an explicitly requested room.
    const trade =
      config.enableRoomSwaps &&
      (search.naturalStart || (xl && search.challenge === Challenge.NULL)) &&
      !roomsOK;
    const treasureNearby = neighbors.includes(RoomType.TREASURE);
    if (!unchanged && treasureNearby && (moving || trade)) {
      if (roomsOK) {
        // A selected neighbor always wins, even if treasure has nowhere safe to go.
        moved = moveTreasure();
      } else if (search.challenge === Challenge.NULL) {
        // Try a room already on this floor before paying for another generation.
        moved = moveTreasure(search.rooms);
        roomsOK = moved;
      }
    }
    // A failed swap leaves the original treasure door as a valid mixed-room match.
    if (moving && treasureNearby && search.rooms.has(RoomType.TREASURE)) {
      roomsOK = true;
    }
    if (roomsOK && pending && search.direct !== undefined) {
      if (!hasBlackCandle()) {
        level.AddCurse(search.direct as LevelCurse, false);
      }
      cursesOK = matchesCurse(search.curses, level.GetCurses());
    }
    // A keep roll needs a real entrance, even on XL where neither treasure may be nearby.
    const retryPlacement =
      cursesOK &&
      search.wantNearby !== undefined &&
      (search.wantNearby ? !hasTreasureEntrance() : treasureNearby && !moved);
    const elapsed = Isaac.GetTime() - search.start;
    const result = checkFloor({
      roomsOK: roomsOK && !retryPlacement,
      cursesOK,
      forced:
        (search.attempts > 0 && search.direct !== undefined) ||
        (pending && roomsOK),
      unchanged,
      attempts: search.attempts,
    });
    if (result === "continue") {
      const next = {
        ...search,
        placement,
      };
      if (retryPlacement && !search.retryingPlacement) {
        // Keep the qualifying curse, including none, so placement retries do not favor XL.
        next.retryingPlacement = true;
        next.direct = level.GetCurses() & STANDARD_CURSES;
      }
      return next;
    }
    if (result === "matched") {
      recordSearch(search, "Matched", moved);
      if (search.wantNearby !== undefined) {
        Isaac.DebugString(
          `${LOG_HEADER} Treasure ${search.wantNearby ? "near" : "far"} on ${xl ? "XL" : "ordinary"} floor after ${search.attempts} reseeds. Swapped: ${moved}.`,
        );
      }
      if (search.attempts === 0) {
        return undefined;
      }
      if (this.showedProgress) {
        this.showNotice(search, countNotice("Matched", search.attempts));
      }
      Isaac.DebugString(
        `${LOG_HEADER} matched after ${search.attempts} reseeds in ${elapsed} ms`,
      );
    } else {
      const filter = cursesOK ? "room" : "curse";
      const reasons = {
        conflict: "Curse blocked",
        unchanged: "Floor unchanged",
        limit: "Reroll limit reached",
      };
      recordSearch(search, reasons[result], moved);
      const missing = cursesOK
        ? "No room match. Keeping this floor."
        : "No curse match. Keeping this floor.";
      this.showNotice(
        search,
        translate(
          result === "conflict"
            ? "Another effect prevented the requested curse."
            : missing,
        ),
      );
      Isaac.DebugString(
        `${LOG_HEADER} ${result}: ${filter} filter unmet after ${search.attempts} reseeds in ${elapsed} ms`,
      );
    }
    return undefined;
  }

  @CallbackCustom(ModCallbackCustom.POST_GAME_STARTED_REORDERED, undefined)
  postGameStarted(continued: boolean): void {
    this.restoreHUD();
    this.search = undefined;
    this.showedProgress = false;
    this.cancelArmed = false;
    this.notice = undefined;
    this.ready = false;
    const challenge = game.Challenge;
    if (
      continued ||
      !config.enabled ||
      !isSupportedMode() ||
      // IsCustomRun also returns true for built-in challenges.
      (challenge === Challenge.NULL
        ? game.GetSeeds().IsCustomRun()
        : !config.enableChallenges) ||
      !inStartingRoom()
    ) {
      return;
    }
    const character = Isaac.GetPlayer().GetPlayerType();
    if (!config.enableModdedCharacters && isModdedCharacter(character)) {
      return;
    }

    const optedIn = optedInChallenge(challenge);
    const plus = isRepentancePlus();
    const lockedPlanetarium =
      config.enablePlanetariumRoomType && !planetariumsAvailable();
    // Count usable choices. A locked Planetarium cannot substitute for treasure.
    let rooms = selectedRooms(character, lockedPlanetarium);
    const classic = treasureDenominator(
      plus,
      game.Difficulty === Difficulty.HARD,
      config,
      rooms.size === 1 && rooms.has(RoomType.TREASURE),
    );
    const denominator =
      (optedIn || challenge === Challenge.NULL) &&
      !(lockedPlanetarium && rooms.size === 0)
        ? classic
        : undefined;
    const choices = CURSE_OPTIONS.filter(([key]) => config[key]).map(
      (option) => option[2],
    );
    let curses = curseFilter(config.enableLevelCurses, choices);
    if (denominator === undefined && curses === undefined && rooms.size === 0) {
      return;
    }
    let allowDirect = true;
    if (challenge !== Challenge.NULL) {
      const filters = challengeFilters(challenge, rooms, curses, optedIn);
      if (filters === undefined) {
        Isaac.DebugString(
          `${LOG_HEADER} Skipping challenge ${challenge} with these settings.`,
        );
        return;
      }
      ({ rooms, curses, allowDirect } = filters);
    }

    // Accept a matching original floor. During rerolls, request one selected curse without
    // advancing the game's RNG or overriding mandatory challenge rules.
    const direct = allowDirect
      ? selectedCurse(curses, choices, game.GetSeeds().GetStartSeed())
      : undefined;
    const start = Isaac.GetTime();
    let search = this.check({
      start,
      challenge,
      rooms,
      curses,
      direct,
      showProgress: config.showSearchText,
      allowEden: plus,
      denominator,
      // Keep the target across all room and curse retries.
      wantNearby:
        denominator !== undefined &&
        challenge === Challenge.NULL &&
        rooms.size === 0
          ? rollNearbyTreasure(
              game.GetLevel().GetDungeonPlacementSeed(),
              denominator,
            )
          : undefined,
      retryingPlacement: false,
      naturalStart: denominator === undefined && challenge === Challenge.NULL,
      attempts: 0,
    });
    while (
      search !== undefined &&
      Isaac.GetTime() - start < INITIAL_SEARCH_MS
    ) {
      search = this.reroll(search);
    }
    this.search = search;
    if (search !== undefined) {
      holdPlayerControls();
      this.goalWidth = 0;
      this.loading.start();
      this.quickElapsed = Isaac.GetTime() - start;
    }
  }

  @Callback(ModCallback.POST_UPDATE)
  postUpdate(): void {
    // Isaac can render its intro for several seconds without a single update. Count the initial
    // search but exclude that gap from the timer and cancellation delay.
    if (!this.ready && this.search !== undefined) {
      this.search = {
        ...this.search,
        start: Isaac.GetTime() - this.quickElapsed,
      };
    }
    this.ready = true;
    const { search } = this;
    if (search === undefined) {
      return;
    }

    // Detach the active search while reseeding. Check input once per update and re-check the room
    // and floor before every additional attempt in the same update.
    this.search = undefined;
    if (this.showedProgress) {
      const pressed = playerTookControl();
      if (pressed && this.cancelArmed) {
        recordSearch(search, "Stopped by player");
        this.showNotice(
          search,
          countNotice("Stopped by player", search.attempts),
        );
        this.loading.finish();
        return;
      }
      this.cancelArmed = !pressed;
    }
    const start = Isaac.GetTime();
    let before = start;
    let current = search;
    let count = 0;
    for (;;) {
      const menuOpen = menuIsOpen();
      if (menuOpen && !current.showProgress) {
        this.search = current;
        holdPlayerControls();
        return;
      }
      if (
        menuOpen ||
        !inStartingRoom() ||
        game.GetLevel().GetDungeonPlacementSeed() !== current.placement
      ) {
        recordSearch(current, menuOpen ? "Stopped by menu" : "Interrupted");
        return;
      }
      const next = this.reroll(current);
      if (next === undefined) {
        this.loading.finish();
        return;
      }
      count++;
      const now = Isaac.GetTime();
      if (!canFitAnotherReroll(count, now - start, now - before)) {
        this.search = next;
        holdPlayerControls();
        return;
      }
      current = next;
      before = now;
    }
  }

  @Callback(ModCallback.POST_RENDER)
  postRender(): void {
    const { search, loading, notice } = this;
    // Cover pending rerolls even before the first playable frame.
    if (search === undefined && this.hidHUD) {
      this.restoreHUD();
    }
    if (search === undefined && (notice === undefined || !this.ready)) {
      return;
    }
    if (menuIsOpen()) {
      this.restoreHUD();
      if (search?.showProgress === true) {
        recordSearch(search, "Stopped by menu");
        this.search = undefined;
      }
      this.notice = undefined;
      return;
    }
    if (game.IsPaused()) {
      this.restoreHUD();
      return;
    }
    const height = Isaac.GetScreenHeight();
    if (search === undefined) {
      if (this.noticeUntil === 0) {
        this.noticeUntil = Isaac.GetTime() + 2000;
      }
      if (notice !== undefined && Isaac.GetTime() < this.noticeUntil) {
        centerText(notice, height - 36);
      } else {
        this.notice = undefined;
      }
      return;
    }
    const width = Isaac.GetScreenWidth();
    const now = Isaac.GetTime();
    loading.render(width, height);
    const hud = game.GetHUD();
    if (hud.IsVisible()) {
      hud.SetVisible(false);
      this.hidHUD = true;
    }
    if (!search.showProgress) {
      return;
    }
    // Only accept a fresh press after the player has seen how to cancel.
    if (!this.ready || now - search.start < SEARCH_DETAILS_MS) {
      return;
    }
    if (!this.showedProgress) {
      this.showedProgress = true;
      this.cancelArmed = !playerTookControl();
    }
    // Room and curse filters are fixed for this search. Reflow only after a resize.
    if (this.goalWidth !== width) {
      this.goalWidth = width;
      const font = overlayFont();
      this.goals = wrapSearchText(
        searchGoals(search),
        width - 60,
        (text) => font?.GetStringWidthUTF8(text) ?? Isaac.GetTextWidth(text),
      );
    }
    // Leave room for the floor banner during a new run.
    centerText(
      `${MOD_NAME}  -  ${translate("Rerolls")}: ${search.attempts} / ${MAX_RESEEDS}`,
      height * 0.33 - 13,
      true,
    );
    let y = height * 0.67;
    const lineHeight = overlayFont() === undefined ? 12 : 14;
    for (const line of this.goals) {
      centerText(line, y, true);
      y += lineHeight;
    }
    centerText(
      translate(
        this.cancelArmed
          ? "Move or shoot to stop searching"
          : "Release, then move or shoot to stop",
      ),
      Math.max(height * 0.8, y + 5),
    );
  }

  @Callback(ModCallback.PRE_GAME_EXIT)
  preGameExit(): void {
    this.restoreHUD();
    this.search = undefined;
    this.notice = undefined;
  }

  // Isaac stops at the first non-nil answer. Observe generation before other mods can block our
  // request, so their veto doesn't look like a floor that skipped generation.
  @PriorityCallback(ModCallback.POST_CURSE_EVAL, CallbackPriority.IMPORTANT)
  observeCurseEval(): undefined {
    if (this.forcedCurse !== undefined) {
      this.curseEvaluations++;
    }
    return undefined;
  }

  @Callback(ModCallback.POST_CURSE_EVAL)
  postCurseEval(
    curses: BitFlags<LevelCurse>,
  ): BitFlags<LevelCurse> | undefined {
    if (this.forcedCurse === undefined) {
      return undefined;
    }
    return applyCurse(
      curses,
      STANDARD_CURSES,
      this.forcedCurse,
    ) as BitFlags<LevelCurse>;
  }
}

function deferCurse(search: Search): boolean {
  return (
    search.challenge === Challenge.NULL &&
    search.direct !== undefined &&
    search.direct !== 0 &&
    search.direct !== LevelCurse.LABYRINTH
  );
}

function hasBlackCandle(): boolean {
  for (let i = 0; i < game.GetNumPlayers(); i++) {
    if (Isaac.GetPlayer(i).HasCollectible(CollectibleType.BLACK_CANDLE)) {
      return true;
    }
  }
  return false;
}

// Keep a single snapshot per save slot. Skipped runs and Continue leave it intact.
function recordSearch(search: Search, outcome: string, moved = false) {
  lastSearch.elapsed = Math.max(0, Isaac.GetTime() - search.start);
  lastSearch.attempts = search.attempts;
  lastSearch.moved = moved;
  lastSearch.outcome = outcome;
  lastSearch.room = search.rooms.size === 0 ? "Any" : "No match";
  if (outcome === "Matched" && search.rooms.size > 0) {
    const match = adjacentTypes(search.rooms).find((type) =>
      search.rooms.has(type),
    );
    if (match !== undefined) {
      lastSearch.room = roomLabel(match);
    }
  }
  const curses = game.GetLevel().GetCurses();
  const names = CURSE_OPTIONS.filter(
    (option) => (curses & option[2]) !== 0,
  ).map((option) =>
    option[1].replace("Curse of the ", "").replace("Curse of ", ""),
  );
  lastSearch.curse = names.join(", ");
  if (names.length === 0) {
    lastSearch.curse = curses === 0 ? "None" : "Other";
    if (search.xlUnavailable === true) {
      if (search.rooms.size === 0) {
        lastSearch.outcome = "XL unavailable";
      } else {
        lastSearch.curse = "XL unavailable";
      }
    }
  }
}

function roomLabel(type: RoomType): string {
  for (const option of ROOM_OPTIONS) {
    const types: readonly RoomType[] = option[2];
    if (types.includes(type)) {
      return option[3];
    }
  }
  return type === RoomType.ANGEL ? "Angel Room" : "Devil Room";
}

function searchGoals(search: Search): readonly string[] {
  // Use the active filters after challenge restrictions and character substitutions.
  const goals: string[] = [];
  const { rooms } = search;
  const names: string[] = [];
  function addRoom(types: readonly number[], name: string) {
    if (types.some((type) => rooms.has(type))) {
      names.push(translate(name));
    }
  }
  for (const option of ROOM_OPTIONS) {
    addRoom(option[2], option[3]);
  }
  addRoom([RoomType.ANGEL], "Angel Room");
  addRoom([RoomType.DEVIL], "Devil Room");
  if (names.length > 0) {
    goals.push(describeAlternatives(names, translate("or")));
  }
  const curses = search.direct ?? search.curses;
  if (curses !== undefined) {
    const selections = CURSE_OPTIONS.filter(
      (option) => (curses & option[2]) !== 0,
    );
    goals.push(
      describeCurses(
        selections.map(([, name]) => translate(name)),
        translate("or"),
        translate("No curses"),
      ),
    );
  }
  return goals;
}

function countNotice(
  status: "Matched" | "Stopped by player",
  attempts: number,
): string {
  return `${translate(status)}. ${translate("Rerolls")}: ${attempts}`;
}

const overlay: { language: string; font: Font | undefined } = {
  language: "",
  font: undefined,
};
function overlayFont(): Font | undefined {
  const language = gameLanguage();
  if (language === "en") {
    return undefined;
  }
  if (language !== overlay.language) {
    overlay.language = language;
    const font = Font();
    // cspell:ignore teammeatex teammeatfont
    font.Load(
      isRepentancePlus()
        ? "font/teammeatex/teammeatex10.fnt"
        : "font/teammeatfont10.fnt",
    );
    overlay.font = font.IsLoaded() ? font : undefined;
  }
  return overlay.font;
}

function centerText(text: string, y: number, gold = false) {
  const font = overlayFont();
  if (font !== undefined) {
    const width = font.GetStringWidthUTF8(text);
    // Keep pixel fonts at native size unless a line would cross the screen.
    const scale = Math.min(
      1,
      (Isaac.GetScreenWidth() - 24) / Math.max(1, width),
    );
    const x = (Isaac.GetScreenWidth() - width * scale) / 2;
    const color = KColor(1, gold ? 0.82 : 1, gold ? 0.46 : 1, 1);
    font.DrawStringScaledUTF8(text, x, y, scale, scale, color, 0, false);
    return;
  }
  Isaac.RenderText(
    text,
    (Isaac.GetScreenWidth() - Isaac.GetTextWidth(text)) / 2,
    y,
    1,
    gold ? 0.82 : 1,
    gold ? 0.46 : 1,
    1,
  );
}

function inStartingRoom(): boolean {
  const level = game.GetLevel();
  return (
    level.GetStage() === LevelStage.BASEMENT_1 &&
    level.GetCurrentRoomIndex() === level.GetStartingRoomIndex()
  );
}

function isEdenAt(index: number): boolean {
  return isEden(Isaac.GetPlayer(index));
}

function isSupportedMode(): boolean {
  const difficulty = game.Difficulty;
  return (
    (difficulty === Difficulty.NORMAL || difficulty === Difficulty.HARD) &&
    !game.IsGreedMode() &&
    game.GetVictoryLap() === 0
  );
}

function menuIsOpen(): boolean {
  return ModConfigMenu !== undefined && ModConfigMenu.IsVisible;
}

// Let the cooldown expire on its own when the search ends. Never shorten another effect's delay.
function holdPlayerControls() {
  for (let i = 0; i < game.GetNumPlayers(); i++) {
    const player = Isaac.GetPlayer(i);
    player.ControlsCooldown = Math.max(player.ControlsCooldown, 2);
  }
}

function playerTookControl(): boolean {
  for (let i = 0; i < game.GetNumPlayers(); i++) {
    // Read the input devices directly while normal character controls are on cooldown.
    // eslint-disable-next-line complete/strict-enums -- Repentance+ also accepts IDs outside the legacy enum.
    const controller: ControllerIndex = inputSlot(
      Isaac.GetPlayer(i).ControllerIndex,
      REMAP_GAMEPADS,
    );
    const strength = (action: ButtonAction) =>
      Input.GetActionValue(action, controller) ** 2;
    if (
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
      CANCEL_ACTIONS.some((action) => Input.IsActionPressed(action, controller))
    ) {
      return true;
    }
  }
  return false;
}

function adjacentTypes(requested: ReadonlySet<number>): readonly RoomType[] {
  const level = game.GetLevel();
  const types: RoomType[] = [];
  // Grid adjacency includes hidden secret rooms, unlike checking visible doors.
  for (const index of getAdjacentRoomGridIndexes(
    level.GetStartingRoomIndex(),
  )) {
    const data = level.GetRoomByIdx(index).Data;
    if (data === undefined) {
      continue;
    }
    // XL can have two treasures. One usable starting door is enough.
    if (
      data.Type === RoomType.TREASURE &&
      requested.has(RoomType.TREASURE) &&
      isRepentancePlus() &&
      !hasTreasureEntrance()
    ) {
      continue;
    }
    types.push(data.Type);
  }
  return types;
}

function selectedRooms(
  character: PlayerType,
  lockedPlanetarium: boolean,
): ReadonlySet<number> {
  const types = new Set<RoomType>();
  for (const [key, , roomTypes] of ROOM_OPTIONS) {
    if (
      config[key] &&
      !(lockedPlanetarium && key === "enablePlanetariumRoomType")
    ) {
      for (const type of roomTypes) {
        types.add(type);
      }
    }
  }

  // Resolve Beyond after all mods have loaded, once per search.
  let treasure = RoomType.TREASURE;
  if (BeyondMod !== undefined) {
    switch (character) {
      case Isaac.GetPlayerTypeByName("Sin", false): {
        treasure = RoomType.DEVIL;

        break;
      }

      case Isaac.GetPlayerTypeByName("Sin", true): {
        treasure = RoomType.ANGEL;

        break;
      }

      case Isaac.GetPlayerTypeByName("The Rotten", true): {
        types.delete(RoomType.TREASURE);
        types.delete(RoomType.PLANETARIUM);
        types.delete(RoomType.SHOP);

        break;
      }
      // No default
    }
    if (treasure !== RoomType.TREASURE) {
      types.delete(RoomType.PLANETARIUM);
      if (types.delete(RoomType.TREASURE)) {
        types.add(treasure);
      }
    }
  }

  return types;
}

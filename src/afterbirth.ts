// The Repentance callback dispatcher and data manager cannot load in Afterbirth+.
import { challengeFilters } from "./challenges";
import { neighbor } from "./classicStart";
import { LOG_HEADER, MOD_NAME } from "./constants";
import {
  config,
  CURSE_OPTIONS,
  initLegacyMenu,
  lastSearch,
  ROOM_OPTIONS,
  saveLegacyMenu,
} from "./legacyMenu";
import { createOverlay, playerInput } from "./legacySearchScreen";
import { LoadingScreen } from "./loadingScreen";
import {
  applyCurse,
  canFitAnotherReroll,
  checkFloor,
  curseFilter,
  matchesCurse,
  QUICK_MS,
  selectedCurse,
} from "./quickStart";
import { relocateTreasure } from "./relocate";
import {
  Challenge,
  Difficulty,
  DoorSlot,
  LevelCurse,
  LevelStage,
  ModCallback,
  PlayerType,
  RoomShape,
  RoomType,
} from "./sharedEnums";

declare const _G: {
  readonly ModCallbacks?: { readonly MC_POST_CURSE_EVAL?: number };
};

const standard = CURSE_OPTIONS.reduce((mask, option) => mask | option[2], 0);
const canSetCurse =
  _G.ModCallbacks?.MC_POST_CURSE_EVAL === ModCallback.POST_CURSE_EVAL;

class Search {
  readonly rooms: ReadonlySet<number>;
  readonly curses: number | undefined;
  readonly direct: number | undefined;
  readonly challenge: Challenge;
  readonly extended: boolean;
  readonly showProgress = config.showSearchText;

  attempts = 0;
  placement = Game().GetLevel().GetDungeonPlacementSeed();
  start = Isaac.GetTime();
  ready = false;
  shown = false;
  armed = false;

  constructor(
    rooms: ReadonlySet<number>,
    curses: number | undefined,
    direct: number | undefined,
    challenge: Challenge,
    extended: boolean,
  ) {
    this.rooms = rooms;
    this.curses = curses;
    this.direct = direct;
    this.challenge = challenge;
    this.extended = extended;
  }
}

const slots = [
  DoorSlot.LEFT_0,
  DoorSlot.UP_0,
  DoorSlot.RIGHT_0,
  DoorSlot.DOWN_0,
] as const;

// Prefer every natural match over a trade.
function nearby(level: Level, rooms: ReadonlySet<number>): string | undefined {
  if (rooms.size === 0) {
    return "Any";
  }
  const start = level.GetStartingRoomIndex();
  for (const slot of slots) {
    const index: int | undefined = neighbor(start, slot);
    if (index !== undefined) {
      const type = level.GetRoomByIdx(index).Data?.Type;
      if (type !== undefined && rooms.has(type)) {
        return ROOM_OPTIONS.find((option) => option[2].includes(type))?.[3];
      }
    }
  }
  return undefined;
}

// Resolve the read-only room list to writable descriptors in the single Afterbirth+ dimension.
function moveAfterbirthRoom(level: Level, rooms: ReadonlySet<number>): boolean {
  const room = Game().GetRoom();
  if (room.GetRoomShape() !== RoomShape.SHAPE_1x1) {
    return false;
  }
  const doors: GridEntityDoor[] = [];
  let treasure: GridEntityDoor | undefined;
  for (const slot of slots) {
    const door = room.GetDoor(slot);
    if (door === undefined || door.IsLocked() || door.IsBusted()) {
      continue;
    }
    if (door.TargetRoomType === RoomType.TREASURE) {
      treasure = door;
    } else if (door.TargetRoomType === RoomType.DEFAULT) {
      doors.push(door);
    }
  }
  if (treasure === undefined && doors.length === 0) {
    return false;
  }
  const list = level.GetRooms();
  const descriptors: RoomDescriptor[] = [];
  for (let i = 0; i < list.Size; i++) {
    const d = list.Get(i);
    if (d !== undefined && d.SafeGridIndex >= 0 && d.SafeGridIndex < 169) {
      descriptors.push(level.GetRoomByIdx(d.SafeGridIndex));
    }
  }
  const trade = (door: GridEntityDoor) =>
    relocateTreasure(level, door, descriptors, rooms, true);
  return (treasure !== undefined && trade(treasure)) || doors.some(trade);
}

function eligible(game: Game, challenge: Challenge): boolean {
  const level = game.GetLevel();
  if (
    !config.enabled ||
    (game.Difficulty !== Difficulty.NORMAL &&
      game.Difficulty !== Difficulty.HARD) ||
    game.IsGreedMode() ||
    game.GetVictoryLap() !== 0 ||
    Isaac.GetChallenge() !== challenge ||
    game.GetNumPlayers() !== 1 ||
    level.GetStage() !== LevelStage.BASEMENT_1 ||
    level.GetCurrentRoomIndex() !== level.GetStartingRoomIndex()
  ) {
    return false;
  }
  const character = Isaac.GetPlayer(0).GetPlayerType();
  return (
    character !== PlayerType.EDEN &&
    (config.enableModdedCharacters || character <= PlayerType.SOUL)
  );
}

function begin(game: Game): Search | undefined {
  const challenge = Isaac.GetChallenge();
  if (
    !eligible(game, challenge) ||
    (challenge === Challenge.NULL
      ? game.GetSeeds().IsCustomRun()
      : !config.enableChallenges || challenge > Challenge.PONG)
  ) {
    return undefined;
  }
  const selected = new Set<number>();
  for (const [key, , types] of ROOM_OPTIONS) {
    if (config[key]) {
      for (const type of types) {
        selected.add(type);
      }
    }
  }
  const choices = CURSE_OPTIONS.filter(([key]) => config[key]).map(
    (option) => option[2],
  );
  const mask = curseFilter(config.enableLevelCurses, choices);
  if (mask === undefined && selected.size === 0) {
    return undefined;
  }
  const filters =
    challenge === Challenge.NULL
      ? {
          rooms: selected,
          curses: mask,
          allowDirect: true,
        }
      : challengeFilters(challenge, selected, mask);
  if (filters === undefined) {
    return undefined;
  }
  const direct =
    canSetCurse && filters.allowDirect
      ? selectedCurse(filters.curses, choices, game.GetSeeds().GetStartSeed())
      : undefined;
  return new Search(
    filters.rooms,
    filters.curses,
    direct,
    challenge,
    config.extendedSearch && challenge !== Challenge.SPEED,
  );
}

function finish(s: Search, outcome: string, room = "No match", moved = false) {
  const curses = Game().GetLevel().GetCurses();
  const names = CURSE_OPTIONS.filter(
    (option) => (curses & option[2]) !== 0,
  ).map(([, name]) =>
    name.replace("Curse of the ", "").replace("Curse of ", ""),
  );
  lastSearch.curse = names.join(", ");
  if (names.length === 0) {
    lastSearch.curse = curses === 0 ? "None" : "Other";
  }
  lastSearch.room = room;
  lastSearch.outcome = outcome;
  lastSearch.moved = moved;
  lastSearch.attempts = s.attempts;
  lastSearch.elapsed = Math.max(0, Isaac.GetTime() - s.start);
  saveLegacyMenu();
}

function complete(s: Search, generated = false): boolean {
  const level = Game().GetLevel();
  const placement = level.GetDungeonPlacementSeed();
  const curses = level.GetCurses();
  const cursesOK = matchesCurse(s.curses, curses);
  let room = cursesOK ? nearby(level, s.rooms) : undefined;
  // Afterbirth+ can reuse a placement seed across different generated floors.
  const unchanged = s.attempts > 0 && !generated && placement === s.placement;
  const moved =
    cursesOK &&
    room === undefined &&
    !unchanged &&
    s.challenge === Challenge.NULL &&
    (curses & LevelCurse.LABYRINTH) === 0 &&
    moveAfterbirthRoom(level, s.rooms);
  if (moved) {
    room = nearby(level, s.rooms);
  }
  const result = checkFloor({
    roomsOK: room !== undefined,
    cursesOK,
    forced: s.attempts > 0 && s.direct !== undefined,
    unchanged,
    attempts: s.attempts,
    elapsed: Isaac.GetTime() - s.start,
    extended: s.extended,
  });
  s.placement = placement;
  if (result === "continue") {
    return false;
  }
  const outcomes = {
    matched: "Matched",
    conflict: "Curse blocked",
    unchanged: "Floor unchanged",
    limit: s.extended ? "Reroll limit reached" : "Quick search ended",
  } as const;
  finish(s, outcomes[result], room, moved);
  return true;
}

function menuOpen(): boolean {
  return ModConfigMenu !== undefined && ModConfigMenu.IsVisible;
}

function hold() {
  const p = Isaac.GetPlayer(0);
  p.ControlsCooldown = Math.max(p.ControlsCooldown, 2);
}

export function initAfterbirth(): void {
  const mod = RegisterMod(MOD_NAME, 1);
  initLegacyMenu(mod);
  let active: Search | undefined;
  let direct: number | undefined;
  let generated = false;
  const loading = new LoadingScreen();
  let overlay: ReturnType<typeof createOverlay> | undefined;
  let quickElapsed = 0;
  const clear = () => {
    active = undefined;
    direct = undefined;
    overlay = undefined;
  };
  const guarded = (step: () => void) => {
    try {
      step();
    } catch (error) {
      clear();
      Isaac.DebugString(
        `${LOG_HEADER} Afterbirth+ search stopped: ${tostring(error)}`,
      );
    }
  };
  if (canSetCurse) {
    mod.AddCallback(ModCallback.POST_CURSE_EVAL, (curses) => {
      if (direct === undefined) {
        return undefined;
      }
      return applyCurse(curses, standard, direct) as BitFlags<LevelCurse>;
    });
  }

  // eslint-disable-next-line @typescript-eslint/no-deprecated -- Afterbirth+ needs the synchronous native event during reseed.
  mod.AddCallback(ModCallback.POST_NEW_LEVEL, () => {
    generated = true;
  });

  const batch = (s: Search) => {
    const game = Game();
    const start = Isaac.GetTime();
    let before = start;
    let count = 0;
    for (;;) {
      const inMenu = menuOpen();
      if (inMenu && !s.showProgress) {
        active = s;
        hold();
        return;
      }
      if (
        inMenu ||
        !eligible(game, s.challenge) ||
        game.GetLevel().GetDungeonPlacementSeed() !== s.placement
      ) {
        finish(s, inMenu ? "Stopped by menu" : "Interrupted");
        return;
      }
      ({ direct } = s);
      generated = false;
      try {
        Isaac.ExecuteCommand("reseed");
      } finally {
        direct = undefined;
      }
      s.attempts++;
      if (complete(s, generated)) {
        if (s.ready) {
          loading.finish();
        }
        return;
      }
      const now = Isaac.GetTime();
      count++;
      if (
        s.ready
          ? !canFitAnotherReroll(count, now - start, now - before)
          : now - s.start >= QUICK_MS
      ) {
        active = s;
        hold();
        return;
      }
      before = now;
    }
  };

  // eslint-disable-next-line @typescript-eslint/no-deprecated -- No reordered callback in Afterbirth+.
  mod.AddCallback(ModCallback.POST_GAME_STARTED, (continued) => {
    clear();
    if (continued) {
      return;
    }
    guarded(() => {
      const s = begin(Game());
      if (s !== undefined && !complete(s)) {
        batch(s);
        if (active !== undefined) {
          loading.start();
        }
        quickElapsed = Isaac.GetTime() - s.start;
      }
    });
  });
  mod.AddCallback(ModCallback.POST_UPDATE, () => {
    const s = active;
    if (s === undefined) {
      return;
    }
    active = undefined;
    guarded(() => {
      if (!s.ready) {
        s.ready = true;
        s.start = Isaac.GetTime() - quickElapsed;
      }
      if (s.shown) {
        const pressed = playerInput();
        if (pressed && s.armed) {
          finish(s, "Stopped by player");
          loading.finish();
          return;
        }
        s.armed = !pressed;
      }
      batch(s);
    });
  });
  mod.AddCallback(ModCallback.POST_RENDER, () => {
    const s = active;
    if (s === undefined || menuOpen()) {
      return;
    }
    guarded(() => {
      const room = Game().GetRoom();
      const center = room.WorldToScreenPosition(room.GetCenterPos());
      const now = Isaac.GetTime();
      loading.render(Math.round(center.X * 2), Math.round(center.Y * 2));
      if (!s.showProgress || !s.ready || now - s.start < 1000) {
        return;
      }
      if (!s.shown) {
        s.shown = true;
        s.armed = !playerInput();
      }
      overlay ??= createOverlay(s.rooms, s.direct ?? s.curses);
      overlay(s.attempts, s.armed);
    });
  });
  mod.AddCallback(ModCallback.PRE_GAME_EXIT, clear);
}

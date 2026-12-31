import { neighbor, preferredDestination } from "./classicStart";
import { LOG_HEADER } from "./constants";
import {
  DisplayFlag,
  DoorVariant,
  LevelCurse,
  RoomDescriptorFlag,
  RoomShape,
  RoomType,
} from "./sharedEnums";

function untouched(room: RoomDescriptor, legacy: boolean): boolean {
  if (legacy) {
    // Afterbirth+ has no descriptor flags. Its miniboss marker must be explicitly clear.
    const abp: { readonly SurpriseMiniboss?: boolean } = room;
    return (
      room.VisitedCount === 0 &&
      abp.SurpriseMiniboss !== undefined &&
      !abp.SurpriseMiniboss
    );
  }
  return (
    room.VisitedCount === 0 &&
    (room.Flags &
      (RoomDescriptorFlag.RED_ROOM |
        RoomDescriptorFlag.DEVIL_TREASURE |
        RoomDescriptorFlag.SURPRISE_MINIBOSS)) ===
      0
  );
}

// Only swap dead ends. A secret room behind a wall isn't an exit, but the new room must still
// support the wall opening. Never block a path through a floor.
function compatible(
  level: Level,
  index: number,
  doors: number,
  start: number,
  source: boolean,
  movingSecret: boolean,
): boolean {
  let exits = 0;
  for (let slot = 0; slot < 4; slot++) {
    const adjacent: int | undefined = neighbor(index, slot);
    if (adjacent === undefined) {
      continue;
    }
    const data = level.GetRoomByIdx(adjacent).Data;
    if (data === undefined) {
      continue;
    }
    if ((doors & (1 << slot)) === 0) {
      return false;
    }
    // A Super Secret Room's only neighbor must stay ordinary. A matching door mask alone would let
    // a Treasure Room replace that neighbor.
    if (
      data.Type === RoomType.SUPER_SECRET ||
      data.Type === RoomType.ULTRA_SECRET
    ) {
      return false;
    }
    if (data.Type === RoomType.SECRET) {
      if (movingSecret) {
        return false;
      }
      continue;
    }
    if (
      (adjacent === start) !== source ||
      data.Type !== RoomType.DEFAULT ||
      data.Shape !== RoomShape.SHAPE_1x1
    ) {
      return false;
    }
    exits++;
  }
  return exits === 1;
}

// A Secret or Curse Room would disqualify the intervening red room as an approach to an Ultra
// Secret Room. Check only the position it moves to.
function blocksUltraSecret(
  rooms: readonly RoomDescriptor[],
  index: number,
  incoming: RoomType,
): boolean {
  if (incoming !== RoomType.CURSE && incoming !== RoomType.SECRET) {
    return false;
  }
  return rooms.some((room) => {
    if (room.Data?.Type !== RoomType.ULTRA_SECRET) {
      return false;
    }
    const other = room.SafeGridIndex;
    const dx = Math.abs((index % 13) - (other % 13));
    const dy = Math.abs(Math.floor(index / 13) - Math.floor(other / 13));
    return dx + dy === 2;
  });
}

// Approximate rarity by how often each type appeared on our first-floor samples. This order only
// breaks ties between safe swaps. It never forces an extra reroll.
const SWAPPABLE = [
  RoomType.CLEAN_BEDROOM,
  RoomType.DIRTY_BEDROOM,
  RoomType.MINI_BOSS,
  RoomType.DICE,
  RoomType.PLANETARIUM,
  RoomType.LIBRARY,
  RoomType.SACRIFICE,
  RoomType.CURSE,
  RoomType.SECRET,
  RoomType.SHOP,
] as const;

const specialEntrances: Readonly<Partial<Record<RoomType, DoorVariant>>> = {
  [RoomType.DICE]: DoorVariant.LOCKED_DOUBLE,
  [RoomType.CLEAN_BEDROOM]: DoorVariant.LOCKED_CRACKED,
  [RoomType.DIRTY_BEDROOM]: DoorVariant.LOCKED_CRACKED,
  [RoomType.SECRET]: DoorVariant.HIDDEN,
};

// SetRoomTypes alone leaves the original unlocked treasure entrance in place.
function replaceEntrance(
  door: GridEntityDoor,
  type: RoomType,
  legacy: boolean,
) {
  const variant = specialEntrances[type];
  if (variant !== undefined) {
    door.SetVariant(variant);
    door.Close(true);
  }
  door.SetRoomTypes(RoomType.DEFAULT, type);
  // Afterbirth+ still charges one key to open the first-floor Shop.
  if (
    type === RoomType.LIBRARY ||
    type === RoomType.PLANETARIUM ||
    (legacy && type === RoomType.SHOP)
  ) {
    door.SetLocked(true);
    door.Close(true);
  }
}

// Without a requested set, move treasure into an ordinary dead end for classic placement.
export function relocateTreasure(
  level: Level,
  door: GridEntityDoor,
  rooms: readonly RoomDescriptor[],
  requested: ReadonlySet<number> | undefined,
  legacy: boolean,
): boolean {
  const ordinary = legacy && door.TargetRoomType === RoomType.DEFAULT;
  const allowed: RoomType[] =
    requested === undefined
      ? [RoomType.DEFAULT]
      : SWAPPABLE.filter((type) => requested.has(type));
  if (ordinary && requested !== undefined && requested.has(RoomType.TREASURE)) {
    allowed.push(RoomType.TREASURE);
  }
  if (allowed.length === 0) {
    return false;
  }
  const start = level.GetStartingRoomIndex();
  const treasures = rooms.filter(
    (room) => room.Data?.Type === RoomType.TREASURE,
  );
  const xl = !legacy && (level.GetCurses() & LevelCurse.LABYRINTH) !== 0;
  // XL has two treasure rooms. Only the one connected to this door can move.
  if (
    treasures.length !== (xl ? 2 : 1) ||
    (xl && (requested === undefined || requested.has(RoomType.TREASURE)))
  ) {
    return false;
  }
  const from = ordinary
    ? rooms.find((d) => d.SafeGridIndex === door.TargetRoomIndex)
    : treasures.find((d) => d.SafeGridIndex === door.TargetRoomIndex);
  if (
    from?.Data === undefined ||
    from.Data.Type !== door.TargetRoomType ||
    from.SacrificeDone ||
    !untouched(from, legacy) ||
    from.SafeGridIndex !== door.TargetRoomIndex ||
    neighbor(start, door.Slot) !== from.SafeGridIndex
  ) {
    return false;
  }
  const original = from.Data;
  // Swapping a narrow room would change the room shape in place.
  if (original.Shape !== RoomShape.SHAPE_1x1) {
    return false;
  }
  const to = preferredDestination(
    rooms,
    allowed,
    (candidate) =>
      candidate.Data?.Shape === RoomShape.SHAPE_1x1 &&
      candidate.SafeGridIndex !== start &&
      untouched(candidate, legacy) &&
      !candidate.SacrificeDone &&
      !blocksUltraSecret(rooms, from.SafeGridIndex, candidate.Data.Type) &&
      (requested === undefined ||
        (candidate.ShopItemIdx === from.ShopItemIdx &&
          candidate.ShopItemDiscountIdx === from.ShopItemDiscountIdx)) &&
      compatible(
        level,
        candidate.SafeGridIndex,
        original.Doors,
        start,
        false,
        candidate.Data.Type === RoomType.SECRET,
      ) &&
      compatible(
        level,
        from.SafeGridIndex,
        candidate.Data.Doors,
        start,
        true,
        candidate.Data.Type === RoomType.SECRET,
      ),
  );
  if (to?.Data === undefined) {
    return false;
  }
  const replacement = to.Data;

  // Keep the map positions and move the unvisited room contents together.
  from.Data = replacement;
  to.Data = original;
  if (!legacy) {
    const flags = from.Flags;
    from.Flags = to.Flags;
    to.Flags = flags;
  }
  const spawn = from.SpawnSeed;
  from.SpawnSeed = to.SpawnSeed;
  to.SpawnSeed = spawn;
  const award = from.AwardSeed;
  from.AwardSeed = to.AwardSeed;
  to.AwardSeed = award;
  const decoration = from.DecorationSeed;
  from.DecorationSeed = to.DecorationSeed;
  to.DecorationSeed = decoration;
  replaceEntrance(door, replacement.Type, legacy);
  // Match Isaac's map treatment of unvisited rooms. The original treasure icon would otherwise
  // disclose hidden rooms and mark unlabelled rooms.
  if (replacement.Type === RoomType.SECRET) {
    from.DisplayFlags = to.DisplayFlags;
  }
  if (
    (legacy &&
      replacement.Type !== RoomType.SECRET &&
      replacement.Type !== RoomType.TREASURE &&
      replacement.Type !== RoomType.CURSE) ||
    replacement.Type === RoomType.MINI_BOSS ||
    replacement.Type === RoomType.CLEAN_BEDROOM ||
    replacement.Type === RoomType.DIRTY_BEDROOM
  ) {
    from.DisplayFlags = (DisplayFlag.VISIBLE |
      DisplayFlag.SHADOW) as BitFlags<DisplayFlag>;
  }
  level.UpdateVisibility();
  Isaac.DebugString(
    `${LOG_HEADER} Swapped ${ordinary ? "ordinary room" : "treasure"} at ${from.SafeGridIndex} with room type ${replacement.Type} at ${to.SafeGridIndex}.`,
  );
  return true;
}

import { RoomShape, RoomType } from "isaac-typescript-definitions";
import { game, getDoors, getRoomsInsideGrid } from "isaacscript-common";
import { neighbor } from "./classicStart";
import { relocateTreasure } from "./relocate";

export function hasTreasureEntrance(): boolean {
  const level = game.GetLevel();
  const start = level.GetStartingRoomIndex();
  return getDoors(RoomType.TREASURE).some(
    (door) =>
      !door.IsLocked() &&
      !door.IsBusted() &&
      neighbor(start, door.Slot) === door.TargetRoomIndex &&
      level.GetRoomByIdx(door.TargetRoomIndex).Data?.Type === RoomType.TREASURE,
  );
}

export function moveTreasure(requested?: ReadonlySet<number>): boolean {
  if (requested?.size === 1 && requested.has(RoomType.TREASURE)) {
    return false;
  }
  if (game.GetRoom().GetRoomShape() !== RoomShape.SHAPE_1x1) {
    return false;
  }
  // On XL the first treasure may be narrow or have the wrong exits for this destination.
  for (const door of getDoors(RoomType.TREASURE)) {
    if (door.IsLocked() || door.IsBusted()) {
      continue;
    }
    if (
      relocateTreasure(
        game.GetLevel(),
        door,
        getRoomsInsideGrid(),
        requested,
        false,
      )
    ) {
      return true;
    }
  }
  return false;
}

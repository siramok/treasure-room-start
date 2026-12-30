import { RoomShape, RoomType } from "isaac-typescript-definitions";
import { game, getDoors, getRoomsInsideGrid } from "isaacscript-common";
import { relocateTreasure } from "./relocate";

export function moveTreasure(requested?: ReadonlySet<number>): boolean {
  if (requested?.size === 1 && requested.has(RoomType.TREASURE)) {
    return false;
  }
  const [door] = getDoors(RoomType.TREASURE);
  if (
    door === undefined ||
    door.IsLocked() ||
    door.IsBusted() ||
    game.GetRoom().GetRoomShape() !== RoomShape.SHAPE_1x1
  ) {
    return false;
  }
  return relocateTreasure(
    game.GetLevel(),
    door,
    getRoomsInsideGrid(),
    requested,
    false,
  );
}

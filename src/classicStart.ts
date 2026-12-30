// Pick a target once for the whole run, before any room or curse retries.
export function rollNearbyTreasure(placement: number): boolean {
  return Math.floor(placement / 256) % 4 === 0;
}

// On XL, find a natural layout instead of moving either of the two treasures.
export function shouldMoveTreasure(
  placement: number,
  xl: boolean,
  wantNearby = rollNearbyTreasure(placement),
): boolean {
  return !xl && !wantNearby;
}

// Try rarer choices first on this floor. A failed door check must not rule out a common room.
export function preferredDestination<
  T extends { readonly Data?: { readonly Type: number } },
>(
  rooms: readonly T[],
  priority: readonly number[],
  fits: (room: T) => boolean,
): T | undefined {
  for (const type of priority) {
    const room = rooms.find(
      (candidate) => candidate.Data?.Type === type && fits(candidate),
    );
    if (room !== undefined) {
      return room;
    }
  }
  return undefined;
}

// Isaac's 13 by 13 level grid. The order matches DoorSlot for 1x1 rooms.
export function neighbor(index: number, slot: number): number | undefined {
  switch (slot) {
    case 0: {
      return index % 13 === 0 ? undefined : index - 1;
    }

    case 1: {
      return index < 13 ? undefined : index - 13;
    }

    case 2: {
      return index % 13 === 12 ? undefined : index + 1;
    }

    case 3: {
      return index >= 156 ? undefined : index + 13;
    }

    default: {
      return undefined;
    }
  }
}

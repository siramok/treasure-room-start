// This module has no game dependencies so the search rules can be tested in Node.
export const QUICK_MS = 150;
export const MAX_RESEEDS = 1000;

// Newer Repentance+ builds expose zero-based gamepad IDs on players, but the Input functions
// reserve slot zero for the keyboard. Negative IDs can also arrive as unsigned 32-bit values.
export function inputSlot(device: number, remap: boolean): number {
  return remap && device >= 0 && device < 0x80_00_00_00 ? device + 1 : device;
}

// The loading screen can afford a second floor when both should fit in 48 ms. Only try three or
// four on fast machines where the whole batch should fit in a normal update. The estimate is a soft
// limit because a running reseed cannot be interrupted.
export function canFitAnotherReroll(
  count: number,
  elapsedMS: number,
  lastCostMS: number,
): boolean {
  const budgetMS = count === 1 ? 48 : 32;
  return count < 4 && elapsedMS + Math.max(1, lastCostMS) <= budgetMS;
}

// On original Repentance, check every attempt for late co-op joins.
export function canReseed(
  playerCount: number,
  allowEden: boolean,
  isEdenAt: (index: number) => boolean,
): boolean {
  if (playerCount === 0) {
    return false;
  }
  if (allowEden) {
    return true;
  }
  for (let i = 0; i < playerCount; i++) {
    if (isEdenAt(i)) {
      return false;
    }
  }
  return true;
}

// Only a treasure-only search can skip the roll. Otherwise guaranteed treasure would always win
// when players enable it alongside other rooms.
export function randomizeTreasure(
  rooms: ReadonlySet<number>,
  treasure: number,
): boolean {
  return rooms.size !== 1 || !rooms.has(treasure);
}

export function matchesRooms(
  rooms: ReadonlySet<number>,
  neighbors: readonly number[],
  movingAway?: number,
): boolean {
  // Count only rooms that will still be adjacent after any planned swap.
  return (
    rooms.size === 0 ||
    neighbors.some((type) => type !== movingAway && rooms.has(type))
  );
}

// An undefined filter is unrestricted, zero means uncursed, and other values are masks of
// acceptable curses.
export function curseFilter(
  allow: boolean,
  choices: readonly number[],
): number | undefined {
  if (!allow) {
    return 0;
  }
  if (choices.length === 0) {
    return undefined;
  }
  let mask = 0;
  for (const curse of choices) {
    mask |= curse;
  }
  return mask;
}

export function matchesCurse(
  mask: number | undefined,
  actual: number,
): boolean {
  if (mask === undefined) {
    return true;
  }
  return mask === 0 ? actual === 0 : (actual & mask) !== 0;
}

// Choose once per run from the options the challenge still allows. Zero explicitly requests an
// uncursed floor, even if individual curse choices are still saved.
export function selectedCurse(
  mask: number | undefined,
  choices: readonly number[],
  seed: number,
): number | undefined {
  if (mask === undefined || mask === 0) {
    return mask;
  }
  const allowed = choices.filter((choice) => (choice & mask) !== 0);
  return allowed.length === 0 ? undefined : allowed[seed % allowed.length];
}

export function applyCurse(
  actual: number,
  standardMask: number,
  choice: number,
): number {
  return (actual & ~standardMask) | choice;
}

// On some saves Isaac skips curse evaluation altogether. A regular curse can still be added after
// the room matches. Never turn a normal layout into a fake XL.
export function withoutLabyrinth(
  mask: number,
  labyrinth: number,
  choices: readonly number[],
  seed: number,
): number | undefined {
  const remaining = mask & ~labyrinth;
  return remaining === 0 ? undefined : selectedCurse(remaining, choices, seed);
}

// The game reports movement and firing as vectors for both input devices. Ignore small deflections
// from an idle analog stick.
export function wantsToStop(
  movementSquared: number,
  shootingSquared: number,
): boolean {
  const deadZoneSquared = 0.2 * 0.2;
  return movementSquared > deadZoneSquared || shootingSquared > deadZoneSquared;
}

type SearchResult = "matched" | "unchanged" | "limit" | "conflict" | "continue";

interface FloorCheck {
  readonly roomsOK: boolean;
  readonly cursesOK: boolean;
  readonly forced: boolean;
  readonly unchanged: boolean;
  readonly attempts: number;
  readonly elapsed: number;
  readonly extended: boolean;
}

// Evaluate the floor even when the last reroll used up the budget.
export function checkFloor(check: FloorCheck): SearchResult {
  const { roomsOK, cursesOK, forced, unchanged, attempts, elapsed, extended } =
    check;
  if (roomsOK && cursesOK) {
    return "matched";
  }
  if (forced && !cursesOK) {
    return "conflict";
  }
  if (unchanged) {
    return "unchanged";
  }
  if (attempts >= MAX_RESEEDS || (!extended && elapsed >= QUICK_MS)) {
    return "limit";
  }
  return "continue";
}

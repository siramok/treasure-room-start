// The vanilla API exposes the challenge ID but not its XML rules. IDs and masks below come from
// resources-dlc3/challenges.xml, Repentance+ 1.9.7.22.
const LAST_BUILT_IN = 45;

export function isCustomChallenge(id: number): boolean {
  return id > LAST_BUILT_IN;
}
const PITCH_BLACK = 1;
const BACKASSWARDS = 31;
const RED_REDEMPTION = 44;
const SHOP = 2;
const TREASURE = 4;
const PLANETARIUM = 24;
// Only these twelve definitions omit the treasure room ban.
const WITH_TREASURE: ReadonlySet<number> = new Set([
  1, 10, 21, 22, 25, 29, 32, 34, 40, 41, 44, 45,
]);

// Mandatory curses apply to Pitch Black, Ultra Hard and Cursed!
const FORCED_CURSES: ReadonlySet<number> = new Set([10, 34, PITCH_BLACK]);
const PITCH_BLACK_BANNED = 6; // Labyrinth and Lost

interface ChallengeFilters {
  readonly rooms: ReadonlySet<number>;
  readonly curses: number | undefined;
  readonly allowDirect: boolean;
}

// A missing result means to leave the original floor alone. Never turn an impossible request into
// an unrestricted search.
export function challengeFilters(
  id: number,
  rooms: ReadonlySet<number>,
  curses: number | undefined,
  optedIn = false,
): ChallengeFilters | undefined {
  if (isCustomChallenge(id)) {
    // Opt-in promises ordinary rooms and natural curses, not permission to override curses.
    return optedIn
      ? {
          rooms,
          curses,
          allowDirect: false,
        }
      : undefined;
  }
  if (id === BACKASSWARDS || id === RED_REDEMPTION || id < 1) {
    return undefined;
  }

  const allowedRooms = new Set(rooms);
  if (!WITH_TREASURE.has(id)) {
    allowedRooms.delete(TREASURE);
    // Planetariums cannot generate in challenges that ban treasure rooms.
    allowedRooms.delete(PLANETARIUM);
  } else if (id === PITCH_BLACK) {
    allowedRooms.delete(SHOP);
  }
  if (rooms.size > 0 && allowedRooms.size === 0) {
    return undefined;
  }

  const forced = FORCED_CURSES.has(id);
  if (forced && curses === 0) {
    return undefined;
  }
  const allowed =
    id === PITCH_BLACK && curses !== undefined
      ? curses & ~PITCH_BLACK_BANNED
      : curses;
  if (allowed === 0 && curses !== 0) {
    return undefined;
  }

  return {
    rooms: allowedRooms,
    curses: allowed,
    // The direct callback would clear mandatory curses. Let the challenge roll them naturally.
    allowDirect: !forced,
  };
}

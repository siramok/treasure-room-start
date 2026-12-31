import assert from "node:assert/strict";
import { test } from "node:test";
import { challengeFilters } from "../src/challenges.ts";
import {
  neighbor,
  preferredDestination,
  rollNearbyTreasure,
  shouldMoveTreasure,
  treasureDenominator,
} from "../src/classicStart.ts";
import {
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
} from "../src/quickStart.ts";
import {
  describeAlternatives,
  describeCurses,
  wrapSearchText,
} from "../src/searchText.ts";
import { messages } from "../src/translations.ts";

test("every English message has seven nonempty translations", () => {
  assert.ok(Object.keys(messages).length >= 100);
  for (const row of Object.values(messages)) {
    assert.ok(row);
    assert.equal(row.length, 7);
    for (const value of row) {
      assert.notEqual(value.trim(), "");
    }
  }
});

// cspell:ignore Tienda Biblioteca maldiciones
test("room and curse goals use the chosen language", () => {
  assert.equal(
    describeAlternatives(["Tienda", "Biblioteca"], messages["or"]?.[0]),
    "Tienda o Biblioteca",
  );
  assert.equal(
    describeCurses([], messages["or"]?.[0], messages["No curses"]?.[0]),
    "Sin maldiciones",
  );
});

// Engine IDs only. Importing the game bindings in Node would require the Isaac runtime.
const shop = 2;
const treasure = 4;
const planetarium = 24;
const blind = 64;
const labyrinth = 2;
const ordinary = {
  roomsOK: false,
  cursesOK: true,
  forced: false,
  unchanged: false,
  attempts: 1,
} as const;

test("room selection accepts either room, including a planetarium alone on XL", () => {
  const filter = new Set([planetarium, treasure]);
  assert.ok(matchesRooms(filter, [treasure]));
  assert.ok(matchesRooms(filter, [planetarium]));
  assert.ok(!matchesRooms(filter, [shop]));
});

test("both Edens can search in Repentance+ but stay protected in older Repentance", () => {
  const players: number[] = [];
  const isEdenAt = (i: number) => players[i] === 9 || players[i] === 30;
  assert.ok(!canReseed(0, false, isEdenAt));
  assert.ok(!canReseed(0, true, isEdenAt));
  for (const eden of [9, 30]) {
    for (let slot = 0; slot < 4; slot++) {
      players.length = 0;
      for (let i = 0; i < slot; i++) {
        players.push(0);
        assert.ok(canReseed(players.length, false, isEdenAt));
      }
      players.push(eden);
      assert.ok(!canReseed(players.length, false, isEdenAt));
      assert.ok(canReseed(players.length, true, isEdenAt));
    }
  }
});

test("shop only accepts a shop alongside guaranteed treasure", () => {
  const filter = new Set([shop]);
  assert.ok(!matchesRooms(filter, [treasure]));
  assert.ok(matchesRooms(filter, [treasure, shop]));
});

test("all room choices check the actual neighbors after placement", () => {
  // Columns are neither, treasure, planetarium, both.
  const cases = [
    [[], [true, true, true, true]],
    [[treasure], [false, true, false, true]],
    [[planetarium], [false, false, true, true]],
    [
      [treasure, planetarium],
      [false, true, true, true],
    ],
  ] as const;
  for (const [types, expected] of cases) {
    const rooms = new Set<number>(types);
    const actual = [
      matchesRooms(rooms, [treasure], treasure),
      matchesRooms(rooms, [treasure]),
      matchesRooms(rooms, [planetarium, treasure], treasure),
      matchesRooms(rooms, [planetarium, treasure]),
    ];
    assert.deepEqual(actual, expected);
  }
});

test("the search overlay lists rooms as alternatives and curses separately", () => {
  assert.equal(describeAlternatives(["Shop"]), "Shop");
  assert.equal(
    describeAlternatives(["Treasure", "Planetarium"]),
    "Treasure or Planetarium",
  );
  assert.equal(
    describeAlternatives(["Treasure", "Planetarium", "Shop"]),
    "Treasure, Planetarium or Shop",
  );
  assert.equal(describeCurses([]), "No curses");
  assert.equal(describeCurses(["Curse of the Blind"]), "Curse of the Blind");
  const goals = ["Treasure or Planetarium", "No curses"];
  const lines = wrapSearchText(goals, 13, (text) => text.length);
  assert.deepEqual(lines, ["Treasure or", "Planetarium", "No curses"]);
});

const classic = {
  classicTreasureOdds: true,
  enableRoomSwaps: true,
};

test("classic placement requires Rep+, explicit opt-in and permission to swap", () => {
  for (const plus of [false, true]) {
    for (const enableRoomSwaps of [false, true]) {
      for (const classicTreasureOdds of [false, true]) {
        const options = {
          enableRoomSwaps,
          classicTreasureOdds,
        };
        const active = plus && enableRoomSwaps && classicTreasureOdds;
        assert.equal(
          treasureDenominator(plus, false, options, true),
          undefined,
        );
        assert.equal(treasureDenominator(plus, true, options, true), undefined);
        assert.equal(
          treasureDenominator(plus, false, options, false),
          active ? 3 : undefined,
        );
        assert.equal(
          treasureDenominator(plus, true, options, false),
          active ? 6 : undefined,
        );
      }
    }
  }
});

test("classic odds target one in three Normal and one in six Hard starts", () => {
  for (const hard of [false, true]) {
    const denominator = treasureDenominator(true, hard, classic, false);
    assert.ok(denominator !== undefined);
    for (const lowBits of [0, 1, 2, 3, 4, 255]) {
      const near: boolean[] = Array.from({ length: 1200 }, (_, index) =>
        rollNearbyTreasure(index * 256 + lowBits, denominator),
      );
      assert.equal(near.filter(Boolean).length, hard ? 200 : 400);
    }
  }
});

test("placement retries preserve the original decision and never move treasure on XL", () => {
  for (const hard of [false, true]) {
    const denominator = treasureDenominator(true, hard, classic, false);
    assert.ok(denominator !== undefined);
    const keep = rollNearbyTreasure(1536, denominator);
    const distant = rollNearbyTreasure(256, denominator);
    assert.equal(keep, true);
    assert.equal(distant, false);
    assert.ok(!shouldMoveTreasure(256, false, denominator, keep));
    assert.ok(shouldMoveTreasure(1536, false, denominator, distant));
    assert.ok(!shouldMoveTreasure(1536, true, denominator, distant));
    assert.ok(!shouldMoveTreasure(256, true, denominator));
    assert.ok(shouldMoveTreasure(256, false, denominator));
    assert.ok(!shouldMoveTreasure(1536, false, denominator));
  }
});

test("a natural match survives an unavailable treasure swap", () => {
  // The original and projected layouts both qualify with a selected planetarium.
  const adjacent = [treasure, planetarium];
  for (const selected of [[], [planetarium], [treasure, planetarium]]) {
    assert.ok(matchesRooms(new Set(selected), adjacent, treasure));
    assert.ok(matchesRooms(new Set(selected), adjacent));
  }
  assert.ok(!matchesRooms(new Set([shop]), adjacent, treasure));
});

test("rare compatible rooms win without requiring another floor", () => {
  const rooms = [shop, 10, 13, planetarium].map((Type) => ({
    Data: {
      Type,
    },
  }));
  const priority = [planetarium, 12, 13, 10, shop];
  assert.equal(
    preferredDestination(rooms, priority, () => true),
    rooms[3],
  );
  assert.equal(
    preferredDestination(rooms, priority, (r) => r !== rooms[3]),
    rooms[2],
  );
  assert.equal(
    preferredDestination(rooms, [10, shop], () => true),
    rooms[1],
  );
  assert.equal(
    preferredDestination(rooms, priority, (r) => r === rooms[0]),
    rooms[0],
  );
  assert.equal(
    preferredDestination(rooms, priority, () => false),
    undefined,
  );
  assert.equal(
    preferredDestination(rooms, [], () => true),
    undefined,
  );
});

test("door slots never wrap between rows or lead off the floor", () => {
  assert.deepEqual(
    [0, 1, 2, 3].map((slot) => neighbor(84, slot)),
    [83, 71, 85, 97],
  );
  for (let i = 0; i < 169; i++) {
    for (let slot = 0; slot < 4; slot++) {
      const next = neighbor(i, slot);
      if (next !== undefined) {
        assert.ok(next >= 0 && next < 169);
        assert.equal(
          Math.abs((next % 13) - (i % 13)) +
            Math.abs(Math.floor(next / 13) - Math.floor(i / 13)),
          1,
        );
        assert.equal(neighbor(next, (slot + 2) % 4), i);
      }
    }
  }
  assert.equal(neighbor(12, 2), undefined);
  assert.equal(neighbor(13, 0), undefined);
  assert.equal(neighbor(0, 1), undefined);
  assert.equal(neighbor(168, 3), undefined);
});

test("custom challenges must opt in and cannot override built-in restrictions or force curses", () => {
  const rooms = new Set([shop, treasure]);
  assert.equal(challengeFilters(46, rooms, blind), undefined);
  assert.deepEqual(challengeFilters(46, rooms, blind, true), {
    rooms,
    curses: blind,
    allowDirect: false,
  });
  for (const id of [0, 31, 44]) {
    assert.equal(challengeFilters(id, rooms, blind, true), undefined);
  }
});

test("the default only runs in built-in challenges with normal treasure starts", () => {
  const rooms = new Set([planetarium, treasure]);
  const supported: number[] = [];
  for (let id = 1; id <= 45; id++) {
    if (challengeFilters(id, rooms, undefined) !== undefined) {
      supported.push(id);
    }
  }
  assert.deepEqual(supported, [1, 10, 21, 22, 25, 29, 32, 34, 40, 41, 45]);
});

test("a challenge can use remaining alternatives without changing saved choices", () => {
  const rooms = new Set([planetarium, shop, treasure]);
  const highBrow = challengeFilters(2, rooms, undefined);
  assert.deepEqual(highBrow?.rooms, new Set([shop]));
  const pitchBlack = challengeFilters(1, rooms, undefined);
  assert.deepEqual(pitchBlack?.rooms, new Set([planetarium, treasure]));
  assert.deepEqual(rooms, new Set([planetarium, shop, treasure]));
});

test("a valid curse request cannot override a challenge's room ban", () => {
  const treasureOnly = new Set([treasure]);
  const shopOnly = new Set([shop]);
  assert.equal(challengeFilters(2, treasureOnly, labyrinth), undefined);
  assert.equal(challengeFilters(1, shopOnly, blind), undefined);
  const highBrow = challengeFilters(2, shopOnly, labyrinth);
  assert.equal(highBrow?.curses, labyrinth);
  assert.deepEqual(highBrow.rooms, new Set([shop]));
});

test("either treasure or shop can qualify when a challenge bans the other", () => {
  const rooms = new Set([shop, treasure]);
  for (const [id, allowed, banned] of [
    [1, treasure, shop],
    [2, shop, treasure],
  ] as const) {
    const filters = challengeFilters(id, rooms, undefined, true);
    assert.ok(filters);
    assert.ok(matchesRooms(filters.rooms, [allowed]));
    assert.ok(!matchesRooms(filters.rooms, [banned]));
  }
});

test("curse-only searches respect challenge bans and mandatory curses", () => {
  const empty = new Set<number>();
  assert.equal(challengeFilters(2, empty, 0)?.curses, 0);
  assert.equal(challengeFilters(1, empty, labyrinth), undefined);
  assert.equal(challengeFilters(1, empty, labyrinth | blind)?.curses, blind);
  for (const id of [1, 10, 34]) {
    assert.equal(challengeFilters(id, empty, 0), undefined);
    assert.equal(challengeFilters(id, empty, blind)?.allowDirect, false);
  }
  assert.equal(challengeFilters(21, empty, labyrinth)?.allowDirect, true);
});

test("skip reversed, disconnected and unknown challenge starts even for shops", () => {
  const rooms = new Set([shop]);
  for (const id of [-1, 0, 31, 44, 46, 1000]) {
    assert.equal(challengeFilters(id, rooms, undefined), undefined);
  }
});

test("any one enabled room and any one selected curse must match on the same floor", () => {
  const rooms = new Set([planetarium, shop, treasure]);
  const curses = curseFilter(true, [blind, labyrinth]);
  for (const type of [planetarium, shop, treasure, 1]) {
    for (const curse of [blind, labyrinth, 0, 1]) {
      const result = checkFloor({
        ...ordinary,
        roomsOK: matchesRooms(rooms, [type]),
        cursesOK: matchesCurse(curses, curse),
      });
      const expected = type !== 1 && (curse === blind || curse === labyrinth);
      assert.equal(result, expected ? "matched" : "continue");
    }
  }
});

test("no room selection still honors a request for no curses", () => {
  const roomsOK = matchesRooms(new Set<number>(), []);
  const mask = curseFilter(false, [blind]);
  assert.ok(roomsOK);
  assert.ok(!matchesCurse(mask, blind));
  assert.ok(matchesCurse(mask, 0));
  assert.equal(
    checkFloor({
      ...ordinary,
      roomsOK,
      cursesOK: matchesCurse(mask, blind),
    }),
    "continue",
  );
});

test("unrestricted and explicitly selected curses behave differently", () => {
  const natural = curseFilter(true, []);
  assert.equal(natural, undefined);
  assert.ok(matchesCurse(natural, 0));
  assert.ok(matchesCurse(natural, blind));
  const either = curseFilter(true, [blind, labyrinth]);
  assert.ok(!matchesCurse(either, 0));
  assert.ok(matchesCurse(either, blind));
  assert.ok(matchesCurse(either, labyrinth));
  assert.ok(!matchesCurse(either, 1));
});

test("only an explicit curse preference can override a reroll", () => {
  const choices = [blind, labyrinth];
  assert.equal(selectedCurse(undefined, [], 5), undefined);
  assert.equal(selectedCurse(0, choices, 5), 0);
  assert.equal(selectedCurse(blind | labyrinth, choices, 4), blind);
  assert.equal(selectedCurse(blind | labyrinth, choices, 5), labyrinth);
  assert.equal(selectedCurse(blind, choices, 5), blind);
  assert.equal(selectedCurse(blind, [], 5), undefined);
});

test("one seed picks the same allowed curse throughout the search", () => {
  const choices = [blind, labyrinth, 1];
  const selected = curseFilter(true, choices);
  const counts = new Map<number, number>();
  for (let seed = 1; seed <= 300; seed++) {
    const choice = selectedCurse(selected, choices, seed);
    assert.ok(choice !== undefined);
    assert.equal(choice, selectedCurse(selected, choices, seed));
    counts.set(choice, (counts.get(choice) ?? 0) + 1);
  }
  for (const choice of choices) {
    assert.equal(counts.get(choice), 100);
  }
});

test("a skipped curse callback drops only the unavailable XL choice", () => {
  const choices = [blind, labyrinth, 1];
  assert.equal(withoutLabyrinth(labyrinth, labyrinth, choices, 1), undefined);
  assert.equal(
    withoutLabyrinth(labyrinth | blind, labyrinth, choices, 1),
    blind,
  );
  assert.equal(
    withoutLabyrinth(labyrinth | blind | 1, labyrinth, choices, 1),
    1,
  );
});

test("direct curse selection preserves unrelated bits and stops on a conflict", () => {
  const custom = 256;
  assert.equal(
    applyCurse(blind + custom, blind + labyrinth, labyrinth),
    custom + labyrinth,
  );
  assert.equal(applyCurse(blind + custom, blind + labyrinth, 0), custom);
  assert.equal(
    checkFloor({
      ...ordinary,
      forced: true,
      cursesOK: false,
    }),
    "conflict",
  );
});

test("search continues until the reroll limit or an unchanged floor", () => {
  assert.equal(
    checkFloor({
      ...ordinary,
      unchanged: true,
    }),
    "unchanged",
  );
  assert.equal(
    checkFloor({
      ...ordinary,
      attempts: MAX_RESEEDS - 1,
    }),
    "continue",
  );
  assert.equal(
    checkFloor({
      ...ordinary,
      attempts: MAX_RESEEDS,
    }),
    "limit",
  );
});

test("fast searches use spare time and always yield after four attempts", () => {
  assert.equal(canFitAnotherReroll(1, 8, 8), true);
  assert.equal(canFitAnotherReroll(2, 16, 8), true);
  assert.equal(canFitAnotherReroll(3, 24, 8), true);
  assert.equal(canFitAnotherReroll(3, 27, 9), false);
  assert.equal(canFitAnotherReroll(3, 0, 0), true);
  assert.equal(canFitAnotherReroll(4, 0, 0), false);
});

test("the time budget accounts for slower floors and timer resolution", () => {
  assert.equal(canFitAnotherReroll(1, 24, 24), true);
  assert.equal(canFitAnotherReroll(1, 25, 25), false);
  assert.equal(canFitAnotherReroll(1, 45, 45), false);
  assert.equal(canFitAnotherReroll(2, 21, 12), false);
  assert.equal(canFitAnotherReroll(3, 32, 0), false);
});

test("the last possible matching floor is accepted", () => {
  assert.equal(
    checkFloor({
      ...ordinary,
      roomsOK: true,
      attempts: MAX_RESEEDS,
    }),
    "matched",
  );
});

test("gamepad slots follow the active Input API without changing keyboard or wildcard IDs", () => {
  assert.equal(inputSlot(0, true), 1);
  assert.equal(inputSlot(1, true), 2);
  assert.equal(inputSlot(3, true), 4);
  for (const device of [-2, -1, 0xff_ff_ff_fe, 0xff_ff_ff_ff]) {
    assert.equal(inputSlot(device, true), device);
  }
  for (const device of [0, 1, 2, 3]) {
    assert.equal(inputSlot(device, false), device);
  }
});

test("keyboard movement and either controller stick cancel but drift does not", () => {
  assert.ok(!wantsToStop(0, 0));
  assert.ok(!wantsToStop(0.01, 0.01));
  assert.ok(wantsToStop(1, 0));
  assert.ok(wantsToStop(0, 1));
  assert.ok(wantsToStop(0.25, 0));
  assert.ok(wantsToStop(0, 0.25));
});

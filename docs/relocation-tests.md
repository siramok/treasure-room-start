# Room relocation tests

## Repentance+

These results cover the expanded 2.0.0 prototype on Windows Repentance+ 1.9.7.22 with MCM Impure. Isaac ran on a private desktop with a copy of slot 2 and Steam Cloud off. The [integration runner](integration-tests.md#testing-room-relocation) verified the original profile and source save hashes after each run.

## What happens on Continue?

All 11 cases passed. Each case used a real swap, then continued from the menu twice, once in the same process and once after closing and relaunching Isaac. Both callbacks reported a continued run. No Continue generated a new floor. Three matching snapshots per case covered both room identities and their seeds, the placement seed, the start door, and the player's health and keys. The numbers below identify the runs for log comparison. A start seed alone cannot reproduce these layouts.

| Room           |   Run seed | Placement seed | Checks after relaunch                                                                                            |
| -------------- | ---------: | -------------: | ---------------------------------------------------------------------------------------------------------------- |
| Dice Room      | 1903119234 |     2109683787 | One chain survived both resumes. A second key opened the door and the room contained a dice floor.               |
| Clean Bedroom  | 1822034756 |     2992117759 | One damaged barrier survived both resumes. The second explosion opened the entrance. The room contained a bed.   |
| Dirty Bedroom  | 1605022593 |     4219903745 | The damaged boards survived both resumes. A second explosion opened the entrance. The room contained a bed.      |
| Miniboss Room  | 2044640040 |     2506545599 | The room held an active fight. After the test killed the enemies, Isaac could leave and the door remained open.  |
| Secret Room    |  538954147 |     1024697518 | The entrance stayed closed and absent from the map. One explosion opened it. Isaac entered and returned.         |
| Shop           |   71529545 |     1190999774 | The first-floor shop was open, required no key and contained pickups.                                            |
| Library        | 3169492837 |     2191158965 | One key opened the entrance. The room contained pickups.                                                         |
| Planetarium    | 1601796319 |     1240419224 | One key opened the entrance. The room contained pickups.                                                         |
| Treasure Room  | 2834049777 |     3620566705 | The room beside spawn was an ordinary room. The treasure door at the other end led to a Treasure Room.           |
| Curse Room     | 3313583865 |     3258275202 | Isaac took half a heart on entry and another half on exit.                                                       |
| Sacrifice Room |  761071639 |     2549904487 | The entrance was free. A further relaunch inside the room preserved progress toward the eighth sacrifice payout. |

The Curse and Sacrifice cases used TRS's normal search. The others used the compiled swap function directly on eligible generated floors and also walked through the relocated treasure entrance. The test harness supplied keys and explosions, cleared enemies and used a room transition to approach the far door from its neighboring room. It checked the dice floor and beds without activating them. Saving inside every room, character-specific door effects, interactions with other mods and item equality against an unmodified run are outside this test.

The Dice and Miniboss checks preceded a refactor that put the door variants in a lookup table. Dirty Bedroom used that table before a local variable rename. All other cases used the final table. The following independent floor sample exercised all five new variants with the final table.

## Does relocation find additional matches?

The test generated 2,000 distinct uncursed first-floor layouts. Each row counts natural matches first, then additional matches from swapping an existing room. The prototype skipped the swap on the normal one-in-five treasure placement roll. A layout could contribute to multiple natural counts and at most one extra match.

| Selection               | Naturally adjacent | Extra matches | Total |
| ----------------------- | -----------------: | ------------: | ----: |
| Bedrooms, both variants |                  3 |             3 |     6 |
| Dice Room               |                  5 |             1 |     6 |
| Miniboss Room           |                  1 |             2 |     3 |
| Secret Room             |                352 |            10 |   362 |

One additional Bedroom was clean and two were dirty. The sample shows that all four settings can benefit. The rare counts are too small to predict typical search times. A Secret Room with multiple connections still needs to appear naturally beside spawn.

## How are ties resolved?

An existing match wins. When a swap is needed, TRS checks clean Bedroom, dirty Bedroom, Miniboss Room, Dice Room, Planetarium, Library, Sacrifice Room, Curse Room, Secret Room and Shop in order. It uses the first compatible candidate of a type in the game's room list. The in-game selector test checked all 45 pairs of room types in reverse order and rejected each preferred candidate in a second pass. The room tests also verified 12 real floors with multiple eligible destinations.

## What does a default start cost?

On all 2,000 layouts, the default Treasure-only search matched the original layout without moving a room, starting an extended search or generating a single extra floor. The 2,000 calls took 45 ms in total, with a maximum observed time of 1 ms per call on this machine. Timing excludes generation of the original floor. The stage harness bypassed the seeded-run guard for this test.

## Original Repentance

The installed 1.7.9b.J835 executable passed both Continue checks with a Shop at the former treasure entrance. A direct swap test also walked through both doors after relaunch. The production search now allows this swap when treasure is naturally nearby, the floor is not XL, and none of the selected rooms already match. It leaves natural starts alone when room filters are off.

On a copy of Repentance slot 1, the game exposed 10 room switches and 7 curse switches. The test used MCM to turn off Treasure Rooms, turn on Shops and disable starting curses. On the next New Run, TRS found an uncursed floor and swapped the Shop at 98 with treasure at 83 after two rerolls in 62 ms. Both Continues retained the settings, run seed 1578651885, placement seed 3256057239, open door and Shop spawn seed 3118328644. The other special room types have only been exercised individually on Repentance+.

The two older menu fonts in the English installation rendered the sample Latin and Cyrillic characters. The Russian MCM and HUD test passed. A Japanese test with the same English resources reported zero glyph widths, as did probes for Korean and Chinese. TRS now checks font coverage on older engines before choosing a translation.

## Edition detection

Steam's installed DLC records identify the edition for the test runner. TRS itself does not read Steam files. It checks the Sprite class for `GetAnimation` before loading the Repentance modules. In Repentance, IsaacScript checks the Room class for `DamageGridWithSource` to identify Repentance+. These tests identify API capabilities. They cannot enumerate purchased DLC or determine a patch number.

An isolated Lua test ran the expanded Afterbirth+ branch with 19 sets of simulated conditions, including read-only menu focus, control input, cancellation, save round trips, room and curse matching, unsupported run types and language choices. The test deliberately omits Repentance-only globals. The [Afterbirth+ room list](https://wofsauge.github.io/IsaacDocs/abp/enums/RoomType.html) lacks Planetariums. The [Repentance room list](https://wofsauge.github.io/IsaacDocs/rep/enums/RoomType.html) includes them.

## Live Afterbirth+ tests

Afterbirth+ 1.06.J168 passed the [edition and cancellation tests](integration-tests.md#running-the-game) on a copy of Steam slot 3. Both used the same unmodified TRS bundle. The game ran on the private desktop, then the runner restored the original profile and mod folder state and verified the source saves.

- **Menu and languages.** The API detection agreed with Steam. MCM showed nine room switches, with no Planetarium, and seven curse controls. The master switch toggled in both directions. The game provided no language setting to Lua. In this English installation, the two menu fonts reported zero width for the Japanese and Korean sample characters. TRS stayed in English and hid the unsupported language choices.
- **New Run and Continue.** Turning off Treasure Rooms, turning on Shops and disabling starting curses produced an uncursed Shop in four rerolls (111 ms). The settings persisted. The original match and both Continues had run seed 3330924249, placement seed 4177851910, Shop index 85 and Shop spawn seed 416794982. The door remained closed. Both Continues generated zero additional floors.
- **Extended search.** Afterbirth+ reused a placement seed on distinct first floors. The initial build stopped after 16 attempts. TRS now also checks the native new-level callback before treating a repeated seed as a failed reroll. A live Bedroom search with Darkness active encountered eight consecutive-seed repetitions across 62 rerolls. Keyboard input to the private game stopped it at 2,144 ms. The saved result reported player cancellation and the control cooldown returned to zero.

The live tests used the keyboard. Controller cancellation was covered by simulation. The earlier Shop result above is the natural-search baseline.

## Afterbirth+ room relocation

The prototype checks [Afterbirth+ room descriptors](https://wofsauge.github.io/IsaacDocs/abp/RoomDescriptor.html) directly. A missing or active `SurpriseMiniboss` marker disqualifies a room. The Repentance branch retains its original descriptor flag checks. Both branches move the room configuration, spawn, award and decoration seeds together. Neither branch swaps a visited room, a route to another ordinary room or an incompatible entrance.

A natural match takes precedence. A missed room filter on a qualifying non-XL floor can use the nearby Treasure Room, then an ordinary dead end. The latter also works for Treasure-only starts. TRS does not move rooms in challenges or on Continue. Afterbirth+ keeps its one-key Shop lock. In the test harness the older [TryUnlock function](https://wofsauge.github.io/IsaacDocs/abp/GridEntityDoor.html) takes a single force flag.

### Generated floors

The first two samples of 1,200 floors allowed only a treasure source. Each found 240 additional Shops, and the samples found one and four Secret Rooms respectively. They found no other trades. The following sample added ordinary dead ends. It used 1,200 generated first floors from a different run. Layouts may repeat.

| Room          | Present | Already adjacent | Additional swaps |
| ------------- | ------: | ---------------: | ---------------: |
| Shop          |    1200 |               41 |              346 |
| Treasure      |    1200 |              413 |               22 |
| Sacrifice     |     399 |              247 |                5 |
| Secret        |    1200 |              308 |                3 |
| Curse         |     179 |              113 |                0 |
| Library       |      39 |               24 |                0 |
| Dice          |       6 |                4 |                0 |
| Miniboss      |       5 |                5 |                0 |
| Clean Bedroom |       5 |                3 |                0 |
| Dirty Bedroom |       0 |                0 |                0 |

The test offered all present, nonadjacent choices together on eligible uncursed floors. One trade could win per floor. Counts for an individual filter may be higher. These counts measure opportunities in this sample. They do not establish typical search times. Very few rare rooms were present and distant.

### Continue and traversal

The [relocation suite](integration-tests.md#afterbirth-relocation) exposes the compiled floor check in a private test build. It waits for a real swap even when earlier floors matched naturally. Its floor counts are fixture discovery costs. Each row uses the original New Run, a same-process Continue and a Continue after relaunch. Each Continue must generate zero floors. Snapshots include player resources, both room identities, all three room seeds, map flags and entrance state.

| Room      |   Run seed | Placement seed | Checks after relaunch                                                                  |
| --------- | ---------: | -------------: | -------------------------------------------------------------------------------------- |
| Treasure  | 3417231349 |      449705403 | Open entrance, pickups and a return trip to the displaced ordinary room.               |
| Sacrifice | 3757659101 |     2366644555 | No damage at the door, spikes inside and access to the displaced ordinary room.        |
| Shop      | 2383537431 |      107828610 | The lock cost one key, pickups were present and the treasure room remained accessible. |
| Secret    |  394877970 |      603309627 | The wall stayed hidden and unmarked. One bomb opened it. Both rooms were accessible.   |

### Controlled layouts

Rare targets often start next to Isaac. That means the live search will accept them immediately. To exercise the swap code, the test can first exchange such a target with a distant Treasure Room or Shop from the same floor, then request the target. This checks the game’s own room templates and door handling. It cannot establish how often the swap occurs in a normal run. When the test initially moves the target to the treasure position, the subsequent swap can restore the original layout.

In a separate door sample, all seven controlled targets appeared within 898 floors. The six variants missing from the natural traversal table above also passed both live Continue checks using controlled layouts. The same snapshot and traversal requirements applied. Isaac generated no extra floors on Continue.

| Room          |   Run seed | Placement seed | Checks after relaunch                                                                                              |
| ------------- | ---------: | -------------: | ------------------------------------------------------------------------------------------------------------------ |
| Curse         | 2071365846 |      684281977 | Isaac lost half a heart entering and half a heart leaving.                                                         |
| Library       | 3483676772 |     3982269622 | One key unlocked the door and the room contained pickups.                                                          |
| Miniboss      |  944879643 |     4013706302 | The fight was active on entry.                                                                                     |
| Dice          | 1915541951 |     3279004082 | One chain remained after saving with one key spent. The second key opened the room and the dice floor was present. |
| Clean Bedroom | 1439428371 |      750856379 | The first bomb's damage persisted. A second bomb opened the room and a bed was present.                            |
| Dirty Bedroom |  802266316 |     3711766304 | The boards stayed damaged. A second bomb opened the room and a bed was present.                                    |

All ten cases used a copy of Afterbirth+ slot 3 on a private desktop. The game identified each resume as Continue. All 30 snapshots matched within their respective cases. The test moved Isaac to the distant room's neighbor to check the reverse door. It cleared unrelated enemies as needed and walked through both doors.

The simulated branch also covers all ten variants across the nine switches, rejected layouts, natural-match priority, the curse filter and the no-op on Continue. The simulation checks the Lua logic. Only the live tests exercise Isaac's save format.

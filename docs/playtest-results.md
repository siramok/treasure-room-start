# Treasure Room Start 2.0 in-game test results

Tested on the installed Windows Repentance+ build with a copied save and Mod Config Menu – Impure. The [integration guide](integration-tests.md) explains how to repeat these checks. No Workshop upload was made.

## Win streaks

**Automatic rerolls preserved the win streak. Holding R reset it with or without TRS.** These checks used Repentance+ 1.9.7.22.J527 and a copy of a save. The test moved the player to the Chest and spawned the end chest so Isaac could record a win. It then used copies of that one-win save for each test. The probe read the [current streak counter](https://repentogon.com/enums/EventCounter.html) from the saved files after exiting Isaac. It never set the counter or loaded REPENTOGON.

| Test                                                               | Win streak afterward |
| ------------------------------------------------------------------ | -------------------- |
| Start and save a run without TRS                                   | 1                    |
| Save during a search after 157 rerolls, then relaunch and continue | 1                    |
| Finish a search after 117 rerolls and a Bedroom swap               | 1                    |
| Relaunch, continue that same run and finish it with another win    | 2                    |
| Hold R to restart with TRS enabled                                 | 0                    |
| Hold R to restart without TRS                                      | 0                    |

Both Continue checks kept the run seed and generated no new floors before the player resumed. The older DLCs were not tested with a positive streak.

## Is it still worth letting players cancel?

**Yes, once the prompt is visible.** This build used adaptive search, compatible room swaps and the curse shortcut. Each trial started on a freshly generated first floor and requested no starting curses. The test let the search finish naturally. The stage harness bypassed the manually entered seed guard and used the usual matching and stopping rules.

| Rooms enabled       | Four search times in milliseconds | Rerolls in the same order | Prompt shown |
| ------------------- | --------------------------------- | ------------------------- | -----------: |
| Shop                | 51, 1, 1, 1                       | 2, 0, 0, 0                |          0/4 |
| Planetarium or Shop | 1, 1, 0, 27                       | 0, 0, 0, 1                |          0/4 |
| Planetarium         | 14,658, 6,088, 501, 1,039         | 458, 191, 20, 33          |          2/4 |
| Dice Room           | 2,334, 15,570, 12,273, 71         | 77, 445, 397, 3           |          3/4 |
| Bedroom             | 10,535, 17,814, 2,315, 4,809      | 335, 542, 69, 135         |          4/4 |

Every trial matched. Four samples per choice show that long waits occur, without establishing how often to expect them. The prompt appeared in nine of 12 rare-room trials and none of eight trials with Shops enabled. The 1,039 ms match finished before the next prompt render. A zero records less than one timer tick.

The game still has to create a Planetarium before TRS can relocate it. Bedrooms and Dice Rooms required natural adjacency in this test, which predates the [expanded relocation prototype](relocation-tests.md). Adaptive search controls how much work happens per update. It cannot make a particular floor more likely.

The [1080p Workshop search](screenshots/search.png) and [Result page](screenshots/result.png) show the same new Repentance+ run. TRS found a Planetarium after 59 rerolls in 1,745 ms and moved it beside spawn.

## Local co-op

The [Workshop report](https://steamcommunity.com/sharedfiles/filedetails/comments/2560433301) on October 9 mentions split screen without a setup or reproduction steps. We tested local shared-screen play with two actual characters in a private game. An initial attempt to target an unassigned device exited inside Isaac's add-player command. The repeatable test uses the assigned keyboard for both characters.

- Joining after a Shop match preserved the door, floor and result.
- Joining during a Bedroom search kept both players through 44 more rerolls. A simulated P2 gamepad shot stopped the search. Both characters regained control and the floor stayed stable. The simulation changes P2's device ID at the input read, leaving the mod's input conversion and decision intact.
- With TRS unloaded, holding R on the shared keyboard restarted the run. The game made no per-player restart queries through the Lua input callback. This does not establish whether a separate physical P2 controller can restart. Leave cancellation available to either player until that behavior is verified.

The [Isaac input documentation](https://wofsauge.github.io/IsaacDocs/rep/Input.html) describes the newer Repentance+ device numbering. TRS now converts the first gamepad's device ID of zero to input slot one on affected builds. Keyboard IDs, older builds and REPENTOGON keep their existing mappings. A physical second controller, native join menu, separate split-screen mods and online play remain unverified.

## Display checks

Reviewed the search and all five TRS menu pages at 1024 × 768, 1280 × 800, 1920 × 1080, 2560 × 1080 and 3840 × 1080. These were English captures at the requested client sizes. The previous eight-language pass was at 640 × 360.

The loading artwork now scales to the height. A separate black background fills the sides on wide windows. The counter shares one line with the mod name to clear the native floor banner. At 1280 × 800 the shorter Miniboss label clears MCM's Select hint. The final English captures showed readable controls, menu text and search details. MCM controls the placement of its own decorative borders.

## Read-only menu contrast

Selecting **Result** or **About** with Enter or A now brings the page into focus so Mod Config Menu draws the text at higher contrast. The pages remain read-only.

The Repentance+ language test captured the search and all five menu pages at 1280 × 720 in eight languages, using a language override on an English installation. The test checked focus on both read-only pages in every language. The 1920 × 1080 showcase captured 11 images with the English menu, including the two focused pages. Both tests used a copy of the save and verified restoration afterward.

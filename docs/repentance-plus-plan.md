# Treasure Room Start after the December 2026 update

The 2.0.0 local build uses Quick Start and keeps REPENTOGON out of the dependencies. See the [current controls and settings](../README.md#quick-start). The replayable mode below remains a separate idea.

## 2.0.0 in-game tests

### Relocating existing rooms and requesting curses

Tested on Repentance+ 1.9.7.22 in an isolated game using a copy of save slot 2 with Steam Cloud disabled. The final batch inspected both room descriptors before and after each swap, comparing type, variant, subtype, shape, spawn seed, award seed, decoration seed, flags and shop indices. It checked that a single treasure room remained, the requested room was beside spawn, the entrance had the correct lock state and the curse preference was satisfied.

| Selection                   | Starts | Relocated | Already adjacent | Rerolls       |
| --------------------------- | -----: | --------: | ---------------: | ------------- |
| Shop, no curses             |     13 |        13 |                0 | 0–8, median 1 |
| Planetarium, natural curses |      4 |         3 |                1 | 7–13          |
| Library, Darkness           |      3 |         2 |                1 | 18–180        |

All 20 checks passed. Four shop starts had a curse on the initial floor and ended uncursed. The harness boosted planetarium odds using items during the planetarium tests. These results check behavior, not expected search times. On separate starts with rooms disabled, requesting Darkness or Labyrinth took one reroll each. Labyrinth produced an XL floor.

- The native first-floor shop was open. The relocated shop charged no key. Continue before entry retained the entrance. Continue inside retained the same five items, prices, discount and shop slots.
- A library stayed locked through Continue. It barred entry without a key, consumed one key on entry and retained the same two books and Darkness through a second Continue.
- A planetarium consumed one key. After completely exiting and relaunching Isaac, Continue restored the same pedestal, key count and placement seed. Its door stayed unlocked on return. Visiting the distant neighbor showed a treasure door.
- In the final batch the observer entered the moved treasure room at grid index 44. Continue inside retained item 306, the placement seed and both rooms. No Continue in these tests generated another floor.
- Check additional characters, unusual door effects, other mods and purchases separately. These tests don't establish identical item rolls compared with replaying the unmodified floor. Other special room types still require natural adjacency.

### How often can rooms move?

An isolated Repentance+ stage test generated 2,000 floors on a copied save. The table covers 1,974 distinct non-XL layouts. The probe only inspected rooms. It used the compiled mod's door compatibility and unvisited-room checks, checked both room shapes and shop indices, and required exactly one treasure room. It counted each room type separately as if that were the only selected type. Curse preferences were unrestricted.

| Room           | Already nearby | Additional layouts that fit | Of those, eligible after the treasure placement roll |
| -------------- | -------------: | --------------------------: | ---------------------------------------------------: |
| Shop (control) |             76 |                       1,180 |                                                  936 |
| Curse          |            275 |                         282 |                                                  231 |
| Sacrifice      |            329 |                         222 |                                                  176 |
| Secret         |            350 |                          14 |                                                   10 |
| Dice           |              7 |                           5 |                                                    4 |
| Miniboss       |              3 |                           2 |                                                    2 |
| Clean bedroom  |              1 |                           1 |                                                    0 |
| Dirty bedroom  |              2 |                           1 |                                                    1 |

The table measures compatible layouts. The follow-up tests below checked the mechanics of [curse rooms](https://bindingofisaacrebirth.wiki.gg/wiki/Curse_Room) and [sacrifice rooms](https://bindingofisaacrebirth.wiki.gg/wiki/Sacrifice_Room).

### Curse and sacrifice room tests

An offline copy of slot 2 ran on a separate Windows desktop. The test mod generated first floors in stage test mode and called the compiled relocation function on eligible layouts. It checked the two room descriptors, seeds and starting door after each move. The test moved Isaac through the doors and cleared enemies before testing exits to isolate door damage.

| Curse room test | Native entry / exit cost | Relocated entry / exit cost |
| --------------- | ------------------------ | --------------------------- |
| Walking         | ½ heart / ½ heart        | ½ heart / ½ heart           |
| Flying          | Free / ½ heart           | Free / ½ heart              |
| Flat File       | Free / free              | Free / free                 |

- Both native and relocated sacrifice rooms had a free entrance. Each of the first eight spike hits cost one heart. On the eighth hit both rooms spawned six troll bombs, five frames apart.
- At both former locations, the new treasure room contained an item pedestal. Entering and leaving cost no keys or health.
- When more than one selected room fits, the order is planetarium, library, sacrifice room, curse room, then shop. In 66 generated floors the test found six eligible curse room and shop pairs and six sacrifice room and shop pairs. The shop lost all 12 ties. TRS accepts an existing match without rerolling for a rarer room.

### Saving and continuing after a swap

On Repentance+ 1.9.7.22, a separate game process ran the local 2.0.0 build with an offline copy of save slot 2. The test selected **Continue** from the actual menu, first after quitting to the menu and again after saving, closing Isaac completely and relaunching it. Both checks started in the starting room before visiting the relocated room. Only runs where TRS logged a swap qualified.

| Room      |   Run seed | Placement seed | Room moved | Treasure moved | Same session | After relaunch |
| --------- | ---------: | -------------: | ---------- | -------------- | ------------ | -------------- |
| Curse     | 4096781585 |     3989265352 | 47 → 97    | 97 → 47        | Pass         | Pass           |
| Sacrifice |  400438277 |      889032272 | 72 → 83    | 83 → 72        | Pass         | Pass           |

All four resumes fired `MC_POST_GAME_STARTED` with `continued=true` and zero new level callbacks. For each run, the original and both resumed snapshots matched exactly. The observer compared run and placement seeds, curses, current room, health, keys, door targets and locks, plus the positions, types, variants, subtypes and spawn, award and decoration seeds of treasure, sacrifice and curse rooms.

- After relaunch, Isaac entered the relocated sacrifice room for free. The test added health, used the spikes three times and saved inside the room. Another relaunch restored the same room and health. The third additional hit sent Isaac to an Angel Room and the fifth produced six troll bombs, confirming that sacrifice progress survived.
- A separate relocated curse room on run 2535860007 cost half a heart each way after a full restart. The test cleared enemies before exiting to isolate door damage.
- For repeat tests, keep the test profile together. After the profile changed, restoring only the archived run file produced a checksum error. The door damage test used a new run saved and resumed through the menu.

The subsequent [relocation tests](relocation-tests.md) cover Secret Room walls, a Dice Room after one key, both Bedroom variants after one bomb and a Miniboss fight. They use the complete test profile for both Continues.

### Search controls and results

The 2.0.0 update adds **Enable TRS** under **Settings**. It defaults to on, including for older saves. Turning it off bypasses both floor selection and room swaps. Players can still edit filters. **Last Search** keeps one result for the selected save slot. Continue and skipped runs leave it alone.

In an offline copy of Repentance+ 1.9.7.22, the test loaded a configuration without either new field. It used the actual MCM callbacks and the unmodified Lua bundle. The shop search took one reroll and 28 ms. The menu reported an uncursed floor and a relocation, matching the log. After disabling TRS, a full relaunch and Continue restored the result and kept the switch off. A new run with TRS off generated only its original floor.

Re-enabling TRS restored the filters. Shooting stopped a bedroom search at 68 rerolls. Continue kept that result with no additional floor generation. An instrumented observer measured about three seconds between starting a new game and the first update. The timer and cancellation threshold now exclude that interval. In a follow-up run, TRS reported a bedroom after 66 rerolls in 2,439 ms. Restore Defaults re-enabled TRS and preserved the result.

### Extended search benchmark

The quick search still has a 150 ms budget. For extended searches TRS always tries the first floor in an update, then uses its measured cost to decide whether to try another. Two attempts have a combined target of 48 ms. Three or four must fit within 32 ms. These are estimates because an individual reroll cannot be interrupted. Before each extra attempt TRS checks the game mode, players, starting room, placement seed and menu again. It returns immediately on a match.

The benchmark ran in a separate Windows desktop on Repentance+ 1.9.7.22 with MCM, Steam Cloud off and an offline copy of slot 2. Test-only Lua instrumentation allowed stage test mode and made the room filter accept exactly the 120th reroll. The game generated each floor normally. This controls the number of attempts without relying on identical random layouts. Each build ran eight trials, with 960 level generation events confirmed per build. Timing includes the initial quick search and excludes startup.

| Measure                                                  | One reroll per update |      Adaptive |
| -------------------------------------------------------- | --------------------: | ------------: |
| Mean time for 120 rerolls                                |               4.780 s |       3.793 s |
| Range                                                    |         4.615–4.996 s | 3.748–3.892 s |
| Rerolls per second                                       |                  25.1 |          31.6 |
| Mean of the trials' 95th percentile gaps between renders |               41.5 ms |       62.1 ms |

The final build cut mean waiting time by 20.6% on this machine. A longer gap between renders can make the loading animation less smooth and delay cancellation. In these trials the game ran one or two extended attempts per update. The unit tests cover faster batches and the four-attempt ceiling. A separate test with no allowed match and Darkness selected reached exactly 1,000 rerolls in 31.8 seconds, reported the limit and stopped. Timings will vary with hardware and other mods. These measurements do not predict how many floors it takes to find a particular room.

### Menu and search feedback

The earlier MCM test called **Restore Defaults** once and verified that preferences stayed unchanged. Moving away canceled the pending action. Confirming within four seconds reset the original 22 settings, restored the individual curse controls and saved the defaults across a full game restart.

**Disable Starting Curses** defaults to off. The menu inverts the existing `enableLevelCurses` save field when reading and writing it. A compiled Lua test verified both saved states, the default, the uncursed filter and preservation of the six individual choices.

In a separate sandbox session, Mod Config Menu skipped all six gray curse choices when starting curses were disabled. Blind and Labyrinth remained selected after toggling the switch twice. About displayed the version and GitHub path. The test held a movement key throughout loading. At 1,098 ms the details and release hint appeared. Isaac stayed centered, and a new shoot input after release stopped the search at 52 rerolls. This check used keyboard input.

### Automatic room selection

The current [room choices](../README.md#room-choices-and-random-starts) accept any one enabled room. With none enabled, only the curse filter can trigger a reroll. The first matching floor gets at most one safe swap attempt.

The following in-game results predate the change to keep the first floor when every room is off. The test harness changed the room settings through Mod Config Menu and checked the actual neighbors of the starting room after the search settled. These are observations from a disposable Repentance+ save, with no items added to this first batch.

| Enabled selections      | Observed result                                                                                |
| ----------------------- | ---------------------------------------------------------------------------------------------- |
| No room types           | Treasure stayed nearby on 3 of 12 starts.                                                      |
| Treasure                | All 3 starts accepted adjacent treasure without a reroll.                                      |
| Treasure or Planetarium | All 3 found treasure, after 4, 7 and 7 rerolls.                                                |
| Planetarium             | Two runs reached 1,000 rerolls without a match. The next found a planetarium after 14 rerolls. |

For extra coverage the harness gave the test character Magic 8 Ball, Telescope Lens and Crystal Ball. The reported planetarium chance rose from 1% to 55%. Planetarium-only searches succeeded both with and without nearby treasure. A separate XL test verified that a planetarium alone satisfies the “or” choice. The items and XL override belong only to the test harness.

At 640×360 the loading screen showed the mod name, counter, active conditions and cancel hint. A temporary conflicting curse kept searches on screen long enough to verify the full list and the “or” label.

After the change, a Lua 5.3 test ran the compiled mod against simulated game callbacks. It verified that older settings cannot force two rooms, that either allowed room suffices in challenges, and that a failed swap never rerolls a floor with every room off. Curse-only searches stopped on the first matching floor.

### Earlier build with a Classic Start switch

These checks used a writable copy of the save, Steam Cloud off, Repentance+ 1.9.7.22 and Mod Config Menu Impure 2.6. The results describe individual runs, not average search times.

| Settings                             | Observed result                                                                                                                                                                     |
| ------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Classic Start with only Planetariums | One search reached the 1,000-reroll cap in 42.2 seconds. Another found a planetarium after 118 rerolls.                                                                             |
| Menu-selected New Run                | Verified the animated counter during a long search, movement cancellation at 121 rerolls and a brief starting-room result on an immediate match.                                    |
| Restart input                        | A 240 ms tap did not black out the screen with all mods disabled or with TRS and MCM. Both showed Isaac's fade when holding R. Releasing at 790 ms with TRS restored the same room. |

An earlier menu harness verified that the old switch appeared only on Repentance+. Original Repentance still needs a live check.

## Workshop reports checked in 1.17.0

I reviewed 379 [Workshop comments](https://steamcommunity.com/sharedfiles/filedetails/?id=2560433301) and both discussions. The following results come from the isolated Repentance+ stage test. For search tests only, the test copy admitted the custom stage through the normal seeded-run guard.

| Report                                                                                                                               | Result                                                                                                                                                                                                     |
| ------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Long planetarium searches look frozen                                                                                                | A planetarium-only test matched after 263 reseeds in 9.98 seconds. The built-in loading animation advanced while the game searched. An incompatible curse test stopped after 383 reseeds in 15.01 seconds. |
| [Changing Planetariums crashes the game](https://steamcommunity.com/workshop/filedetails/discussion/2560433301/7073555334572592474/) | The installed Impure menu loaded an old shop-only save and toggled Planetariums on and off successfully. The report used Pure, which still needs separate verification.                                    |
| [Settings missing on Afterbirth+](https://steamcommunity.com/workshop/filedetails/discussion/2560433301/580550959449677920/)         | TRS requires Repentance or Repentance+.                                                                                                                                                                    |
| Forget Me Now or R Key loses items                                                                                                   | Neither triggered a second game-start callback. Both kept the test item and original run seed. The reported loss was not reproduced.                                                                       |
| Seed entry gives different loot                                                                                                      | Rerolling just the floor preserves the displayed code. The README and local Workshop description now explain this limitation.                                                                              |

The final input checks used simulated keyboard and controller values. Physical controller navigation and the final loading-screen placement are still unverified. The rest of this document records the original investigation and design options.

**Keep the existing Workshop listing and IsaacScript. Ship a vanilla-compatible update.** The useful promise is still “pick the rooms and curses you want to start with.” Every room category in TRS appeared next to spawn alongside treasure in the test. Players can already try this by turning off Treasure Rooms and Planetariums and turning on Shops.

The [December 24 patch](https://store.steampowered.com/news/app/250900/view/476982216526661853) guarantees adjacent treasure on ordinary first floors and exempts XL. [TRS accepts any enabled room](../src/classes/features/StartNewRun.ts#L157-L179). Turning a room off removes it from the list of matches. It has never vetoed a floor containing that room. This distinction explains why the old default of treasure **or** planetarium usually passes immediately.

## Two ways to play

- **Quick start.** Keep the current floor if it fits. Otherwise reroll it briefly, with a way to cancel longer searches. Directly requesting a curse can save time. The displayed seed may no longer reproduce the start.
- **Replayable start.** Prototype searching fresh, complete runs until one naturally meets both conditions. Leave its layout and curses untouched. Test this first with [vanilla restart](https://isaacscript.github.io/isaacscript-common/functions/run/#restart), checking streaks, unlocks and character resources. Compare manual seed entry on the same build and save with TRS disabled. [Entering a seed usually disables achievements](https://bindingofisaacrebirth.wiki.gg/wiki/Seeds).

In an isolated test, `DSG4 SANX` kept its displayed code when a reroll moved the treasure room from below spawn to above. Regenerating the floor from the code put it back below. Across five codes, regenerating within a running game reproduced room positions and types but changed the boss room variant each time. This was a floor test. The regular menu did not respond to simulated input, so full manual replay remains unverified.

Optional REPENTOGON support would add [starting a run with a chosen seed from the menu](https://repentogon.com/Isaac.html#startnewgame). Its [level generator](https://repentogon.com/LevelGenerator.html) is available through callbacks during generation. I found no documented way to preview arbitrary seeds in bulk. A small list of previously verified seeds could speed up rare searches at the cost of variety. Recheck each match for the player's build and unlocks.

## What the game actually generated

Tested December 29 on Repentance+ **1.9.7.22.J527**, [Steam build 27665785](https://steamdb.info/patchnotes/27665785/). A temporary Lua probe ran in the game's [stage test](https://wofsauge.github.io/IsaacDocs/rep/faq/LaunchOptions.html) with `--set-stage=1 --set-stage-type=0`, Normal difficulty, a fresh local profile, Steam Cloud off and other mod scripts disabled. Persistent game data was read-only. The probe called `reseed` inside `MC_POST_GAME_STARTED` and inspected the four grid neighbors of `GetStartingRoomIndex()` after each call.

**2,000 distinct dungeon placement seeds** produced 1,962 non-XL and 38 natural XL floors. Treasure was adjacent on 1,962 of 1,962 non-XL floors and 5 of 38 XL floors. Each row counts floors with at least one matching neighbor. Several rows may describe the same floor.

| Neighbor alongside treasure | Non-XL floors | Share of 1,962 |
| --------------------------- | ------------: | -------------: |
| Sacrifice room              |           351 |          17.9% |
| Secret room                 |           334 |          17.0% |
| Curse room                  |           237 |          12.1% |
| Shop                        |            86 |           4.4% |
| Library                     |            25 |           1.3% |
| Dice room                   |            10 |          0.51% |
| Either bedroom              |             8 |          0.41% |
| Planetarium                 |             6 |          0.31% |
| Miniboss room               |             3 |          0.15% |

The first 1,000 reseeds took **22.36 seconds**. All 2,000 took 45.30 seconds and triggered 2,000 new-level callbacks. The displayed run seed stayed the same. These are repeated floor generations in one custom test run. Unlocks, difficulty, other mods and ordinary new runs can change the results. Treat the counts as evidence of feasibility and the timings as a warning about blocking gameplay.

In separate trials, returning a mask from [`MC_POST_CURSE_EVAL`](https://wofsauge.github.io/IsaacDocs/rep/enums/ModCallbacks.html#mc_post_curse_eval) produced 150/150 XL floors, 12/12 Blind floors and 12/12 uncursed floors. Only 25 of the 150 XL floors had adjacent treasure. This makes it practical to request XL, then search for a room on an actual XL layout.

## Recommended release sequence

### 1. Preserve settings and fix the filters

Keep the current defaults and optional menu. Check the actual layout on both DLC versions. A floor qualifies when any selected room and any selected curse match. Ignore an unrestricted category.

- Represent curse preferences as unrestricted, none, or any selected curse. With every room off and starting curses disabled, [the early return](../src/classes/features/StartNewRun.ts#L98-L107) left Curse of the Blind active in my test. Only skip the search when both filters are unrestricted.
- Check the original floor and every reseed, including [the final one currently left unchecked](../src/classes/features/StartNewRun.ts#L181-L192). Derive neighbors from the [start index](https://wofsauge.github.io/IsaacDocs/rep/Level.html#getstartingroomindex). Keep grid adjacency for hidden secret rooms.
- Add tests for each curse preference with zero, one and multiple room choices. Include XL without adjacent treasure, a final-attempt match and an impossible match.

### 2. Control the wait

Check the initial start for free. Quick Start allows about 150 ms of blocking work. Extended searches yield between attempts and stop on cancellation, an unchanged floor, a conflicting forced curse or 1,000 reseeds. There is no elapsed-time cap on extended searches.

Leave curses unrestricted by default. For explicit preferences, arm the curse callback only during a TRS-requested reroll. Clear it on every exit. Preserve unrelated curse bits, choose among allowed curses deterministically and verify the result. Black Candle can skip the callback and other mods can override it. Stop cleanly on conflicts. Apply XL during generation so the layout matches the curse.

### 3. Upgrade the build separately

[IsaacScript](https://github.com/IsaacScript/isaacscript) remains maintained. The [common library](https://www.npmjs.com/package/isaacscript-common) shipped 87.10.3 on October 8. I built the source in isolated directories with the repo's core versions and with CLI 6.0.14, definitions 43.0.8, common 87.10.3, tsconfig 7.1.0, TypeScript 6.0.2 and TypeScriptToLua 1.37.6. Both bundles loaded.

- Set [`luaBundle`](../tsconfig.json#L16) to `main.lua` with the new config. The old value emitted `mod/mod/main.lua`. Check for `mod/main.lua` in CI.
- Refresh the lockfile, migrate [ESLint to flat config](https://isaacscript.github.io/main/change-log/) and run clean build and lint checks.
- Use one version number. The package says 1.16.0 and metadata says 1.14. Correct the duplicated Beyond/menu link and test [the menu listed on Steam](https://steamcommunity.com/sharedfiles/filedetails/?id=3701683951).

### 4. Verify and release

The stage test sets `IsCustomRun()`. The guard skipped it as intended. An instrumented copy exercised the filters directly and found a shop with no curses after eight reseeds. Still verify ordinary fresh starts, holding R, streaks, victory laps, XL, old settings, Beyond and other mods on both DLC versions. Confirm no changes to continues, seeded runs, dailies, Greed or online sessions.

#### Modes and challenges

Compare [the filters](../src/challenges.ts) with `resources-dlc3/challenges.xml` after game updates. The XML describes excluded rooms, excluded curse bits and forced curse bits. TRS keeps a local copy of the restrictions because the vanilla API does not expose those fields. A mod can change the rules without changing the challenge ID. The search limits still apply.

The following tests ran on Repentance+ 1.9.7.22 with a disposable save and Steam Cloud off. Start at the regular menu. The `--set-stage` shortcut kept returning challenge ID zero in the test harness. Verify the requested ID against both `Game().Challenge` and `Isaac.GetChallenge()`. Log the first floor check, each actual reseed, direct curse changes and the placement seed before and after. A skipped search must leave the floor and curses alone and schedule no later attempts.

- Normal and Hard each rerolled once to meet a deliberately mismatched curse request. Menu-selected Greed skipped it. Four temporary custom challenges with IDs 46–49 also skipped it across Normal, Hard, Greed and Greedier.
- The default search checked 11 of 45 built-in challenges and skipped 34. High Brow skipped treasure-only, planetarium-only and treasure-plus-shop requests. It searched for a shop when alternatives were allowed. A curse-only XL request succeeded.
- Pitch Black skipped shops, Labyrinth and Lost. All 161 sampled floors kept Darkness and Unknown, including 6 with Blind and 7 with Maze. Cursed! and Ultra Hard also preserved their mandatory curses. Rejecting every curse outside a challenge's mandatory set would discard valid combinations.
- SPEED! stopped after the quick search. Backasswards, Red Redemption and challenges with the menu option turned off skipped all attempts. Separate Lua tests covered unknown difficulty values, Victory Laps and mode changes during an active search.

#### Eden tokens and Continue

Repentance+ 1.9.7.22 passed the following checks on a writable copy of a save with Steam Cloud off. The test build logged the run seed, dungeon placement seed, frame and TRS callbacks. The read-only stage test cannot measure token spending.

| Start                         | TRS search                        | Tokens before starting | Tokens after saving |
| ----------------------------- | --------------------------------- | ---------------------: | ------------------: |
| Eden from character select    | 293 reseeds until timeout         |                      9 |                   8 |
| Tainted Eden via `restart 30` | Quit mid-search after 289 reseeds |                      8 |                   8 |

The console restart did not charge the menu entry fee, so the Tainted Eden test measures only the cost of rerolling. Every reseed changed the dungeon placement seed. For each character, Continue loaded the same run seed, placement seed and saved frame in the same session and after a full relaunch. TRS never checked or rerolled the resumed floor.

To repeat these checks, search only for a planetarium, save in the starting room and resume twice. Exit Isaac completely before the second Continue. Compare the placement seed as well as the displayed seed. On original Repentance, keep testing that either Eden blocks reseeds, including late co-op joins, until token behavior is verified on that version.

Archive the current build for subscribers before updating [the same listing](https://steamcommunity.com/sharedfiles/filedetails/?id=2560433301). [Steam distinguishes author rollback and version support](https://partner.steamgames.com/doc/features/workshop/itemversioning). Verify subscriber access before advertising Change Notes as a way back.

## Room placement and Continue

A read-only vanilla experiment moved treasure away from spawn on one non-XL floor. Of 99 non-XL floors inspected, 11 had a candidate under the test's conservative criteria. The test looked for an unvisited, distant 1×1 ordinary dead end with compatible doors. It swapped the two room configurations using writable descriptors from `Level:GetRoomByIdx`. The starting door still pointed to treasure until the test called `SetRoomTypes`. Visiting both rooms confirmed one distant treasure room with a pedestal and an ordinary room at the old location.

The earlier swap experiment retried until a destination was available. In the current build a missing destination never costs an otherwise qualifying non-treasure match. The placement seed still determines whether to try moving treasure. XL floors retain their layout.

In a 120-floor probe, 117 floors were non-XL. Sixteen had a compatible pair, 96 needed a retry and five had a narrow treasure room. Treating narrow rooms as successful moves biased the odds, so the earlier prototype retried those too. On the next 20 live starts, all 16 move decisions produced a distant treasure room, three kept treasure nearby and one XL start kept its layout. This checks the decisions on a small sample. The one-in-five rate is a design estimate.

On a writable save copy with Steam Cloud disabled, quit to the menu in the starting room, Continue, quit the game completely and Continue again. Compare the run seed, placement seed, doors, room types, variants, spawn seeds and flags. No search should start on Continue.

| Run seed   | Placement seed | Original → new treasure index | Result                                                                                                                                                             |
| ---------- | -------------- | ----------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 3367552467 | 1308200236     | 83 → 98                       | Both resumes preserved all 17 rooms. Visiting 83 showed an ordinary room, and 98 had a pedestal.                                                                   |
| 2675715395 | 1119738469     | 85 → 95                       | Three reseeds before the swap. Both resumes preserved all 14 rooms. Walking through the right door after relaunch entered the expected ordinary combat room at 85. |

The engine saved the changed descriptors itself. TRS does no repair work on Continue. Another full relaunch resumed inside the ordinary room at 85 with treasure still at 95. Mod Config Menu v2.6 saved both toggle values. Switching Classic Start off during a run left the moved room in place on Continue, and the next new run retained adjacent treasure. In the custom challenge test, the registered name resolved to ID 46 and allowed a swap. ID 47 stayed untouched. Test other room-changing mods separately.

## Older versions

The bundle checks for the same Sprite method as IsaacScript before loading Repentance modules. The [Afterbirth+ branch](../src/afterbirth.ts) uses the [native game-start callback](https://wofsauge.github.io/IsaacDocs/abp/enums/ModCallbacks.html#mc_post_game_started), a bounded quick search and optional extended searches. It supports room relocation from nearby treasure or an ordinary dead end. The compiled branch passed 19 simulated test groups covering matching, skipped modes, curses, swaps, both search limits, menu focus and Continue.

The [live test results](relocation-tests.md) cover Repentance+ 1.9.7.22, original Repentance 1.7.9b.J835 and Afterbirth+ 1.06.J168. Use the [isolated integration runner](integration-tests.md) to repeat the edition checks on a copy of a save.

## Limits

The original layout probabilities remain unknown. Ordinary reseeding alone cannot remove the nearby treasure guarantee. I found no documented vanilla switch, and [the vanilla level-generator callback is inactive](https://wofsauge.github.io/IsaacDocs/rep/enums/ModCallbacks.html#mc_level_generator). [REPENTOGON's room replacement hook](https://repentogon.com/enums/ModCallbacks.html#mc_pre_level_place_room) has shape and door constraints.

If a future build lacks a required capability, skip the affected feature and log one actionable message. [Detecting Repentance+](https://isaacscript.github.io/isaacscript-common/functions/utils/#isrepentanceplus) alone cannot distinguish this patch. Reserve a legacy-only release for an actual loss of compatibility.

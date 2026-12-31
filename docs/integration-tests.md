# Testing TRS in Isaac

<!-- cspell:ignore LOCALAPPDATA -->

The test suite in [tests/integration](../tests/integration) runs the real Windows game. Use it before a release or after changing callbacks, save handling, room swaps, search timing or translations.

## Before running

- Install the [project dependencies](../README.md#how-to-compile), Python 3.11 or later on PATH, and the 64-bit .NET Framework compiler supplied with Windows.
- Use Steam with [Mod Config Menu – Impure](https://steamcommunity.com/sharedfiles/filedetails/?id=3701683951) installed. Pick a save from the installed edition that can run mods and start a standard run. The default is Repentance+ slot **2**.
- Close Isaac, let Steam finish syncing and pause any tool that launches Isaac or syncs the development mod. Keep Isaac closed throughout the tests. The game still uses Steam, so use a separate Steam account if account isolation matters.
- Allow space for a private copy of the game resources, a profile backup, game files and logs. The runner caches resources across runs.

From the repository root, these checks do not launch the game or move your profile.

```sh
pnpm test
pnpm test:integration:unit
pnpm test:integration --check
```

CI runs the TypeScript tests and the Python tests against temporary fixtures. The preflight and real game runs stay local.

If discovery fails, pass `--game PATH` for the installation, `--steam PATH` for the Steam root, `--mcm PATH` for the menu mod directory or `--save FILE` for a persistence file from the selected edition. Use `--slot 1` or `--slot 3` for another Steam slot. With an explicit file, the runner verifies the contents of its entire parent directory. Use a dedicated save folder.

## Running the game

Run the edition check after Steam has finished installing that edition. The runner checks the manifest and packed resources before launch. It then compares the actual Sprite and Room APIs with the expected edition in the game. It never changes your installed DLC. Use the usual Repentance+ installation for the default suites.

```sh
pnpm test:integration --edition plus --suite edition --slot 2
pnpm test:integration --edition rep --suite edition --slot 1
pnpm test:integration --edition abp --suite edition --slot 3
pnpm test:integration --edition abp --suite abp-search --slot 3
pnpm test:integration --edition abp --suite entrances --slot 3
pnpm test:integration --edition abp --suite relocation --slot 3 --room treasure sacrifice shop secret
pnpm test:integration --edition abp --suite abp-fixtures --slot 3
pnpm test:integration --edition abp --suite relocation --slot 3 --room curse library --controlled
```

The `smoke` suite starts with **Show Search Progress** enabled in an old save and checks that **Show Search Text** starts off while other settings carry over. It enables the option through MCM, verifies it after relaunch, cancels a visible search, then checks that Restore Defaults turns the option off again. The `languages` suite checks both modes. Tests that need a visible cancellation hint opt in explicitly.

The `edition` suite uses the unmodified build. It changes settings through MCM, starts another run, checks for an uncursed Shop, then verifies the settings and floor through both Continues. If Steam moved MCM, supply its directory with `--mcm`. For Afterbirth+ the runner also backs up and temporarily sets aside the separate Documents mod folder. A profile or mod folder that was absent before the test is absent again afterward. The recovery command reads the active edition from the backup record. Do not change DLC or run Isaac until the runner reports successful restoration.

The `abp-search` suite starts with a Bedroom and Darkness selected on a copy of the save. It waits for the search to continue beyond the first 150 ms, posts a key to the verified private window and checks the saved result, curse and return of control. It retries up to five starts if a search finishes too soon. The test records consecutive repeated placement seeds, whose frequency varies by run. The simulated Afterbirth+ tests also cover repeated seeds deterministically, both with and without a new level callback.

### Afterbirth+ relocation

The `edition` test confirms swaps start off, opts in through MCM and checks that a locked Shop replaced another room and that the saved result records the swap. It retries natural matches. The following tests expose the compiled floor check in the private test copy.

- `entrances` samples 1,200 generated floors. It counts natural matches and offers all distant choices on each eligible floor, so at most one trade counts per floor. Repeated layouts can occur.
- `relocation` defaults to Treasure Rooms, Shops and Secret Rooms on Afterbirth+. Use `--room` to select specific targets. Each swap must transfer both room identities and seeds, survive the two menu Continues and allow entry into both rooms. An ordinary dead end can serve as the source here. Rare layouts may not appear before the test timeout.
- `abp-fixtures` checks rarer doors. For a controlled setup, the test exchanges an existing nearby target with a distant Treasure Room or Shop on the same floor. It then invokes the regular floor check. Read `CHECK unverified` for templates missing from the sample. This suite does not exercise Continue.
- `--controlled` permits the same setup in targeted Continue tests. Look for `CHECK controlled setup` to distinguish a prepared layout from a naturally eligible one. Neither the released bundle nor the frequency sample contains this setup.

For comparing older builds, `--snapshot` accepts a completed, verified integration run ID and uses its matching compiled file. `--trace-menu` logs pause state and the test's private navigation inputs.

### Standard Repentance+ suites

```sh
pnpm test:integration --suite smoke
pnpm test:integration --suite languages --language jp
pnpm test:integration --suite languages --screenshots
pnpm test:integration --suite benchmark --trials 4
pnpm test:integration
```

The last command runs all suites and can take several minutes. The runner rebuilds `mod/main.lua` once, snapshots it, makes a separate game directory and starts Isaac on a private Windows desktop. Only MCM and the test mod should be active. The host checks the private desktop, executable, process and game window before posting menu keys directly to that window. It never switches desktops or sends global input. The tests still use CPU, GPU and disk.

**Isaac uses a fixed Documents path.** The runner copies and hashes your profile, temporarily renames the original next to it, then places a marked test profile in its place. Each suite starts with fresh copies of the selected save in all three offline slots, Steam Cloud off in the test options, muted sound and no controller rumble. Continue cases retain their test profile across launches. The runner restores the original and verifies the profile and source save directory against their initial SHA-256 hashes. Wait for **Verified original profile and source saves** and check the exit code.

| Suite       | What passes                                                                                                                                                                                                    |
| ----------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `smoke`     | An older configuration loads. Turning TRS off leaves the next floor alone. A movement command stops a visible search. Settings and Last Search survive Continue. Restoring defaults preserves the last result. |
| `curse`     | A real Curse Room trades places with treasure. Same-session and fresh-process Continue preserve the seed, layout, doors and player. The player walks through the relocated door and takes the expected damage. |
| `sacrifice` | The same Continue checks apply. Save inside the room after three hits, relaunch and check the eighth sacrifice payout.                                                                                         |
| `mechanics` | Check 45 pairs of room types, 12 generated layouts with competing destinations, and Curse Room entry and exit with normal movement, flight and Flat File.                                                      |
| `benchmark` | Count real floors, time the search and test the 1,000-reroll limit with a selected curse.                                                                                                                      |
| `languages` | Check translated MCM pages, result fields, English fallback, sample glyph widths and a search HUD render for each language.                                                                                    |

The menu suites use a byte-for-byte copy of the build. The stage suites (`mechanics`, `benchmark` and `languages`) instrument only a disposable copy. [The hooks](../tests/integration/run.py) require unique matches in the generated code. If an upgrade changes those functions, inspect the new bundle and update the corresponding hook.

## Testing room relocation

Run these separately from the default suites. Finding a compatible clean or dirty Bedroom can take thousands of floors, and each case launches the game at least twice.

```sh
pnpm test:integration --suite entrances
pnpm test:integration --suite relocation
pnpm test:integration --suite relocation --room dice clean dirty miniboss secret
pnpm test:integration --suite relocation --room planetarium library shop treasure curse sacrifice
```

The `entrances` stage test compares native and relocated doors on 2,000 distinct uncursed first floors. It records the variants, animations and map flags for the first example of each kind it encounters. It counts each natural match before trying to relocate a different room. A floor contributes at most one additional match. Missing rare types are reported as zero. Use the targeted tests below to check individual rooms.

The `relocation` suite uses a new run from the actual menu. The Curse and Sacrifice cases above use the regular search. For the other cases, the harness calls the compiled swap on generated first floors with a single target. This isolates relocation from search timing and lets each Bedroom variant be tested separately. The `treasure` case moves the guaranteed Treasure Room to an ordinary dead end, as TRS can do with Use Original Treasure Odds enabled. The default search accepts an existing treasure entrance.

The harness rejects a naturally adjacent room as evidence of a move. It checks the exchanged rooms and their seeds, saves in the start room, selects Continue, saves again, closes the game and selects Continue in a new process. The runner checks for three matching snapshots, two native Continue callbacks and distinct process IDs. A timeout finding a rare fixture is inconclusive. Rerun that case with `--room`.

For Dice Rooms, the test spends one key before saving. For both Bedrooms, it detonates one test bomb. It checks the partial lock on both resumes and opens the door after relaunch. The Secret Room must remain hidden until bombed. The Miniboss Room must contain an uncleared fight. Test code clears enemies and moves the player to the distant neighbor to check the relocated treasure entrance. It never uses these shortcuts to cross a door under test. See [the relocation results](relocation-tests.md) for coverage and limitations.

## Reviewing the interface

Run `pnpm test:integration --suite languages --screenshots` to capture all eight languages or add `--language jp` for Japanese alone. Open the printed `screenshots/index.html` path. The gallery embeds the original PNGs and works offline. It contains no logs, save data or external links.

The language tests supply `en`, `es`, `de`, `ru`, `jp`, `kr`, `zh` or `fr` where TRS reads Isaac's language. They measure the space between tabs and check help text wrapping. The room selection rule must appear once on the Rooms tab. Room rows must show only their individual hints, with no text for Curse Rooms, Sacrifice Rooms or Miniboss. Screenshot mode adds a cursor selection function to the disposable MCM copy, then renders the static search text and five menu pages with sample data. The Curses page deliberately shows saved options grayed out. MCM's own controls stay in its language. The default size is 640 × 360. This does not exercise the native language picker or every possible selection.

Capture uses the verified private window's client area and physical pixel dimensions. The host never captures the desktop or activates the window. A blank frame, duplicate page, cropped frame or unsupported capture method fails the opt-in check. The runner checks that each MCM page takes focus, including the read-only Result and About pages. Without a focusable heading, MCM dims the entire page. Review the screenshots for missing characters, clipping, line collisions and readable hints before publishing.

### Screen sizes and Workshop images

Append `--size WIDTHxHEIGHT` to test a different window size. The runner changes the disposable window settings and checks the dimensions of each PNG. Keep the original game closed throughout the run. Useful sizes are 1024x768, 1280x800, 1920x1080, 2560x1080 and 3840x1080. The game may draw at different internal scales, so check the actual client image as well as the logged `VIEW` dimensions.

```sh
pnpm test:integration --suite languages --language en --screenshots --size 2560x1080
pnpm test:integration --suite showcase --size 1920x1080
```

The optional `showcase` suite uses the release bundle, a normal new run and a save with Planetariums unlocked. It requests a Planetarium and no curses. It checks the real door and reroll count and captures the search, starting room and five MCM pages. If a match is too fast to see the search it tries another new run, up to five starts.

After capturing that run, the test uses MCM to show four more examples for the next run. It selects Shops and Libraries, selects Darkness and Labyrinth, disables starting curses while retaining those choices, then highlights the master switch. The runner checks all eleven PNGs for duplicate frames and correct dimensions. Review the captures before using them with the [Workshop draft](workshop-description.txt). Publishing is manual.

### Local co-op and cancellation

These additional tests run separately from the default suite.

```sh
pnpm test:integration --suite coop --size 1920x1080
pnpm test:integration --suite restart
pnpm test:integration --suite availability --slot 1
pnpm test:integration --suite availability --slot 2
pnpm test:integration --suite relocation --room shop --xl
pnpm test:integration --suite relocation --room dice --xl --diagnostics
pnpm test:integration --suite relocation --room secret curse sacrifice --xl
pnpm test:integration --suite dice-xl
pnpm test:integration --suite filters --slot 1
pnpm test:integration --suite filters --slot 2
pnpm test:integration --suite restart-trs
pnpm test:integration --suite restart-progress
pnpm test:integration --suite classic
pnpm test:integration --suite classic --xl --slot 2
pnpm test:integration --suite Darkness
pnpm test:integration --suite Lost
pnpm test:integration --suite Unknown
pnpm test:integration --suite Maze
pnpm test:integration --suite latency --trials 4
```

- `coop` uses Isaac's [addplayer command](https://isaacguru.com/commands/isaac_repentance) with an assigned device. A nonexistent device can crash Isaac. It checks a second character joining after a Shop match and during a Bedroom search. The second case substitutes a gamepad device ID at the input read for player two and supplies a shot on input slot 1. It checks floor changes, cancellation, persistence of both players and whether both players regain control. This is shared-screen coverage. It cannot validate physical controller pairing, a split-screen mod or online play.
- `restart` leaves TRS unloaded and probes native restart queries for each character and for global input. The private window also receives a held R. If Isaac never asks the per-player callback, a failed synthetic restart says nothing about which physical controller may restart.
- `availability` checks Planetarium availability against Telescope Lens, requests Labyrinth with a room filter, then checks that Blind survives both kinds of Continue. Try it on saves at different stages of progression. The suite accepts an actual XL match or the reported fallback on a normal floor.
- `dice-xl` checks a real new start with only Dice and Labyrinth selected. It compares the original descriptor with the final door. A natural match, fallback or exhausted search is separate from relocation evidence.
- `filters` starts with only Planetariums selected, then tests mixed curses, an XL veto by another callback and disabled curses with retained preferences. The test callback runs at early priority and blocks curses on both the original floor and the reseed. On saves that skip first-floor curse generation, expect the XL fallback instead of a veto.
- `restart-trs` posts a short R press and then a hold to the verified private window with TRS loaded. It checks seed changes and samples the fade out, black screen and fade in. `restart-progress` enables the text through MCM and cancels with a movement key. A quick match can finish before these checks. Inspect the private frames under `screenshots` and the trace before retrying.
- `classic` first compares treasure alone against treasure or a Shop on the same 80 ordinary Repentance+ floors. It checks that the odds setting never moves the only requested room, that a mixed search can swap in a Shop and that failed swaps keep a valid treasure entrance. It then checks 80 more distinct non-XL Repentance+ starting layouts with **Allow Room Swaps** and **Use Original Treasure Odds** enabled and other rooms off. It compares the initial placement roll with the final door, reroll count and curse for unrestricted, disabled and Blind-only settings. Three additional starts check that a natural Shop wins even on a move roll. With swaps disabled, the suite checks that all room choices off leaves the floor untouched, treasure alone keeps a usable door, either treasure or a Shop qualifies when both are on, and a Shop request can reroll. Only the seeded stage guard is bypassed.
- `classic --xl` requests Labyrinth alone for 100 distinct starts. It checks the original odds roll, then repeats the search with Treasure Rooms selected. Each treasure-only match must have a usable door and preserve both XL treasures. With Shops and Treasure Rooms both selected, either door must qualify immediately. If no natural Shop-only example has appeared, the harness also prepares Shop-only entrances on disposable layouts after the untouched-floor checks and reports these separately.
- The four named curse suites check the result and floor through both Continues. Compare the three private frames for lighting, minimap or health changes. Check the generated curse before TRS applied the filter. For Maze, look for an actual redirected transition in each phase. Running out of unvisited targets is inconclusive.
- On Repentance, `--diagnostics` logs the first two examples of each relocation guard and cumulative counts. A pair can fail several guards. The near mask check uses the distant template at the start door and the far check uses the Treasure Room template at the distant position. The controlled two-door check in `mechanics` uses synthetic descriptors and does not count as a live swap.
- `relocation --xl` requests two-treasure XL layouts during test setup and checks the untouched Treasure Room across both Continues. Use a save where Isaac evaluates curses. The Shop case passed both Continues. Treat `--room dice --xl` as exploratory. It can time out without finding a safe swap, even with two extra keys during layout selection. The test takes the keys back before testing the door. The mod never changes the player's key count.
- `latency` measures real matches for five room selections with starting curses disabled. In the disposable stage harness only, it allows the seeded test stage and starts each trial on a fresh floor. It leaves the matching rules and cap alone. Inspect the `SAMPLE` records for elapsed milliseconds and whether the cancellation prompt appeared.

## Interruption and recovery

Press Ctrl+C once and let the runner close the private process and restore the profile. If the runner or computer stops abruptly, keep Isaac closed. After confirming that no Isaac process is running, use

```sh
pnpm test:integration --recover
```

Recovery checks the active run ID, original hashes and marker on the temporary profile. If any check fails, keep the directories intact and inspect the reported paths. An unexpected profile will never be moved automatically. If the original profile is restored but source saves changed, compare the source directory with `before.json` before starting Isaac. The runner leaves the source files alone.

The runner prints a directory under `%LOCALAPPDATA%\TRS-Integration`. Each run keeps its own `report.json`, per-launch traces, backup, build and local game files. Test profiles stay on the Documents drive when it differs from the cache drive. Treat the directory as private. Share only redacted diagnostics. A successful report lists the requested cases, has no failure and records `restored: true`. Do not discard any recovery material while `active.json` exists.

## Reading the benchmark

Each measured trial uses the same stopping rule of 120 rerolls. The test replaces the room acceptance decision and checks the game actually generated 120 floors. The final 1,000-reroll limit test runs separately. Compare mean elapsed time and the 95th percentile gap between renders. A shorter total search can still feel worse if the gap gets longer.

Use `--suite benchmark --baseline PATH` with a trusted earlier compiled bundle using the same test hooks. Compare on the same machine under similar load. The earlier build runs first, so repeat close results. Timings are observations and do not determine whether the suite passes.

[The room predicate](../src/quickStart.ts) uses TypeScript's `some` and `ReadonlySet.has`. Its Lua output calls `__TS__ArraySome`, creates a callback and uses a set method. [The comparison](../tests/integration/timing.lua) uses an indexed loop and lookup table, alternates the order of the two implementations and checks they accept the same number of inputs.

In one local run, 200,000 checks took 61 ms generated and 23 ms handwritten. That saves about 0.19 microseconds per check. At one check per floor the difference over 120 rerolls is about **0.023 ms**. Across four trials, **11,498 of 11,512 ms** of measured active work was inside `reseed`, including synchronous callbacks. Waiting between updates also contributes to elapsed time. The game's millisecond timer limits precision, and the command timer cannot separate engine work from nested mod callbacks.

The multilingual build reproduced the same 38 ms difference over 200,000 checks (62 ms versus 24 ms). It averaged 4,323.5 ms per 120 rerolls. The command took 11,770 of 11,789 active milliseconds across the four trials.

There is a separate startup question. The multilingual bundle was 3,456,046 bytes. Modules from `isaacscript-common` alone occupied about 2.47 MB. Bundled code has a loading cost even when a feature goes unused, but byte count cannot tell us how long loading takes. The reroll timings exclude initial bundle loading.

Keep IsaacScript for now. The tiny absolute saving on this predicate gives little reason to rewrite TRS. TypeScript catches translation rows with missing columns and checks the game API calls and settings types while editing. If a future profile points to a costly callback, measure that callback separately, try a direct TypeScript loop and repeat the same comparison.

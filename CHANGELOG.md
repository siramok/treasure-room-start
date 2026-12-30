# Changelog

## 2.0.1

- Rerolls now happen behind Isaac's loading screen by default. Moving or shooting won't interrupt the search.
- Added **Show Search Progress** under **TR Start → Settings** in Mod Config Menu. Turn it on to bring back the reroll counter and the option to stop a search by moving or shooting.

## 2.0.0

Repentance+ now puts a Treasure Room beside most first-floor starts. TRS can still find a different room, combine a room choice with a curse preference, or bring back some of the variation in older starts.

### Upgrading from 1.16

- **Check your saved choices in TR Start.** Upgrading keeps existing preferences. New installations start with Treasure Rooms on and natural curses. To start over, select **Settings → Restore Defaults** twice within four seconds.
- **To get the game's usual starts, turn off Enable TRS.** You can still edit the menu. Turning off all room types instead keeps curse filtering active and lets TRS move nearby treasure on Repentance+.
- **Continue keeps the existing floor.** Manually entering the displayed seed starts a separate run and may recreate the original layout.

### Starting a run

- A floor can match any one enabled room and any one selected curse. TRS can exchange compatible, unvisited dead ends on the same floor before rerolling. It keeps room positions on XL floors.
- TRS can request a selected curse during generation. **Disable Starting Curses** keeps individual choices saved and grays them out. Mandatory challenge curses take precedence.
- Quick matches finish silently. Longer searches show the goal, reroll count and a cancellation hint. Once it appears, move or shoot to keep the current floor. **Keep Searching** allows up to 1,000 rerolls.
- **Result** shows the outcome, room, curse, relocation, rerolls and elapsed time. Select **Result** or **About** to read the page at higher contrast.

### Compatibility

- TRS skips Greed, Greedier, Victory Laps and manually seeded runs.
- Repentance+ supports Eden and Tainted Eden. Original Repentance skips rerolls when either is present. Experimental Afterbirth+ support includes nine room choices and skips Eden, co-op and custom challenges.
- Challenges respect room restrictions and forced curses. [Custom challenge authors can opt in](README.md#for-custom-challenge-authors) on Repentance and Repentance+.
- Menus and search messages support eight languages with English fallback. Available languages depend on the game's fonts and language support.

See the [setup guide](README.md#quick-start) and [room relocation tests](docs/relocation-tests.md).

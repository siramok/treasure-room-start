# Changelog

## 2.0.3

- Room swaps are off by default, including after an update. TRS rerolls the first floor without moving rooms. To allow swaps for faster searches, turn on **TR Start → Settings → Allow Room Swaps**.
- On Repentance+, selecting only **Treasure Rooms** makes TRS check for a usable treasure door, even on XL floors. Select several room types and any one of them counts.
- Added **Use Original Treasure Odds** to Repentance+. It requires **Allow Room Swaps**. With all room types off, it targets treasure next door on 1 in 3 Normal runs and 1 in 6 Hard runs. It has no effect when Treasure Rooms is your only choice.
- Removed **Keep Searching**. Searches now continue automatically for up to 1,000 rerolls, even if you previously turned the setting off. The timer keeps running in SPEED!
- Room swaps now preserve the ordinary room leading to a Super Secret Room and avoid placing Curse or Secret Rooms beside potential entrances to Ultra Secret Rooms.
- Fixed an Afterbirth+ error that could interrupt long searches.
- The **Rooms** tab explains how multiple selections work. Individual rooms now show tips about key costs, hidden entrances and other details.

## 2.0.2

### Restarts and search text

- Holding R keeps Isaac's usual fade. If the search needs more time, the screen stays black until the new room fades in. TRS no longer plays a loading animation.
- **Show Search Text** replaces **Show Search Progress** under **TR Start → Settings**. It starts off for everyone, including players who used the old setting. Turn it on to see the reroll count, search choices and cancellation prompt.
- Once the prompt appears, move or shoot to keep the current floor. With the text off, movement and shooting won't cancel a search. You can still check **Result** afterward.

### Starting rooms

- With every room choice off on Repentance+, each run has a **1/4 chance** of targeting a Treasure Room next door. This also applies when you select only curses. TRS keeps the same roll and qualifying curse through layout retries. On XL, it looks for a natural match and leaves both Treasure Rooms in place.
- With Treasure Rooms off and another room selected, TRS tries to move treasure away on three out of four placement rolls. If your selected room is already next door, you keep it even when there's no safe swap.
- On Repentance and Repentance+, an XL start can now trade a nearby Treasure Room for a compatible room you requested. TRS checks both treasure entrances if needed and leaves the other Treasure Room alone.
- In Normal and Hard mode on Repentance and Repentance+, locked Planetariums are grayed out in Mod Config Menu. TRS skips them during searches and remembers your preference for when you unlock them.

### Starting curses

- On regular Repentance and Repentance+ runs, TRS can apply a selected non-XL curse to an uncursed floor once the room matches. If several curses are enabled and TRS needs to pick one, it uses the run seed and keeps that choice across retries.
- TRS requests Curse of the Labyrinth during floor generation. If Isaac skips curse generation, TRS tries another selected curse. If Labyrinth was your only choice, TRS keeps looking for your room on a normal floor and shows **XL unavailable** in **Result**. Your saved choices stay intact.
- If TRS sees another mod block the XL request during curse generation, **Result** shows **Curse blocked** and the search stops.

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

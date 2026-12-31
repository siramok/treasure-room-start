# Treasure Room Start settings

[Quick start](../README.md#quick-start) · [Rooms](#room-choices-and-random-starts) · [Curses](#starting-curses) · [Challenges](#challenges) · [Troubleshooting](#troubleshooting)

Open [Mod Config Menu – Impure](https://steamcommunity.com/sharedfiles/filedetails/?id=3701683951) during a run and choose **TR Start**. Your changes apply to the next new run or restart.

## Controls

| Action    | Keyboard               | Controller            |
| --------- | ---------------------- | --------------------- |
| Open menu | L                      | Click the right stick |
| Navigate  | Arrow keys or WASD     | Either stick          |
| Select    | Enter, Space or E      | A                     |
| Back      | Escape, Backspace or Q | B                     |

Select **Result** or **About** with Enter or A to bring the page into focus. Both are read-only. **About** shows the version and GitHub address.

### Last search

**TR Start → Result** shows the last search for this save slot, including the matched room, starting curse, whether TRS moved a room, rerolls and elapsed time. It also shows when a search was stopped or hit a limit. Continue, disabled runs and skipped modes leave the last result in place.

[![The Result page shows an uncursed Planetarium start after 59 rerolls and a room swap](screenshots/result.png)](screenshots/result.png)

### Settings

- **Enable TRS** turns all start changes on or off. When off, you can still edit the other settings. TRS keeps your preferences and last result.
- **Allow Room Swaps** starts off. TRS rerolls for your chosen rooms and curses while keeping every layout intact. Rare combinations may take longer or reach the search limit. Turn this on to let TRS exchange two compatible, unvisited rooms. TRS remembers your choice for this save slot. Restore Defaults turns it off.
- **Use Original Treasure Odds** appears only on Repentance+, with or without REPENTOGON. Enable **Allow Room Swaps** to use [the older odds](#room-choices-and-random-starts). The setting has no effect if your only room choice is **Treasure Rooms**.
- **Show Search Text** replaces **Show Search Progress**. It starts off even if the old option was on. Turn it on once to show the search details and enable cancellation. TRS remembers your choice.
- **Challenges** lets TRS check [compatible challenges](#challenges). Turn it off to leave all challenge starts alone.

**Enable TRS** and **Challenges** are on by default.

## How the search works

On a new run, TRS checks the original floor before rerolling within that same run. Some builds of Repentance+ already place treasure beside every ordinary start. Earlier builds, including the one used by REPENTOGON 1.1.3a, can start without it. TRS checks for the door in both cases.

Hold **R** until the screen fades to black, then release it. Holding the key through the search can start another run. If TRS needs more time, the screen stays black until the new room fades in. Rare room and curse combinations can take several seconds. TRS adds no loading animation on restarts or new runs from the menu.

By default, moving or shooting won't stop the search. Opening Mod Config Menu pauses a hidden search until you close the menu. TRS keeps the outcome in **Result**, including when a search reaches its limit.

With **Show Search Text** on, the room and curse choices, reroll count and cancellation hint appear after a second of active searching. The game intro doesn't count toward that second. **Move or shoot once the hint appears to keep the current floor.** Release any held direction first. Any joined player can stop a search in local co-op. Opening Mod Config Menu also stops the search with this setting on.

The search continues automatically after the first 150 ms, even if you turned off **Keep Searching** in a previous version. TRS checks up to four floors per update, depending on how long each reroll takes. It keeps the first match. If none of the 1,000 rerolls match, you start on the last floor and **Result** shows **Reroll limit reached**. The game timer runs during the search.

TRS searches only on Normal and Hard, including compatible challenges. It skips Greed, Greedier, unknown difficulties, Victory Laps and manually seeded runs. A mod that uses an ordinary Normal or Hard run without a challenge ID can look identical to the base game.

**Eden and Tainted Eden** can search in Repentance+. Starting a run still costs the usual token. TRS rerolls the floor within that run and never edits your token balance. In the original Repentance, TRS skips rerolls when either Eden is present, including in co-op, because of [past reports of extra token costs](https://steamcommunity.com/sharedfiles/filedetails/changelog/2560433301?p=2).

## Room choices and random starts

Highlight the **Rooms** tab in **TR Start** to see how multiple selections work. Select a room to see any tips about its entrance or unlock requirements. TRS looks for **any enabled room and any selected curse** on the same floor. Turning a room off means it doesn't count as a match. It can still appear beside you.

**Treasure Rooms** includes both regular and double Treasure Rooms. The number of items inside doesn't affect the search. The toggle works the same way on Afterbirth+, Repentance and Repentance+.

| Enabled room types              | What qualifies                                                                                 |
| ------------------------------- | ---------------------------------------------------------------------------------------------- |
| None                            | Only your curse settings apply, unless you opt into the original treasure odds on Repentance+. |
| Treasure Rooms                  | A Treasure Room next door. On XL, one of the two is enough.                                    |
| Planetariums                    | A planetarium nearby, with or without treasure.                                                |
| Treasure Rooms and Planetariums | Either a Treasure Room or a Planetarium next door. Both can appear together.                   |

Most Repentance+ runs already start next to a Treasure Room. With only **Treasure Rooms** enabled, TRS checks for a usable door, even on XL floors. If the door is missing, it rerolls. A selected curse must also match.

If you want a Planetarium every time TRS finds a match, leave only **Planetariums** on. With **Treasure Rooms** also enabled, a treasure door alone can end the search. Turning off **Treasure Rooms** leaves treasure placement to the game by default.

To bring back the older odds on Repentance+, open **TR Start → Settings** and turn on **Allow Room Swaps**, then **Use Original Treasure Odds**. With all room types off, TRS rolls once per run. It targets treasure next door **1/3 of the time on Normal** and **1/6 of the time on Hard**, including when you select only curses. These targets approximate the original Repentance rates observed on 4,000 layouts per difficulty (34.05% and 16.83%).

You can leave this setting on when you select only **Treasure Rooms**. TRS still looks for a usable treasure door, even on XL or when you also select curses. Turning off **Allow Room Swaps** suspends the odds setting and keeps your saved preference. Some Repentance+ builds put treasure next door on every ordinary floor, so rerolling alone could exhaust the search limit.

With all room choices off, TRS can move treasure away on an ordinary floor by swapping two compatible, unvisited dead ends. On XL, TRS leaves both Treasure Rooms in place and rerolls for a natural layout that matches the roll. It keeps the same target and qualifying curse across retries.

With other room types selected, the odds guide swaps on ordinary floors. Your room choices still take priority. For example, if you select Treasure Rooms and Shops, TRS can trade a treasure door for a Shop. If no safe swap is possible, the Treasure Room still counts. If you select only Shops, a treasure door alone never counts.

With swaps enabled, if none of your choices are nearby, TRS can [swap treasure with any other room type](relocation-tests.md) in the menu. Both rooms must already exist, fit the doors at both locations and be unvisited, single-tile dead ends. TRS skips positions touching Super Secret or Ultra Secret Rooms. It also avoids moving a Curse or Secret Room next to a potential red room entrance to an Ultra Secret Room. Secret Rooms have an extra restriction. Both positions must touch exactly one ordinary room and no other rooms, so the swap cannot remove a shortcut between rooms.

If several swaps fit, TRS tries Bedrooms, Miniboss Rooms, Dice Rooms, Planetariums, Libraries, Sacrifice Rooms, Curse Rooms, Secret Rooms and Shops in that order. This only breaks ties on the same floor. A natural match still wins. If the floor doesn't qualify, the usual search continues. TRS never creates a missing room. Special rooms stay in place in challenges.

On Repentance and Repentance+, **Planetariums** is grayed out when the shared [Telescope Lens unlock](https://bindingofisaacrebirth.wiki.gg/wiki/Telescope_Lens) is unavailable in Normal or Hard mode. TRS keeps your preference and skips that room type until it's available.

On Repentance and Repentance+, TRS keeps the game's natural starting layout when it matches. If swaps are enabled and no requested room is next door, TRS can trade a nearby Treasure Room for a compatible room elsewhere. Without nearby treasure it falls back to the normal search.

On Afterbirth+, a natural match also wins. With swaps enabled, TRS first tries to trade a nearby Treasure Room for one of your choices. It can also use an ordinary dead end beside the start, even to bring treasure closer. Shops still cost one key and Secret Rooms stay hidden. With all room types off, only the curse filter can cause a reroll. **TR Start → Result** tells you whether a room moved. See the [Afterbirth+ test results](relocation-tests.md#afterbirth-room-relocation) for coverage.

On original Repentance and Afterbirth+, disabling all room filters leaves room placement to Isaac.

## Starting curses

Leave all individual curses off to use the game's usual odds, or select one or more to accept any of them. Turn **Disable Starting Curses** on to request an uncursed first floor. This grays out the individual choices and saves them for when you turn the switch back off. Existing saves keep their previous behavior.

If the original floor already qualifies, TRS keeps its natural curse. When TRS needs to apply a curse, it uses the run seed to pick one of the allowed choices. It keeps that choice across rerolls unless Labyrinth is unavailable.

On ordinary Repentance and Repentance+ runs, TRS can add a selected curse to an uncursed floor once your room choice matches. If the original floor already fits, this can save a reroll.

For an XL start, leave **Disable Starting Curses** off and select only **Curse of the Labyrinth**. The game needs to generate both halves of the floor together. TRS requests Labyrinth during generation and checks the rooms on the resulting XL floor. With swaps enabled on Repentance and Repentance+, it can swap a compatible room with a Treasure Room beside spawn while leaving the second Treasure Room alone.

If the game skips curse generation during a reroll on a regular Repentance or Repentance+ run, TRS tries another selected curse. If Labyrinth was the only choice, TRS keeps looking for your rooms on a normal floor and shows **XL unavailable** under **Result**. Challenge restrictions and effects that explicitly override a curse still take precedence.

## Continue and seeds

**Continue keeps your current floor**, even if you quit in the starting room, change your settings or restart the game. If you quit during a search, TRS won't resume it. New settings apply to the next new run.

Typing the displayed seed starts a separate run. Neither rerolls nor room swaps change the displayed seed, so entering it later may give you the original layout.

## Challenges

TRS uses [a list of restrictions](../src/challenges.ts) based on the game's [challenge definitions](https://wofsauge.github.io/IsaacDocs/rep/xml/challenges.html). It checks your settings before searching and leaves them unchanged for the next run.

- If a challenge bans treasure rooms, it also rules out [planetariums](https://bindingofisaacrebirth.wiki.gg/wiki/Planetarium). Select shops as an alternative and TRS can still search for a shop. Pitch Black bans shops instead.
- If a challenge rules out every enabled room, TRS keeps the original floor. On original Repentance and Afterbirth+, turn off every room to search only for curses.
- Pitch Black, Cursed! and Ultra Hard keep their mandatory curses. TRS skips a request for no curses in these challenges. Pitch Black also rules out Labyrinth and Lost.
- In SPEED!, the timer runs during the search. Turn off **Challenges** if you want to skip the search. TRS skips Backasswards, Red Redemption and unrecognized challenges because their starting layouts can follow different rules.

Allowed rooms can still be rare or locked on your save. The usual search limits apply.

For custom challenges, see [how to opt in](../README.md#for-custom-challenge-authors).

## Edition and language support

**Afterbirth+ support is experimental.** It has its own saved settings and shares the room and curse filters, search limits, cancellation controls and last result. It offers nine room choices. Planetariums first appear in Repentance. Afterbirth+ skips Eden, multiplayer and custom challenges. [Rebirth and Afterbirth lack the Lua mod loader](https://wofsauge.github.io/IsaacDocs/rep/faq/BasicInformation.html).

On Repentance and Repentance+, TRS uses the game's language setting. Menus, search progress and the last result support English, French, German, Japanese, Korean, Russian, Simplified Chinese and Spanish. The original fonts can depend on which language pack is loaded. When Afterbirth+ cannot report its language, TRS offers a manual choice if its fonts support an additional language. Missing translations and unsupported fonts fall back to English. The category stays **TR Start** in every language. Changing languages preserves your settings and last result.

## Troubleshooting

- **The mod seems to do nothing.** Check that **Settings → Enable TRS** is on. TRS accepts the original floor if it already matches. For an obvious test, enable only Shops and start a new run. If you leave **Treasure Rooms** on as well, either room counts. On Repentance+, that often means accepting the first floor.
- **A search takes too long.** Planetariums must be unlocked. Only 13 of 1,962 non-XL floors in [one sample](repentance-plus-plan.md) contained a planetarium, and just six had one near spawn. Even 1,000 rerolls can miss. Select more room types or turn on **Allow Room Swaps** for a faster search. Enable **Show Search Text** if you want to stop searches manually.
- **An old setup behaves unexpectedly.** Select **TR Start → Settings → Restore Defaults** twice within four seconds to reset all preferences, including any grayed-out curse choices. Move off the row to cancel. Defaults apply to the next new run.

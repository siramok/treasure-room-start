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
- **Keep Searching** allows the search to continue after the first 150 ms of work. Turn it off for a quick attempt. A floor already loading can take longer.
- **Show Search Text** replaces **Show Search Progress**. It starts off even if the old option was on. Turn it on once to show the search details and enable cancellation. TRS remembers your choice.
- **Challenges** lets TRS check [compatible challenges](#challenges). Turn it off to leave all challenge starts alone.

**Enable TRS**, **Keep Searching** and **Challenges** are on by default.

## How the search works

On a new run, TRS checks the original floor before rerolling within that same run. Repentance+ already guarantees nearby treasure on ordinary first floors. XL floors remain an exception.

When you hold **R**, Isaac fades out as usual. If TRS needs more time to search, the screen stays black until the new room fades in. Rare room and curse combinations can take several seconds. TRS adds no loading animation on restarts or new runs from the menu.

By default, moving or shooting won't stop the search. Opening Mod Config Menu pauses a hidden search until you close the menu. TRS keeps the outcome in **Result**, including when a search reaches its limit.

With **Show Search Text** on, the room and curse choices, reroll count and cancellation hint appear after a second of active searching. The game intro doesn't count toward that second. **Move or shoot once the hint appears to keep the current floor.** Release any held direction first. Any joined player can stop a search in local co-op. Opening Mod Config Menu also stops the search with this setting on.

Extended searches stop after 1,000 rerolls. TRS measures the cost of each reroll and can try up to four floors per update. Slow floors get an update to themselves. The first qualifying floor still wins. The game timer advances during the search.

TRS searches only on Normal and Hard, including compatible challenges. It skips Greed, Greedier, unknown difficulties, Victory Laps and manually seeded runs. A mod that uses an ordinary Normal or Hard run without a challenge ID can look identical to the base game.

**Eden and Tainted Eden** can search in Repentance+. Starting a run still costs the usual token. TRS rerolls the floor within that run and never edits your token balance. In the original Repentance, TRS skips rerolls when either Eden is present, including in co-op, because of [past reports of extra token costs](https://steamcommunity.com/sharedfiles/filedetails/changelog/2560433301?p=2).

## Room choices and random starts

Choose room types in **TR Start → Rooms**. TRS looks for **any enabled room and any selected curse** on the same floor. Turning a room off means it doesn't count as a match. It can still appear beside you.

The **Treasure Rooms** setting includes both regular and double Treasure Rooms. The number of items inside doesn't affect the search.

| Enabled room types              | What qualifies                                                                  |
| ------------------------------- | ------------------------------------------------------------------------------- |
| None                            | Use your curse preferences. Repentance+ also rolls for Treasure Room placement. |
| Treasure Rooms                  | Treasure nearby.                                                                |
| Planetariums                    | A planetarium nearby, with or without treasure.                                 |
| Treasure Rooms and Planetariums | Either room nearby.                                                             |

On Repentance+, selecting only Treasure Rooms requests treasure nearby. With all room choices off, TRS rolls once per run for a 25% chance of treasure next door and a 75% chance of no treasure next door. Each run is independent, so four starts can have more or fewer than one nearby Treasure Room.

On an ordinary floor, TRS can move treasure away with a safe swap between unvisited dead ends. On XL, TRS keeps both Treasure Rooms where Isaac placed them and looks for a natural layout with an accessible treasure entrance nearby or neither treasure nearby, depending on the roll. It keeps the target and qualifying curse across retries. The usual time and reroll limits apply.

With Treasure Rooms off and other room choices enabled, TRS tries to move treasure on three out of four placement rolls. If a selected room is already next to you, TRS keeps that match even if treasure has nowhere to move.

If none of your choices are nearby, TRS can [swap treasure with any other room type](relocation-tests.md) in the menu. Both rooms must already exist, fit the doors at both locations and be unvisited, single-tile dead ends. Secret Rooms have an extra restriction. Both positions must touch exactly one ordinary room and no other rooms, so the swap cannot remove a shortcut between rooms.

If several swaps fit, TRS tries Bedrooms, Miniboss Rooms, Dice Rooms, Planetariums, Libraries, Sacrifice Rooms, Curse Rooms, Secret Rooms and Shops in that order. This only breaks ties on the same floor. A natural match still wins. If the floor doesn't qualify, the usual search continues. TRS never creates a missing room. Special rooms stay in place in challenges.

On Repentance and Repentance+, **Planetariums** is grayed out when the shared [Telescope Lens unlock](https://bindingofisaacrebirth.wiki.gg/wiki/Telescope_Lens) is unavailable in Normal or Hard mode. TRS keeps your preference and skips that room type until it's available.

On original Repentance, TRS keeps the game's natural starting layout when it matches. If the requested room is missing from the starting doors, TRS can trade a nearby Treasure Room for a compatible room elsewhere. Without nearby treasure it falls back to the normal search.

On Afterbirth+, a natural match also wins. TRS first tries to trade a nearby Treasure Room for one of your choices. It can also use an ordinary dead end beside the start, even to bring treasure closer. Shops still cost one key and Secret Rooms stay hidden. With all room types off, only the curse filter can cause a reroll. **TR Start → Result** tells you whether a room moved. See the [Afterbirth+ test results](relocation-tests.md#afterbirth-room-relocation) for coverage.

On original Repentance and Afterbirth+, disabling all room filters leaves room placement to Isaac.

## Starting curses

Leave all individual curses off to let Isaac decide, or select one or more to accept any of them. Turn **Disable Starting Curses** on to request an uncursed first floor. This grays out the individual choices and saves them for when you turn the switch back off. Existing saves keep their previous behavior.

If the original floor already qualifies, TRS keeps its natural curse. When TRS needs to apply a curse, it uses the run seed to pick one of the allowed choices. It keeps that choice across rerolls unless Labyrinth is unavailable.

On ordinary Repentance and Repentance+ runs, TRS can add a selected curse to an uncursed floor once your room choice matches. If the original floor already fits, this can save a reroll.

For an XL start, leave **Disable Starting Curses** off and select only **Curse of the Labyrinth**. Isaac needs to generate both halves of the floor together. TRS requests Labyrinth during generation and checks the rooms on the resulting XL floor. On Repentance and Repentance+, it can swap a compatible room with a Treasure Room beside spawn while leaving the second Treasure Room alone.

If Isaac skips curse generation during a reroll on a regular Repentance or Repentance+ run, TRS tries another selected curse. If Labyrinth was the only choice, TRS keeps looking for your rooms on a normal floor and shows **XL unavailable** under **Result**. Challenge restrictions and effects that explicitly override a curse still take precedence.

## Continue and seeds

**Continue keeps your current floor**, even if you quit in the starting room, change your settings or restart the game. If you quit during a search, TRS won't resume it. New settings apply to the next new run.

Typing the displayed seed starts a separate run. Neither rerolls nor room swaps change the displayed seed, so entering it later may give you the original layout.

## Challenges

TRS uses [a list of restrictions](../src/challenges.ts) based on the game's [challenge definitions](https://wofsauge.github.io/IsaacDocs/rep/xml/challenges.html). It checks your settings before searching and leaves them unchanged for the next run.

- If a challenge bans treasure rooms, it also rules out [planetariums](https://bindingofisaacrebirth.wiki.gg/wiki/Planetarium). Select shops as an alternative and TRS can still search for a shop. Pitch Black bans shops instead.
- If a challenge rules out every enabled room, TRS keeps the original floor. Turn off every room to search only for curses.
- Pitch Black, Cursed! and Ultra Hard keep their mandatory curses. TRS skips a request for no curses in these challenges. Pitch Black also rules out Labyrinth and Lost.
- SPEED! uses only the initial quick search to save time. TRS skips Backasswards, Red Redemption and unrecognized challenges because their starting layouts can follow different rules.

Allowed rooms can still be rare or locked on your save. The usual search limits apply.

For custom challenges, see [how to opt in](../README.md#for-custom-challenge-authors).

## Edition and language support

**Afterbirth+ support is experimental.** It has its own saved settings and shares the room and curse filters, search limits, cancellation controls and last result. It offers nine room choices. Planetariums first appear in Repentance. Afterbirth+ skips Eden, multiplayer and custom challenges. [Rebirth and Afterbirth lack the Lua mod loader](https://wofsauge.github.io/IsaacDocs/rep/faq/BasicInformation.html).

On Repentance and Repentance+, TRS follows Isaac's language setting. Menus, search progress and the last result support English, French, German, Japanese, Korean, Russian, Simplified Chinese and Spanish. The original fonts can depend on which language pack is loaded. When Afterbirth+ cannot report its language, TRS offers a manual choice if its fonts support an additional language. Missing translations and unsupported fonts fall back to English. The category stays **TR Start** in every language. Changing languages preserves your settings and last result.

## Troubleshooting

- **The mod seems to do nothing.** Check that **Settings → Enable TRS** is on. TRS accepts the original floor if it already matches. For an obvious test, enable only Shops and start a new run. If Treasure Rooms is also on, nearby treasure can satisfy the search by itself.
- **A search takes too long.** Planetariums must be unlocked. Only 13 of 1,962 non-XL floors in [one sample](repentance-plus-plan.md) contained a planetarium, and just six had one near spawn. Even 1,000 rerolls can miss. Select more room types or turn off **Keep Searching** for a quick attempt. Enable **Show Search Text** if you want to stop searches manually.
- **An old setup behaves unexpectedly.** Select **TR Start → Settings → Restore Defaults** twice within four seconds to reset all preferences, including any grayed-out curse choices. Move off the row to cancel. Defaults apply to the next new run.

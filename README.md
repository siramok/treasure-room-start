# Treasure Room Start

[![Steam Workshop subscribers](https://img.shields.io/steam/subscriptions/2560433301?style=flat-square&logo=steam&logoColor=white&label=Subscribers&labelColor=182938&color=3e88ab)](https://steamcommunity.com/sharedfiles/filedetails/?id=2560433301)
[![Steam Workshop favorites](https://img.shields.io/steam/favorites/2560433301?style=flat-square&label=Favorites&labelColor=182938&color=bf8238)](https://steamcommunity.com/sharedfiles/filedetails/?id=2560433301)
[![Steam Workshop views](https://img.shields.io/steam/views/2560433301?style=flat-square&label=Views&labelColor=182938&color=69679d)](https://steamcommunity.com/sharedfiles/filedetails/?id=2560433301)

Treasure Room Start is a mod for [_The Binding of Isaac: Repentance_](https://store.steampowered.com/app/1426300/The_Binding_of_Isaac_Repentance/) and _Repentance+_, written in [TypeScript](https://www.typescriptlang.org/) using the [IsaacScript](https://isaacscript.github.io/) framework. It lets you choose which rooms you start next to and which curses you start with.

## Features

- Start next to a room of your choice (Treasure Room, Planetarium, Library, Shop, etc.).
- Pick a starting curse, or disable curses on the first floor.
- By default, TRS rerolls the floor without moving rooms. For faster searches, turn on **TR Start → Settings → Allow Room Swaps**.
- Automatic rerolls preserve your win streak. Holding **R** to restart a run still resets it.
- Now supports French, German, Japanese, Korean, Russian, Simplified Chinese and Spanish in addition to English.

## Quick start

You can play by subscribing to [Treasure Room Start on the Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2560433301). REPENTOGON isn't required. Support for Afterbirth+ is experimental.

I recommend subscribing to [Mod Config Menu - Impure](https://steamcommunity.com/sharedfiles/filedetails/?id=3701683951) to configure this mod. During a run, press **L** (or click the **right stick**) and select **TR Start**. Your settings apply to new runs and restarts with **R**. TRS skips continued runs and Victory Laps.

### Room choices and random starts

By default, TRS looks for a Treasure Room next door and leaves curses to the game. If you enable only **Treasure Rooms**, TRS looks for a treasure door even on XL floors. If you enable several room types, **any one of them counts**. For a Planetarium start, turn off **Treasure Rooms** and leave only **Planetariums** on.

For example, to start on an XL floor next to either a Shop or a Library, enable just those two room types and select **Curse of the Labyrinth**.

| Start you want         | What to select                                                                    |
| ---------------------- | --------------------------------------------------------------------------------- |
| Planetarium nearby     | Unlock Planetariums, then make **Planetariums** your only room choice.            |
| Shop nearby, no curse  | Select only **Shops** and turn on **Disable Starting Curses**.                    |
| XL floor               | Select only **Curse of the Labyrinth** and leave **Disable Starting Curses** off. |
| Original treasure odds | On Repentance+, enable **Allow Room Swaps** and **Use Original Treasure Odds**.   |
| Standard start         | Turn off **Enable TRS**. TRS keeps your preferences.                              |

**Use Original Treasure Odds** appears only on Repentance+ and requires **Allow Room Swaps**. It has no effect when **Treasure Rooms** is your only room choice, even on XL. With all room choices off, it targets treasure next door on **1/3 of Normal runs** and **1/6 of Hard runs**. With several rooms selected, any of them can still count as a match.

To filter by curses alone, clear all room choices and leave **Use Original Treasure Odds** off. A Treasure Room can still appear next door, especially on Repentance+.

| Planetarium selected in Rooms                                                                                         | Search for a curse-free Planetarium start                                                                                            |
| --------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| [![Rooms menu with Planetariums on and other room types off](docs/screenshots/rooms.png)](docs/screenshots/rooms.png) | [![Search screen showing the room and curse preferences and reroll count](docs/screenshots/search.png)](docs/screenshots/search.png) |

Hold **R** to restart as usual. If the search needs more time, the screen stays black until the new room fades in. TRS adds no loading animation.

Turn on **Settings → Show Search Text** to see the reroll count and cancellation prompt. This starts off even if you used **Show Search Progress** in 2.0.1. Once the prompt appears, move or shoot to keep the current floor. You can always check **Result** afterward.

[Settings guide](docs/settings.md) · [Troubleshooting](docs/settings.md#troubleshooting) · [Changelog](CHANGELOG.md)

## For custom challenge authors

If you've made a custom challenge for Repentance or Repentance+, you can enable Treasure Room Start for it by adding the following to your mod's Lua initialization code. Replace `My Challenge` with the exact name of your challenge from `challenges.xml`.

```lua
TreasureRoomStartChallenges = TreasureRoomStartChallenges or {}
TreasureRoomStartChallenges["My Challenge"] = true
```

The two mods can load in either order. Players who don't have Treasure Room Start installed can still play your challenge.

Only enable this if your challenge can handle rerolls and room swaps and has no special room or curse restrictions. Players can still turn off **Challenges** in **TR Start**.

## How to compile

If you'd like to build the mod yourself, install [Node.js](https://nodejs.org/en/download/) 24 or later and the version of pnpm listed in [package.json](package.json). Download or clone this repository, open a terminal in the project directory and run the following commands.

```sh
pnpm install --frozen-lockfile
pnpm test
pnpm lint
pnpm build
```

`pnpm build` writes `mod/main.lua`. If you'd like to test your changes in Isaac, run `pnpm start` and leave the terminal open. IsaacScript will watch for changes, recompile the mod and copy it to Isaac's mods folder. Make sure you only have one copy of Treasure Room Start enabled.

[Integration tests](docs/integration-tests.md) · [Build status](https://github.com/siramok/treasure-room-start/actions/workflows/ci.yml)

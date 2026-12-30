# Isaac updates and first-floor starts

Reviewed December 29, 2026 for ordinary, unseeded Normal and Hard starts on PC. **Keep the current room choices.** Planetarium is the only room type added since Afterbirth+ with a confirmed ordinary starting neighbor, and [TRS already supports it](../src/modConfigMenu.ts). The biggest change for players is where Isaac puts treasure.

## What changed for new runs

- **2021, Repentance.** [1.7.4](https://steamcommunity.com/games/250900/announcements/detail/5586130823840728053) restored mods in May. [1.7.5](https://steamcommunity.com/games/250900/announcements/detail/3087775317090158627) added over 200 layouts in November and allowed treasure rooms in Seeing Double. Keep [challenge exceptions](../src/challenges.ts) tied to the game's [room and curse filters](https://wofsauge.github.io/IsaacDocs/rep/xml/challenges.html). An old ban list can reject valid starts.
- **2022, Repentance.** [1.7.9](https://steamcommunity.com/games/250900/announcements/detail/3409815046669797019) added more layouts, restricted Ultra Secret Room placement near Curse Rooms and warned about resuming older maps. The newest entry in the installed `changelog.txt` is 1.7.9b on December 7. Its relevant entries are lines 184, 199, 546, 612 and 815–816.
- **2024, Repentance+.** The [November launch FAQ](https://store.steampowered.com/news/app/250900/view/7119722540407193807) required disabling mods and restarting for online play. [1.9.7.6](https://steamcommunity.com/games/250900/announcements/detail/4470480602670303858) moved the mods folder back into the game directory. Use the later folder guidance. Treat local co-op and online play separately.
- **2025, Repentance+.** [September's 1.9.7.13](https://steamcommunity.com/games/250900/announcements/detail/521976260528701585) introduced sacrifice spikes as a way to pay for Devil Room deals. Those layouts still belong to Devil Rooms. The Sacrifice Room filter should keep matching type 13.
- **2026, Repentance+.** [December 24's patch](https://steamcommunity.com/games/250900/announcements/detail/476982216526661854) guarantees adjacent first-floor treasure except on XL. In the [project's 1.9.7.22.J527 test](repentance-plus-plan.md#what-the-game-actually-generated), treasure bordered spawn on 1,962 of 1,962 non-XL floors and 5 of 38 XL floors. These were repeated stage generations on one profile. When Treasure is one of several choices, it can satisfy the room filter by itself. The curse filter still applies. Use Shops alone to test room search, then Labyrinth with Treasure to exercise XL generation.

## Which room types can qualify?

TRS [checks the four neighboring cells](../src/classes/features/StartNewRun.ts), including hidden rooms. Comparing the [Afterbirth+](https://wofsauge.github.io/IsaacDocs/abp/enums/RoomType.html) and [Repentance / Repentance+](https://wofsauge.github.io/IsaacDocs/rep/enums/RoomType.html) lists with the installed `resources/scripts/enums.lua` lines 1649–1660 gives seven additions.

| Added in    | ID and room                        | First-floor relevance                                                                                                                                                                                                                 |
| ----------- | ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Repentance  | 24 Planetarium                     | [Requires an unlock](https://bindingofisaacrebirth.wiki.gg/wiki/Planetarium). The 1% base chance applies to the whole floor. Six of the 1,962 non-XL test floors had one beside spawn.                                                |
| Repentance  | 25–26 Teleporter entrance and exit | Unused Mausoleum destinations.                                                                                                                                                                                                        |
| Repentance  | 27 Secret Exit                     | Alternate route transition with a [special grid index](https://wofsauge.github.io/IsaacDocs/rep/enums/GridRooms.html) of −10.                                                                                                         |
| Repentance  | 28 Blue Room                       | Blue Key detour at index −16.                                                                                                                                                                                                         |
| Repentance  | 29 Ultra Secret Room               | Normally [separated by a red room](https://bindingofisaacrebirth.wiki.gg/wiki/Secret_Room#Ultra_Secret_Rooms). A Red Key room also has its own [descriptor flag](https://wofsauge.github.io/IsaacDocs/rep/enums/RoomDescriptor.html). |
| Repentance+ | 30 Death match                     | Online end-of-run event at index −19. Lil Portal has index −20 and no separate room type.                                                                                                                                             |

## What the floor sample rules out

The [2,000-floor test](repentance-plus-plan.md#what-the-game-actually-generated) recorded both the full room list and the four cells around spawn for each generated first floor. Here are the counts for room types outside the current menu.

| Room type                       | Present on the floor | Beside spawn |
| ------------------------------- | -------------------: | -----------: |
| Super Secret Room               |                2,000 |            0 |
| Ultra Secret Room               |                2,000 |            0 |
| Challenge Room, Arcade or Vault |                    0 |            0 |

The sample included 1,962 regular floors and 38 natural XL floors. An empty neighbor count cannot prove impossibility. It does show why a search could spend all 1,000 attempts without finding a match. [Super Secret Rooms](https://bindingofisaacrebirth.wiki.gg/wiki/Level_Generation) favor distant dead ends. Check [Arcades](https://bindingofisaacrebirth.wiki.gg/wiki/Arcade), [Vaults](https://bindingofisaacrebirth.wiki.gg/wiki/Vault) and Challenge Rooms again if an update changes first-floor generation.

## Recommendations

- **Keep normal and double Treasure Rooms together.** [The Treasure Rooms setting](../src/modConfigMenu.ts) matches the room type regardless of layout or item count. Keep both bedroom types together too. In a [separate sample](repentance-plus-plan.md#how-often-can-rooms-move) only one clean and two dirty bedrooms appeared beside spawn across 1,974 regular floors.
- **Keep Continue separate.** [`MC_POST_GAME_STARTED`](https://wofsauge.github.io/IsaacDocs/rep/enums/ModCallbacks.html#mc_post_game_started) identifies resumed games. The vanilla [level generator callback](https://wofsauge.github.io/IsaacDocs/rep/enums/ModCallbacks.html#mc_level_generator) is inactive. Test New Run, holding R and Continue independently after each generation change.

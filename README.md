# Wayflare
**NPC & quest atlas for World of Warcraft: Forever**

[**Download Wayflare-0.1.0.zip**](https://github.com/skyweezydeezy/Wayflare/raw/refs/heads/main/downloads/Wayflare-0.1.0.zip)

Wayflare adds location markers to the native World Map and a searchable atlas for finding an NPC, a quest giver, or a service. The preview includes nine starter entries in Elwynn Forest and Durotar. You can save locations on other maps as you explore.

## Install

1. Close World of Warcraft. In Battle.net, select **World of Warcraft: Forever**, click the gear beside **Play**, and choose **Show in Explorer** to find the game folder.
2. Download and extract the ZIP. Move its **Wayflare** folder into `World of Warcraft/_forever_/Interface/AddOns/`. Create `AddOns` if needed.
3. Check that the final path ends in `_forever_/Interface/AddOns/Wayflare/Wayflare.toc`.
4. Restart Forever, enable **Wayflare** in the game's **AddOns** list, then type **`/wf`** in chat.

To update, replace the addon folder while the game is closed. WoW keeps saved locations in its own SavedVariables folder.

## Layout and controls

The atlas is a draggable dark navy panel with a mint title and color-coded symbols. The native map stays interactive alongside it. Drag the **WAYFLARE** header to move the panel.

| Control | What it does |
| --- | --- |
| **Wayflare** on the World Map or **`/wf`** | Toggle the atlas. |
| **Search** | Find a location by NPC name, listed quest name, or zone. |
| **! Quests**, **+ Services**, **\* Saved** | Filter by category. Gold marks quest NPCs, mint marks services, and violet marks personal pins. |
| **All zones / Map zone** | Search both starter zones and all saved maps, or narrow the list to the zone map on screen. |
| **My faction / Both factions** | Toggle faction-specific starter entries. Personal locations remain visible. |
| **Pins on / off** | Toggle Wayflare map markers. The atlas stays available. |
| **Result / map pin** | Open the detail card. Clicking a result also switches the map to its zone. |
| **Set waypoint** | Request a native Blizzard waypoint on supported maps. |
| **Save targeted NPC** or **`/wf save`** | Stand beside a targeted NPC and save your current position under its name. |
| **`/wf save My location`** | Save your current position with a custom label. |
| **Remove saved pin** | Delete the selected personal location. |

Wayflare shows reference locations. Quest availability depends on your character and quest progress. Durotar starter coordinates are labelled as Classic references pending live Forever verification. Names and search text in the built-in data are English.

## Add-on policy

Wayflare is free, ad-free, and distributed with readable Lua and XML. It uses the game's addon UI, map and waypoint APIs. Locations come from a local reference list or player-initiated saves. It has no companion process, networking, automated movement, quest acceptance, or combat actions. Wayflare is an independent addon and has no Blizzard endorsement.

- [Blizzard UI Add-On Development Policy](https://eu.forums.blizzard.com/en/wow/t/wow-user-interface-add-on-development-policy/1642/1)
- [Blizzard End User License Agreement](https://www.blizzard.com/en-us/legal/08b946df-660a-40e4-a072-1fbde65173b1/blizzard-end-user-license-agreement)

## Source and packaging

- `Wayflare/Data.lua` is the starter location table.
- `Wayflare/Core.lua` contains the native map provider, atlas UI, and local saves.
- `Wayflare/Pins.xml` declares the map pin template.
- Run `python3 scripts/package.py` to reproduce an install ZIP.

Starter location references: [Elwynn quest NPCs](https://wow4ever.quest/en/quests/report-to-goldshire), [Elwynn services](https://pullwise.gg/forever/zones/elwynn-forest), and [Durotar reference coordinates](https://forevermastery.com/en/npcs/category/durotar).

Version 0.1.0 targets Forever interface 16001. Live-client smoke testing is pending.

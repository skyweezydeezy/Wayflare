# Wayflare
**Search QuestieDB NPCs on the World of Warcraft: Forever World Map**

[Download Wayflare 0.3.0](https://github.com/skyweezydeezy/Wayflare/raw/refs/heads/main/downloads/Wayflare-0.3.0.zip)

Install and enable **QuestieDB for Forever** and **Wayflare** in `_forever_/Interface/AddOns`, then restart WoW. QuestieDB is a required addon. Install its Forever build from the [QuestieDB project](https://github.com/Questie/QuestieDB).

## Use the atlas

- Click the gold minimap button or type `/wf` to open Wayflare. Drag the button to move it or type `/wf resetbutton` to restore its default location.
- Search by NPC name or subtitle, such as **Druid Trainer** or **Weaponsmith**. Results come from the installed QuestieDB. NPCs need a matching name or subtitle and a spawn on a supported World Map.
- Select a result to open its map. **Set waypoint** places a Blizzard waypoint on supported maps. **Pins on/off** controls the overlay. The overlay shows up to 100 matching pins on the current map, plus the selected result if needed.
- QuestieDB records may include multiple spawns for one NPC. A result does not check current spawn availability, faction access, or quest progress.

Wayflare no longer learns NPCs or imports and exports location libraries. Existing saved data stays in SavedVariables and does not appear in search. The Wayflare ZIP does not include a copy of QuestieDB.

## One-click updates on Windows

[Download the Wayflare and RealmPulse updater](https://github.com/skyweezydeezy/Wayflare/raw/refs/heads/main/downloads/Update-WoW-AddOns.zip).
Extract it, close WoW, and double-click **Update WoW AddOns.cmd**. It runs on demand and preserves your saved settings. You can create a desktop shortcut to the CMD file.

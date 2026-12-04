# Wayflare
**Search QuestieDB NPCs on the World of Warcraft: Forever World Map**

[**One-click Windows installer**](https://github.com/skyweezydeezy/Wayflare/raw/refs/heads/main/downloads/Update-WoW-AddOns.zip)
 · [Manual Wayflare 0.3.0 ZIP](https://github.com/skyweezydeezy/Wayflare/raw/refs/heads/main/downloads/Wayflare-0.3.0.zip)

Extract the installer, close WoW, and double-click **Update WoW AddOns.cmd**. It installs or updates **QuestieDB for Forever**, **Wayflare**, **RealmPulse**, and **Coinwise**. It runs on demand and preserves your saved settings. You can create a desktop shortcut to the CMD file.

For manual installation, install and enable **[QuestieDB for Forever](https://github.com/Questie/QuestieDB/releases/latest)** and **Wayflare** in `_forever_/Interface/AddOns`, then restart WoW.

## Use the atlas

- Click the gold minimap button or type `/wf` to open Wayflare. Drag the button to move it or type `/wf resetbutton` to restore its default location.
- Search by NPC name or subtitle, such as **Druid Trainer** or **Weaponsmith**. Results come from the installed QuestieDB. NPCs need a matching name or subtitle and a spawn on a supported World Map.
- Select a result to open its map. **Set waypoint** places a Blizzard waypoint on supported maps. **Pins on/off** controls the overlay. The overlay shows up to 100 matching pins on the current map, plus the selected result if needed.
- QuestieDB records may include multiple spawns for one NPC. A result does not check current spawn availability, faction access, or quest progress.

Wayflare no longer learns NPCs or imports and exports location libraries. Existing saved data stays in SavedVariables and does not appear in search. The Wayflare ZIP does not include a copy of QuestieDB.

## QuestieDB credits

QuestieDB supplies the NPC data. The upstream addon credits **Code: Logonz** and data contributors **Muehe, TheCrux (BreakBB), Drejjmit, Dyaxler, Cheeq, TechnoHunter, Yttrium**, and the wider Questie and QuestieDB communities. The Windows installer downloads the unmodified Forever package from its authors, verifies its published SHA-256 digest, and retains its license and notices.

[QuestieDB source](https://github.com/Questie/QuestieDB) · [Contributors](https://github.com/Questie/QuestieDB/graphs/contributors) · [Licensing and notices](https://github.com/Questie/QuestieDB/blob/master/LICENSE.md)

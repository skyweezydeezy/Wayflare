# Wayflare
**Search NPCs on the World of Warcraft: Forever World Map**

[**Windows setup**](https://github.com/skyweezydeezy/ForeverAddons/releases/latest/download/ForeverAddons-Setup.exe)
 · [Manual Wayflare 0.4.0 ZIP](https://github.com/skyweezydeezy/Wayflare/raw/refs/heads/main/downloads/Wayflare-0.4.0.zip)

Close WoW and run **ForeverAddons-Setup.exe**. It installs Wayflare and the rest of the Forever Addons family, and downloads **QuestieDB for Forever** from its official release. Your saved settings are kept.

For manual installation, extract **Wayflare** into `_forever_/Interface/AddOns` and restart WoW. Wayflare works on its own: it ships its own NPC data. If **[QuestieDB for Forever](https://github.com/Questie/QuestieDB/releases/latest)** is also installed, Wayflare searches it instead so you get QuestieDB's latest updates.

## Use the atlas

- Click the gold minimap button or type `/wf` to open Wayflare. Drag the button to move it or type `/wf resetbutton` to restore its default location.
- Search by NPC name or subtitle, such as **Druid Trainer** or **Weaponsmith**. Results come from QuestieDB when it is installed, and otherwise from the NPC data that ships with Wayflare. The map pin tooltip shows which. NPCs need a matching name or subtitle and a spawn on a supported World Map.
- Select a result to open its map. **Set waypoint** places a Blizzard waypoint on supported maps. **Pins on/off** controls the overlay. The overlay shows up to 100 matching pins on the current map, plus the selected result if needed.
- NPC records may include multiple spawns for one NPC. A result does not check current spawn availability, faction access, or quest progress.

Wayflare no longer learns NPCs or imports and exports location libraries. Existing saved data stays in SavedVariables and does not appear in search.

The bundled data is QuestieDB's Forever NPC data, which QuestieDB describes as the Era world converted to Forever's maps. NPCs added only in Forever may be missing.

## NPC data and credits

Wayflare's `NpcData.lua` is built from [QuestieDB](https://github.com/Questie/QuestieDB)'s `data/Forever/foreverNpcDB.lua` by `scripts/build_npc_data.py`, which keeps each NPC's name, title and spawn points. To refresh it, run `python scripts/build_npc_data.py` and then `python scripts/package.py`. QuestieDB's and Questie's license notices ship in `Wayflare/licenses/`.

QuestieDB supplies the NPC data. The upstream addon credits **Code: Logonz** and data contributors **Muehe, TheCrux (BreakBB), Drejjmit, Dyaxler, Cheeq, TechnoHunter, Yttrium**, and the wider Questie and QuestieDB communities. The Windows setup downloads the unmodified Forever package from its authors, verifies its published SHA-256 digest, and retains its license and notices.

[QuestieDB source](https://github.com/Questie/QuestieDB) · [Contributors](https://github.com/Questie/QuestieDB/graphs/contributors) · [Licensing and notices](https://github.com/Questie/QuestieDB/blob/master/LICENSE.md)

## Part of the Forever Addons family

Wayflare works on its own and also comes in the [Forever Addons](https://github.com/skyweezydeezy/ForeverAddons) bundle with:

- [RealmPulse](https://github.com/skyweezydeezy/RealmPulse): a movable latency light
- [Coinwise](https://github.com/skyweezydeezy/Coinwise): decides what to vendor, auction or keep

The [Windows setup](https://github.com/skyweezydeezy/ForeverAddons/releases/latest/download/ForeverAddons-Setup.exe) installs all three with a few clicks. They don't depend on each other, and each keeps its own settings.

## License

Wayflare is free software under the [GNU General Public License v3](LICENSE.md). Its NPC data comes from QuestieDB and Questie, which share their data under GPLv3 on the terms in their [license notice](Wayflare/licenses/QuestieDB-LICENSE.md).

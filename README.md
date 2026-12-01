# Wayflare
**Build and share your NPC atlas in World of Warcraft: Forever**

[**Download Wayflare-0.2.2.zip**](https://github.com/skyweezydeezy/Wayflare/raw/refs/heads/main/downloads/Wayflare-0.2.2.zip)

Speak to NPCs to add their names and locations to your atlas. Wayflare records your character's map position at the time of the conversation, so the pin marks where you met them. The NPC library starts empty. Your existing custom pins carry over.

## Install

1. Close World of Warcraft. In Battle.net, select **World of Warcraft: Forever**, click the gear beside **Play**, and choose **Show in Explorer** to find the game folder.
2. Download and extract the ZIP. Move its **Wayflare** folder into `World of Warcraft/_forever_/Interface/AddOns/`. Create `AddOns` if needed.
3. Check that the final path ends in `_forever_/Interface/AddOns/Wayflare/Wayflare.toc`.
4. Restart Forever, enable **Wayflare** in the game's **AddOns** list, then type **`/wf`** in chat.

To update, replace the addon folder while the game is closed. WoW keeps saved locations in its own SavedVariables folder.

## Learn and share

Wayflare remembers NPC titles such as Pet Trainer when available in the NPC tooltip. Revisit an NPC to fill in a missing title. Shared codes include titles, and older codes can still be imported.

- Talk to an NPC to learn them. Quest conversations, vendors, trainers, and flight masters can also be recorded when WoW exposes the NPC and your map coordinates.
- Open the atlas with `/wf` or click the gold compass button on the minimap rim. Left-drag the button anywhere on screen. Its position is saved. Use `/wf resetbutton` to return it to the minimap. Search by NPC name, title, or zone, or click a pin to see its details and request a waypoint.
- Open **Library** or type `/wf library`. Select **Export**, copy the selected text with Ctrl+C, and send it to a friend as plain text. They paste the full code into the same panel and select **Import**.
- Import keeps existing locations and skips duplicates with the same name and map. Shared pins are labeled as imported until you speak to that NPC yourself. Codes also include custom pins.
- Use `/wf save <name>` to drop a custom pin. Select a location and click **Remove location** to delete it from your atlas.

## Add-on policy

Wayflare is free, ad-free, and distributed with readable Lua and XML. It uses the game's addon UI, map and waypoint APIs. Locations come from conversations, manual pins, or library codes you choose to import. It has no companion process, networking, automated movement, quest acceptance, or combat actions. Wayflare is an independent addon and has no Blizzard endorsement.

- [Blizzard UI Add-On Development Policy](https://eu.forums.blizzard.com/en/wow/t/wow-user-interface-add-on-development-policy/1642/1)
- [Blizzard End User License Agreement](https://www.blizzard.com/en-us/legal/08b946df-660a-40e4-a072-1fbde65173b1/blizzard-end-user-license-agreement)

## Source and packaging

- `Wayflare/Library.lua` handles encounter recording and library exchange.
- `Wayflare/Core.lua` contains the native map provider, atlas UI, and local saves.
- `Wayflare/Pins.xml` declares the map pin template.
- Run `python3 scripts/package.py` to reproduce an install ZIP.

Version 0.2.2 targets Forever interface 16001. Live-client smoke testing is pending.

## One-click updates on Windows

[Download the Wayflare and RealmPulse updater](https://github.com/skyweezydeezy/Wayflare/raw/refs/heads/main/downloads/Update-WoW-AddOns.zip).
Extract it, close WoW, and double-click **Update WoW AddOns.cmd**. It runs on demand and preserves your saved settings. You can create a desktop shortcut to the CMD file.

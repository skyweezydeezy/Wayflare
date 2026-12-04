"""Build Wayflare's bundled NPC file from QuestieDB's Forever data.

    python scripts/build_npc_data.py            # newest QuestieDB commit
    python scripts/build_npc_data.py <commit>   # a specific QuestieDB commit

Downloads data/Forever/foreverNpcDB.lua and the Forever zone map from
github.com/Questie/QuestieDB, keeps each NPC's name, title and spawn points,
converts zone IDs to World Map IDs, and writes Wayflare/NpcData.lua. It also
copies QuestieDB's and Questie's license notices into Wayflare/licenses/.

The downloaded Lua is parsed as data and never executed.
"""
from pathlib import Path
import re
import subprocess
import sys
import urllib.request

REPO = "https://github.com/Questie/QuestieDB"
RAW = "https://raw.githubusercontent.com/Questie/QuestieDB/{ref}/{path}"
QUESTIE_LICENSE = "https://raw.githubusercontent.com/Questie/Questie/master/LICENSE.md"
NPC_FILE = "data/Forever/foreverNpcDB.lua"
ZONE_FILE = "support/Forever/Zones/areaIdToUiMapId.lua"
NAME, SPAWNS, SUBNAME = 1, 7, 14  # npcKeys positions in QuestieDB

root = Path(__file__).resolve().parents[1]
addon = root / "Wayflare"


def fetch(url):
    with urllib.request.urlopen(url, timeout=60) as response:
        return response.read().decode("utf-8")


def resolve(ref):
    if ref:
        return ref
    out = subprocess.run(["git", "ls-remote", REPO, "HEAD"], capture_output=True, text=True, check=True)
    return out.stdout.split()[0]


TOKEN = re.compile(r"""
    \s+ | --[^\n]* |
    (?P<str>'(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*") |
    (?P<num>-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?) |
    (?P<word>[A-Za-z_]\w*) |
    (?P<sym>[{}\[\]=,;])
""", re.VERBOSE)
ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", "'": "'", '"': '"'}


def tokens(text):
    pos = 0
    while pos < len(text):
        match = TOKEN.match(text, pos)
        if not match:
            raise ValueError(f"Unexpected Lua at {pos}: {text[pos:pos + 40]!r}")
        pos = match.end()
        kind = match.lastgroup
        if kind:
            yield kind, match.group(kind)


def lua_string(raw):
    return re.sub(r"\\(\d{1,3}|.)", lambda m: chr(int(m.group(1))) if m.group(1).isdigit()
                  else ESCAPES.get(m.group(1), m.group(1)), raw[1:-1])


def parse_table(text):
    """Parse a Lua table constructor of literals into dicts keyed like Lua (1-based arrays)."""
    stream = list(tokens(text))
    index = 0

    def value():
        nonlocal index
        kind, token = stream[index]
        index += 1
        if kind == "str":
            return lua_string(token)
        if kind == "num":
            number = float(token)
            return int(number) if number.is_integer() and "." not in token else number
        if kind == "word":
            return {"nil": None, "true": True, "false": False}[token]
        if token != "{":
            raise ValueError(f"Unexpected token {token!r}")
        table, position = {}, 1
        while stream[index][1] != "}":
            if stream[index][1] == "[":
                index += 1
                key = value()
                index += 2  # ] =
                table[key] = value()
            else:
                table[position] = value()
                position += 1
            if stream[index][1] in ",;":
                index += 1
        index += 1
        return table

    return value()


def embedded(source, variable):
    match = re.search(re.escape(variable) + r"\s*=\s*\[(=*)\[\s*return\s*(.*?)\]\1\]", source, re.S)
    if not match:
        raise SystemExit(f"Could not find {variable}")
    return parse_table(match.group(2))


def coordinate(value):
    return f"{value:.2f}".rstrip("0").rstrip(".")


def lua_quote(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def main():
    ref = resolve(sys.argv[1] if len(sys.argv) > 1 else None)
    npcs = embedded(fetch(RAW.format(ref=ref, path=NPC_FILE)), "QuestieDB.npcData")
    zones = fetch(RAW.format(ref=ref, path=ZONE_FILE))
    maps = embedded(zones, "ZoneDB.private.areaIdToUiMapId")
    maps.update(embedded(zones, "ZoneDB.private.areaIdToUiMapIdOverride"))

    lines, points = [], 0
    for npc_id in sorted(npcs):
        npc = npcs[npc_id]
        name, title, spawns = npc.get(NAME), npc.get(SUBNAME), npc.get(SPAWNS) or {}
        if not isinstance(name, str) or not name:
            continue
        found, seen = [], set()
        for area_id in sorted(spawns):
            map_id = maps.get(area_id)
            if not map_id or map_id <= 0:
                continue
            for _, point in sorted(spawns[area_id].items()):
                x, y = point.get(1), point.get(2)
                if not all(isinstance(v, (int, float)) and 0 <= v <= 100 for v in (x, y)) or (x == 0 and y == 0):
                    continue
                key = (map_id, coordinate(x), coordinate(y))
                if key not in seen:
                    seen.add(key)
                    found.append(" ".join(map(str, key)))
        if not found:
            continue
        points += len(found)
        title_lua = lua_quote(title) if isinstance(title, str) and title else "nil"
        lines.append(f"{{{npc_id},{lua_quote(name)},{title_lua},\"{' '.join(found)}\"}},")

    output = addon / "NpcData.lua"
    output.write_text(
        "-- AUTO GENERATED by scripts/build_npc_data.py. Do not edit by hand.\n"
        f"-- Source: QuestieDB {REPO}/tree/{ref}/{NPC_FILE}\n"
        "-- NPC data from QuestieDB and Questie, used under GPLv3. See licenses/ for their notices.\n"
        "-- Each entry: {npcID, name, title, \"uiMapID x y uiMapID x y ...\"}\n"
        "local _, atlas = ...\n"
        f"atlas.npcDataSource = \"QuestieDB {ref[:7]}\"\n"
        "atlas.npcData = {\n" + "\n".join(lines) + "\n}\n",
        encoding="utf-8", newline="\n")

    licenses = addon / "licenses"
    licenses.mkdir(exist_ok=True)
    for name, url in (("QuestieDB-LICENSE.md", RAW.format(ref=ref, path="LICENSE.md")),
                      ("Questie-LICENSE.md", QUESTIE_LICENSE)):
        (licenses / name).write_text(fetch(url), encoding="utf-8", newline="\n")
    print(f"{output.relative_to(root)}: {len(lines)} NPCs, {points} spawn points, "
          f"{output.stat().st_size // 1024} KB from QuestieDB {ref}")


if __name__ == "__main__":
    main()

"""Build the drag-and-drop Wayflare install ZIP."""
from pathlib import Path
import re
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

root = Path(__file__).resolve().parents[1]
addon = root / "Wayflare"
toc = addon / "Wayflare.toc"
manifest = toc.read_text(encoding="utf-8")
version = re.search(r"^## Version: (\d+\.\d+\.\d+)$", manifest, re.MULTILINE).group(1)
destination = root / "downloads" / f"Wayflare-{version}.zip"
destination.parent.mkdir(exist_ok=True)
files = [toc.name, *(line for line in manifest.splitlines() if line and not line.startswith("#"))]

icon = re.search(r"^## IconTexture: (.+)$", manifest, re.MULTILINE)
if icon:
    texture_name = icon.group(1).strip().rsplit(chr(92), 1)[-1]
    files.append(f"{texture_name}.tga")

with ZipFile(destination, "w") as archive:
    for name in files:
        info = ZipInfo(f"Wayflare/{name}")
        archive.writestr(info, (addon / name).read_bytes(), compress_type=ZIP_DEFLATED)
print(destination)

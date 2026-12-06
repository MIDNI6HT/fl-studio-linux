#!/usr/bin/env python3
"""Extract FL Studio's icon from your own FL64.exe into the hicolor icon theme as "fl-studio".

  python3 tools/extract-icon.py [FL64.exe] [ICON_DIR]
  (needs pefile + pillow: `uv run --with pefile --with pillow python3 tools/extract-icon.py`, or pip install them)

Default FL64.exe: newest one under $FL_PREFIX (default ~/.local/share/wineprefixes/fl-studio).
Default ICON_DIR: ~/.local/share/icons/hicolor. The icon is Image-Line's artwork, so it isn't shipped in this repo.
"""
import io, os, struct, sys
from pathlib import Path

import pefile
from PIL import Image

SIZES = (16, 24, 32, 48, 64, 128, 256)


def find_exe() -> Path:
    prefix = Path(os.environ.get("FL_PREFIX", Path.home() / ".local/share/wineprefixes/fl-studio"))
    exes = sorted((prefix / "drive_c/Program Files/Image-Line").glob("*/FL64.exe"))
    if not exes:
        sys.exit(f"no FL64.exe under {prefix}; pass its path")
    return exes[-1]


def largest_icon(exe: Path) -> Image.Image:
    pe = pefile.PE(str(exe), fast_load=True)
    pe.parse_data_directories([pefile.DIRECTORY_ENTRY["IMAGE_DIRECTORY_ENTRY_RESOURCE"]])
    res = {e.id: e for e in pe.DIRECTORY_ENTRY_RESOURCE.entries}
    data = lambda e: pe.get_data(e.data.struct.OffsetToData, e.data.struct.Size)
    icons = {e.id: data(e.directory.entries[0]) for e in res[pefile.RESOURCE_TYPE["RT_ICON"]].directory.entries}
    group = data(res[pefile.RESOURCE_TYPE["RT_GROUP_ICON"]].directory.entries[0].directory.entries[0])
    count = struct.unpack_from("<H", group, 4)[0]
    best = None
    for i in range(count):  # GRPICONDIRENTRY: w h colors res planes bpp bytes id
        w, h, _, _, _, bpp, size, rid = struct.unpack_from("<BBBBHHIH", group, 6 + i * 14)
        key = ((w or 256) * (h or 256), bpp)
        if best is None or key > best[0]:
            best = (key, rid, w, h, bpp)
    _, rid, w, h, bpp = best
    blob = icons[rid]
    if blob[:8] == b"\x89PNG\r\n\x1a\n":
        return Image.open(io.BytesIO(blob)).convert("RGBA")
    # wrap the bare DIB in a one-entry .ico so Pillow can read it
    ico = struct.pack("<HHH", 0, 1, 1) + struct.pack("<BBBBHHII", w, h, 0, 0, 1, bpp, len(blob), 22) + blob
    return Image.open(io.BytesIO(ico)).convert("RGBA")


def main() -> None:
    exe = Path(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1] else find_exe()
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else Path.home() / ".local/share/icons/hicolor"
    img = largest_icon(exe)
    for s in SIZES:
        d = out / f"{s}x{s}/apps"
        d.mkdir(parents=True, exist_ok=True)
        img.resize((s, s), Image.LANCZOS).save(d / "fl-studio.png")
    print(f"fl-studio icon ({img.width}px source) written to {out} in sizes {', '.join(map(str, SIZES))}")


if __name__ == "__main__":
    main()

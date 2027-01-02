"""Halves the large textures and packs the 2D art tighter, for the phone web build only.

A phone tab holds the whole game package in browser memory and every texture again on the GPU,
and Safari closes the page past its limit. The phone build renders 3D at half resolution, so the
large textures lose little at half their size and take a quarter of the memory.

    python tools/web/mobile_textures.py apply    # before exporting "Web Mobile", then reimport
    python tools/web/mobile_textures.py restore  # after it, then reimport

apply keeps a copy of every .import file it changes in .godot/mobile_textures_backup and sets
process/size_limit on it; restore puts the copies back. The rule for the size:
  - a VRAM-compressed (3D) texture with mipmaps, of 512 px or more on its long side,
  - a texture not VRAM-compressed, of 1024 px or more, under SCALED_FOLDERS only,
  except the paths in KEEP. Other 2D art is drawn at its pixel size (a Sprite2D, a region, a
  nine-patch margin): halved it showed at half size, like the boss intro portraits did. A VRAM texture without mipmaps keeps its size: the ETC2 the phone build
  uses came out black for those at half size (the characters and props went dark).

The pack itself stays in memory as long as the page is open, so its bytes count as well. Lossless pictures
under ART_FOLDERS whose file is ART_MIN bytes or more are stored as lossy WebP instead: as many pixels as
before, so nothing moves or blurs in the layout, and the same memory once shown, but a fraction of the pack.

The ground of the dark map (GROUND) is packed lossless for the desktop, 59 MB once shown. On phones it is
VRAM-compressed, a quarter of that, at its full size.

Left lossless: textures of the 3D world (masks, noise and height maps are data, not pictures) and the small
parts of the HUD.
"""
import pathlib
import re
import shutil
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
BACKUP = ROOT / ".godot" / "mobile_textures_backup"
SKIP_DIRS = {".godot", ".git", "tests", "tools", "addons", "export_templates"}
KEEP: set[str] = set()
# 2D art that is always scaled to a set size on screen, whatever its pixel size: the encyclopedia
# clips (frames cut as a fraction of the sheet) and the loading card art (an expanding TextureRect).
SCALED_FOLDERS = ("res://contents/assets/encyclopedia/clips/", "res://ui/screens/arena_loading/")
# Painted 2D pictures: screens, comics, cards, icons.
ART_FOLDERS = re.compile(
    r"res://(ui/screens/|ui/icons/shop/|art/cards/portraits/|art/icons/skills/|art/ui/play_book/|art/credits/"
    r"|contents/branding/|contents/assets/encyclopedia/|levels/\w+/comic/)")
ART_MIN = 40 * 1024
GROUND = re.compile(r"res://art/textures/dark_point_\w+\.png")
ART_QUALITY = 0.85
VRAM_MIN = 512
OTHER_MIN = 1024


def image_size(path: pathlib.Path) -> tuple[int, int] | None:
    data = path.read_bytes()[:64 * 1024]
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return struct.unpack(">II", data[16:24])
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        kind = data[12:16]
        if kind == b"VP8X":
            return 1 + int.from_bytes(data[24:27], "little"), 1 + int.from_bytes(data[27:30], "little")
        if kind == b"VP8L":
            bits = int.from_bytes(data[21:25], "little")
            return 1 + (bits & 0x3FFF), 1 + ((bits >> 14) & 0x3FFF)
        if kind == b"VP8 ":
            return struct.unpack("<HH", data[26:30])[0] & 0x3FFF, struct.unpack("<HH", data[26:30])[1] & 0x3FFF
    if data[:2] == b"\xff\xd8":
        i = 2
        while i < len(data) - 9:
            if data[i] != 0xFF:
                i += 1
                continue
            marker = data[i + 1]
            length = struct.unpack(">H", data[i + 2:i + 4])[0]
            if marker in (0xC0, 0xC1, 0xC2):
                h, w = struct.unpack(">HH", data[i + 5:i + 9])
                return w, h
            i += 2 + length
    return None


def targets():
    """Every .import file to change: its path, its text and the params to set in it."""
    for imp in ROOT.rglob("*.import"):
        rel = imp.relative_to(ROOT)
        if rel.parts[0] in SKIP_DIRS:
            continue
        text = imp.read_text(encoding="utf-8")
        if 'importer="texture"' not in text:
            continue
        source = imp.with_suffix("")
        res = "res://" + source.relative_to(ROOT).as_posix()
        if res in KEEP or not source.exists():
            continue
        params = {}
        limit = half_size(res, source, text)
        if limit:
            params["process/size_limit"] = limit
        if ART_FOLDERS.match(res) and source.stat().st_size >= ART_MIN and re.search(r"^compress/mode=0$", text, re.M):
            params["compress/mode"] = 1
            params["compress/lossy_quality"] = ART_QUALITY
        if GROUND.fullmatch(res) and re.search(r"^compress/mode=0$", text, re.M) and re.search(r"^mipmaps/generate=true$", text, re.M):
            params["compress/mode"] = 2
        if params:
            yield imp, text, params


def half_size(res: str, source: pathlib.Path, text: str) -> int:
    """The size limit that halves this texture, or 0 to leave its size."""
    size = image_size(source)
    if size is None:
        return 0
    long_side = max(size)
    vram = re.search(r"^compress/mode=2$", text, re.M) is not None
    if not vram and not res.startswith(SCALED_FOLDERS):
        return 0
    if long_side < (VRAM_MIN if vram else OTHER_MIN):
        return 0
    if vram and re.search(r"^mipmaps/generate=true$", text, re.M) is None:
        return 0
    current = re.search(r"^process/size_limit=(\d+)$", text, re.M)
    limit = long_side // 2
    return 0 if current and 0 < int(current.group(1)) <= limit else limit


def with_param(text: str, key: str, value: float) -> str:
    line = f"{key}={value}"
    text, found = re.subn(rf"^{re.escape(key)}=.*$", line, text, flags=re.M)
    return text if found else text.replace("\n[params]\n", f"\n[params]\n\n{line}\n", 1)


def apply() -> None:
    if BACKUP.exists():
        sys.exit(f"{BACKUP} exists: run restore first")
    halved = packed = ground = 0
    for imp, text, params in list(targets()):
        copy = BACKUP / imp.relative_to(ROOT)
        copy.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(imp, copy)
        for key, value in params.items():
            text = with_param(text, key, value)
        imp.write_bytes(text.encode("utf-8"))
        halved += "process/size_limit" in params
        packed += params.get("compress/mode") == 1
        ground += params.get("compress/mode") == 2
    print(f"halved {halved} textures, packed {packed} pictures tighter and compressed {ground} of the ground for the phone build")


def restore() -> None:
    if not BACKUP.exists():
        print("nothing to restore")
        return
    restored = 0
    for copy in BACKUP.rglob("*.import"):
        shutil.copyfile(copy, ROOT / copy.relative_to(BACKUP))
        restored += 1
    shutil.rmtree(BACKUP)
    print(f"restored {restored} import files")


if __name__ == "__main__":
    {"apply": apply, "restore": restore}.get(sys.argv[1] if len(sys.argv) > 1 else "", lambda: sys.exit(__doc__))()

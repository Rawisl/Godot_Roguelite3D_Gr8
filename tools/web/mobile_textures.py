"""Halves the large textures for the phone web build only.

A phone tab holds the whole game package in browser memory and every texture again on the GPU,
and Safari closes the page past its limit. The phone build renders 3D at half resolution, so the
large textures lose little at half their size and take a quarter of the memory.

    python tools/web/mobile_textures.py apply    # before exporting "Web Mobile", then reimport
    python tools/web/mobile_textures.py restore  # after it, then reimport

apply keeps a copy of every .import file it changes in .godot/mobile_textures_backup and sets
process/size_limit on it; restore puts the copies back. The rule:
  - a VRAM-compressed (3D) texture with mipmaps, of 512 px or more on its long side,
  - a texture not VRAM-compressed, of 1024 px or more, under SCALED_FOLDERS only,
  except the paths in KEEP. Other 2D art is drawn at its pixel size (a Sprite2D, a region, a
  nine-patch margin): halved it showed at half size, like the boss intro portraits did. A VRAM texture without mipmaps keeps its size: the ETC2 the phone build
  uses came out black for those at half size (the characters and props went dark).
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
        size = image_size(source)
        if size is None:
            continue
        long_side = max(size)
        vram = re.search(r"^compress/mode=2$", text, re.M) is not None
        if not vram and not res.startswith(SCALED_FOLDERS):
            continue
        if long_side < (VRAM_MIN if vram else OTHER_MIN):
            continue
        if vram and re.search(r"^mipmaps/generate=true$", text, re.M) is None:
            continue
        current = re.search(r"^process/size_limit=(\d+)$", text, re.M)
        limit = long_side // 2
        if current and 0 < int(current.group(1)) <= limit:
            continue
        yield imp, text, limit


def apply() -> None:
    if BACKUP.exists():
        sys.exit(f"{BACKUP} exists: run restore first")
    changed = 0
    for imp, text, limit in list(targets()):
        copy = BACKUP / imp.relative_to(ROOT)
        copy.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(imp, copy)
        if re.search(r"^process/size_limit=\d+$", text, re.M):
            text = re.sub(r"^process/size_limit=\d+$", f"process/size_limit={limit}", text, flags=re.M)
        else:
            text = text.replace("\n[params]\n", f"\n[params]\n\nprocess/size_limit={limit}\n", 1)
        imp.write_bytes(text.encode("utf-8"))
        changed += 1
    print(f"halved {changed} textures for the phone build")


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

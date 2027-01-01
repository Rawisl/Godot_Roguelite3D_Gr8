"""Keeps once what the two web builds of the itch.io upload have in common.

itch.io refuses an HTML5 zip of more than 500 MB unpacked, and the zip holds two whole builds (pc/ and mobile/). They
differ only in the 3D textures: more than half of each pack, and the engine, are the same bytes. This writes each pack
again with the files both builds have first, laid out alike, so that stretch is one set of files in shared/ that both
pages fetch. No file of the game changes, and each player still downloads one whole build. The music beside the pages
(index.music_*.m4a) goes there too.

A pack is now: its header (index.part0.pck) + shared/common*.pck + the rest and the file list (index.part1.pck...).
The page already hands the engine the parts as one stream (addons/web_pck_split, export_templates/game_web.html).

    python tools/web/share_builds.py <upload folder>

Stops, leaving the builds as they were, when a pack is not laid out as expected or does not read back the same.
"""
import json
import pathlib
import re
import struct
import sys

BUILDS = ("pc", "mobile")
SHARED = "shared"
PART_BYTES = 100 * 1024 * 1024
ALIGN = 32
# Header: magic, pack version, engine major/minor/patch, flags, file base, offset of the file list.
HEADER = struct.Struct("<4sIIIIIQQ")
PACK_VERSION = 4
FLAG_ENCRYPTED = 1
FLAG_RELATIVE = 2
ENTRY = struct.Struct("<QQ16sI")
SPLIT = re.compile(r'(/\*gr8-pck-split\*/)(\{.*?\})(;)')
WASM_OLD = "preloader.loadPromise(`${loadPath}.wasm`,"
WASM_NEW = "preloader.loadPromise(`../" + SHARED + "/index.wasm`,"


class Pack:
    """A pack read from its parts: files by path as (offset in data, size, md5, flags)."""

    def __init__(self, data: bytes, name: str) -> None:
        self.data = data
        magic, version, _major, _minor, _patch, flags, self.base, listing = HEADER.unpack_from(data)
        if magic != b"GDPC" or version != PACK_VERSION or flags != FLAG_RELATIVE:
            sys.exit(f"{name}: not a pack this script knows (version {version}, flags {flags}); check the engine version")
        self.head = data[:self.base]
        self.files: dict[bytes, tuple[int, int, bytes, int]] = {}
        count, = struct.unpack_from("<I", data, listing)
        at = listing + 4
        for _ in range(count):
            length, = struct.unpack_from("<I", data, at)
            path = data[at + 4:at + 4 + length]
            at += 4 + length
            offset, size, md5, file_flags = ENTRY.unpack_from(data, at)
            at += ENTRY.size
            if file_flags & FLAG_ENCRYPTED or self.base + offset + size > len(data):
                sys.exit(f"{name}: cannot read {path!r}")
            self.files[path] = (self.base + offset, size, md5, file_flags)
        if at != len(data) or len(self.files) != count:
            sys.exit(f"{name}: the file list does not end the pack as expected")

    def bytes_of(self, path: bytes) -> memoryview:
        offset, size, _md5, _flags = self.files[path]
        return memoryview(self.data)[offset:offset + size]


def padded(blob: bytearray, content: memoryview) -> int:
    """Adds content at the next aligned place of blob and gives that place."""
    blob.extend(b"\0" * (-len(blob) % ALIGN))
    at = len(blob)
    blob.extend(content)
    return at


def cut(blob: bytes) -> list[bytes]:
    return [blob[at:at + PART_BYTES] for at in range(0, len(blob), PART_BYTES)]


def main(out: pathlib.Path) -> None:
    pages, splits, packs, scripts = {}, {}, {}, {}
    for build in BUILDS:
        folder = out / build
        pages[build] = (folder / "index.html").read_text(encoding="utf-8")
        scripts[build] = (folder / "index.js").read_text(encoding="utf-8")
        if WASM_NEW in scripts[build]:
            sys.exit(f"{folder}: already shared; export the builds again first")
        found = SPLIT.search(pages[build])
        if found is None or scripts[build].count(WASM_OLD) != 1:
            sys.exit(f"{folder}: the pack is not in parts or the engine loads another way; check the page and the engine version")
        splits[build] = json.loads(found.group(2))
        packs[build] = Pack(b"".join((folder / part).read_bytes() for part in splits[build]["parts"]), build)
    pc, mobile = (packs[build] for build in BUILDS)
    engine = (out / "pc" / "index.wasm").read_bytes()
    if engine != (out / "mobile" / "index.wasm").read_bytes() or len(pc.head) != len(mobile.head):
        sys.exit("the two builds come from different engines")

    common = bytearray()
    places: dict[bytes, int] = {}
    for path, (_offset, _size, md5, flags) in pc.files.items():
        other = mobile.files.get(path)
        if other is not None and other[2:] == (md5, flags) and pc.bytes_of(path) == mobile.bytes_of(path):
            places[path] = padded(common, pc.bytes_of(path))
    common.extend(b"\0" * (-len(common) % ALIGN))
    common_parts = cut(bytes(common))

    written = {}
    for build, pack in packs.items():
        rest = bytearray()
        listing = bytearray(struct.pack("<I", len(pack.files)))
        for path, (_offset, size, md5, flags) in pack.files.items():
            place = places.get(path)
            if place is None:
                place = len(common) + padded(rest, pack.bytes_of(path))
            listing += struct.pack("<I", len(path)) + path + ENTRY.pack(place, size, md5, flags)
        rest.extend(b"\0" * (-len(rest) % ALIGN))
        head = bytearray(pack.head)
        struct.pack_into("<Q", head, HEADER.size - 8, len(head) + len(common) + len(rest))
        tail_parts = cut(bytes(rest + listing))
        again = Pack(b"".join([head, *common_parts, *tail_parts]), build)
        if list(again.files) != list(pack.files) or any(again.bytes_of(path) != pack.bytes_of(path) for path in pack.files):
            sys.exit(f"{build}: the new pack does not read back the same")
        written[build] = (bytes(head), tail_parts, len(again.data))

    # Everything is checked: only now are the builds changed.
    shared = out / SHARED
    shared.mkdir(exist_ok=True)
    for old in shared.iterdir():
        old.unlink()
    (shared / "index.wasm").write_bytes(engine)
    for index, part in enumerate(common_parts):
        (shared / f"common{index}.pck").write_bytes(part)
    for track in sorted((out / "pc").glob("index.music_*.m4a")):
        twin = out / "mobile" / track.name
        if not twin.exists() or twin.read_bytes() != track.read_bytes():
            continue
        (shared / track.name).write_bytes(track.read_bytes())
        for build in BUILDS:
            pages[build] = pages[build].replace(f'"{track.name}"', f'"../{SHARED}/{track.name}"')
            (out / build / track.name).unlink()
    for build, (head, tail_parts, total) in written.items():
        folder = out / build
        for part in splits[build]["parts"]:
            (folder / part).unlink()
        (folder / "index.wasm").unlink()
        own = [head, *tail_parts]
        for index, part in enumerate(own):
            (folder / f"index.part{index}.pck").write_bytes(part)
        names = ["index.part0.pck", *(f"../{SHARED}/common{index}.pck" for index in range(len(common_parts))),
                 *(f"index.part{index}.pck" for index in range(1, len(own)))]
        split = {"pack": splits[build]["pack"], "parts": names,
                 "sizes": [len(part) for part in (head, *common_parts, *tail_parts)]}
        page = SPLIT.sub(lambda found: found.group(1) + json.dumps(split, separators=(",", ":")) + found.group(3), pages[build], count=1)
        page, sized = re.subn(r'("index\.pck":)\d+', lambda found: found.group(1) + str(total), page)
        if sized != 1:
            print(f"{build}: the loading bar keeps the old pack size")
        (folder / "index.html").write_text(page, encoding="utf-8", newline="\n")
        (folder / "index.js").write_text(scripts[build].replace(WASM_OLD, WASM_NEW), encoding="utf-8", newline="\n")
    print(f"shared by both builds: {(len(common) + len(engine)) / 1e6:.0f} MB in {len(places)} files and the engine")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(pathlib.Path(sys.argv[1]))

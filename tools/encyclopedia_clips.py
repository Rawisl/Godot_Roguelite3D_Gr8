"""Pack the frames recorded by tests/skill_shots.tscn into the encyclopedia's clip sheets.

    python tools/encyclopedia_clips.py <frames folder> [--gif <preview folder>]

Every sub-folder of <frames folder> (whirlwind_low, weapon_frost, ...) holds the frames of one clip
as 000.png, 001.png, ... It becomes contents/assets/encyclopedia/clips/<name>.webp: the frames in
rows of COLUMNS (or as many as MAX_WIDTH holds, for the narrow skill clips), left to right. clips.json beside them lists each clip's frame count, columns and
fps, read by ui/screens/encyclopedia_clip.gd. Frames at the end that no longer change are dropped,
so a clip does not hold on an empty pad. --gif also writes a .gif of each clip to look at.
"""
import json
import os
import sys

from PIL import Image, ImageChops

OUT = os.path.join(os.path.dirname(__file__), "..", "contents", "assets", "encyclopedia", "clips")
# A row stays within 4096 px, the largest texture side of a phone or a browser.
COLUMNS = 8
MAX_WIDTH = 4096
FPS = 15
QUALITY = 78
# Mean difference per channel (0-255) under which two frames count as the same.
STILL = 0.6


def still(a, b):
    diff = ImageChops.difference(a, b).convert("L")
    hist = diff.histogram()
    return sum(i * n for i, n in enumerate(hist)) / (a.width * a.height) < STILL


def pack(folder, name, gif_dir):
    files = sorted(f for f in os.listdir(folder) if f.endswith(".png"))
    frames = [Image.open(os.path.join(folder, f)).convert("RGB") for f in files]
    while len(frames) > 2 and still(frames[-1], frames[-2]):
        frames.pop()
    w, h = frames[0].size
    columns = min(max(COLUMNS, MAX_WIDTH // w), len(frames)) if h > w else COLUMNS
    rows = (len(frames) + columns - 1) // columns
    sheet = Image.new("RGB", (w * min(columns, len(frames)), h * rows))
    for i, frame in enumerate(frames):
        sheet.paste(frame, ((i % columns) * w, (i // columns) * h))
    sheet.save(os.path.join(OUT, name + ".webp"), quality=QUALITY, method=6)
    if gif_dir:
        frames[0].save(os.path.join(gif_dir, name + ".gif"), save_all=True, append_images=frames[1:],
                       duration=int(1000 / FPS), loop=0)
    return {"frames": len(frames), "columns": columns, "fps": FPS}


def main():
    src = sys.argv[1]
    gif_dir = sys.argv[sys.argv.index("--gif") + 1] if "--gif" in sys.argv else ""
    os.makedirs(OUT, exist_ok=True)
    if gif_dir:
        os.makedirs(gif_dir, exist_ok=True)
    manifest_path = os.path.join(OUT, "clips.json")
    manifest = {}
    if os.path.exists(manifest_path):
        with open(manifest_path, encoding="utf-8") as f:
            manifest = json.load(f)
    for name in sorted(os.listdir(src)):
        folder = os.path.join(src, name)
        if os.path.isdir(folder):
            manifest[name] = pack(folder, name, gif_dir)
            print(name, manifest[name]["frames"], "frames")
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(dict(sorted(manifest.items())), f, indent="\t")
        f.write("\n")


if __name__ == "__main__":
    main()

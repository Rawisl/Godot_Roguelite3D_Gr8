"""Builds the Hazard pillar's texture with its violet gems turned to a map's colour, for the
themes of levels/corridor/hazard_theme.gd. Only the violet pixels change.

Needs numpy and ffmpeg. Run from the project root: python tools/art/recolour_pillar_gems.py
"""
import os
import subprocess

import numpy as np

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
FOLDER = os.path.join(ROOT, "contents", "assets", "hazard", "laser_pillar")
SOURCE = os.path.join(FOLDER, "laser_pillar_parts_texture_diffuse.jpg")
SIZE = 1024
# The hue, in degrees, the gems take on each map.
HUES = {"campaign": 145.0, "cave": 200.0, "inferno": 18.0}


def main():
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", SOURCE, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                         check=True, capture_output=True).stdout
    rgb = np.frombuffer(raw, np.uint8).reshape(SIZE, SIZE, 3).astype(float) / 255.0
    high = rgb.max(axis=2)
    low = rgb.min(axis=2)
    chroma = high - low
    safe = np.where(chroma == 0, 1, chroma)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hue = np.where(high == r, ((g - b) / safe) % 6, np.where(high == g, (b - r) / safe + 2, (r - g) / safe + 4)) * 60
    saturation = np.where(high == 0, 0, chroma / np.where(high == 0, 1, high))
    # How violet each pixel is, 0 to 1, soft at the edges so no rim of the old colour is left.
    violet = (np.clip((hue - 225) / 15, 0, 1) * np.clip((325 - hue) / 15, 0, 1)
              * np.clip((saturation - 0.18) / 0.15, 0, 1))
    for name, target in HUES.items():
        sector = target / 60.0
        second = chroma * (1 - abs(sector % 2 - 1))
        order = {0: (chroma, second, 0), 1: (second, chroma, 0), 2: (0, chroma, second),
                 3: (0, second, chroma), 4: (second, 0, chroma), 5: (chroma, 0, second)}[int(sector) % 6]
        turned = np.stack([np.broadcast_to(part, chroma.shape) + low for part in order], axis=2)
        out = rgb + (turned - rgb) * violet[..., None]
        data = (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8).tobytes()
        path = os.path.join(FOLDER, "laser_pillar_diffuse_%s.jpg" % name)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24",
                        "-s", "%dx%d" % (SIZE, SIZE), "-i", "-", "-q:v", "4", path], input=data, check=True)
        print(path, int(violet.sum()), "violet pixels")


if __name__ == "__main__":
    main()

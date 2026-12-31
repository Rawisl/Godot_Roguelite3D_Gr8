"""Draws the picture sheet of the lightning sword's bar (ui/hud/parts/thunder_bar.tscn) pixel by pixel.
Run from the project folder: python tools/ui/make_thunder_bar.py
The frame is the one of Ma Kiem's rage bar (make_rage_bar.py) in dark violet steel with pale horns, its medallion holds the
dragon's head (thunder_bar_dragon.png, photographed from the model), and lightning fills the track: violet, and red for
when it has nearly run out. All of it is one sheet, so the bar is one draw call."""
from PIL import Image, ImageDraw, ImageFilter
import make_rage_bar as bar

OUT = "art/ui/hud/thunder_bar/"
ZOOM = bar.ZOOM
STEEL = [(26, 20, 48, 255), (41, 32, 74, 255), (57, 46, 99, 255), (80, 66, 132, 255), (118, 102, 178, 255)]
HORN = [(236, 228, 255, 255), (178, 160, 226, 255), (110, 90, 168, 255)]
TRACK = [(16, 12, 32, 255), (44, 35, 78, 255), (58, 48, 98, 255), (78, 66, 124, 255)]
BOLT = [(34, 14, 101, 255), (85, 46, 244, 255), (138, 108, 255, 255), (196, 176, 255, 255), (246, 246, 255, 255)]
LOW = [(84, 10, 14, 255), (196, 26, 30, 255), (255, 84, 70, 255), (255, 170, 140, 255), (255, 244, 236, 255)]


def stamp(sheet, img, at, zoom=ZOOM):
    sheet.paste(img.resize((img.width * zoom, img.height * zoom), Image.NEAREST), at)


def fill(bolt):
    """The light in the track, with a crooked bolt along it."""
    w, h = bar.BOX[2], bar.BOX[3]
    img = Image.new("RGBA", (w, h), bolt[2])
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w, 0], fill=bolt[1])
    d.rectangle([0, h - 2, w, h - 1], fill=bolt[1])
    steps = [4, 2, 5, 3, 6, 4, 2, 4, 6, 5]
    points = [(x, steps[(x // 6) % len(steps)]) for x in range(0, w + 6, 6)]
    d.line([(x, y + 1) for x, y in points], fill=bolt[3])
    d.line(points, fill=bolt[4])
    return img


def orb(bolt):
    img = Image.new("RGBA", (12, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(6, 0), (11, 7), (6, 13), (0, 7)], fill=bolt[0])
    d.polygon([(6, 1), (10, 7), (6, 12), (1, 7)], fill=bolt[2])
    d.polygon([(6, 3), (8, 7), (6, 10), (3, 7)], fill=bolt[4])
    return img


def medallion():
    img = Image.new("RGBA", (27, 27), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([0, 0, 26, 26], fill=bar.LINE)
    d.ellipse([1, 1, 25, 25], fill=HORN[1])
    d.arc([1, 1, 25, 25], 20, 160, fill=HORN[2])
    d.arc([1, 1, 25, 25], 200, 340, fill=HORN[0])
    d.ellipse([3, 3, 23, 23], fill=bar.LINE)
    return img


if __name__ == "__main__":
    import os
    os.makedirs(OUT, exist_ok=True)
    bar.STONE, bar.BONE, bar.TRACK = STEEL, HORN, TRACK
    frame = bar.frame()
    # The scene's AtlasTextures cut these places out.
    sheet = Image.new("RGBA", (608, 392), (0, 0, 0, 0))
    stamp(sheet, frame, (4, 4))
    stamp(sheet, fill(BOLT), (4, 172))
    stamp(sheet, fill(LOW), (4, 344))
    stamp(sheet, medallion(), (4, 224))
    face = Image.open("tools/ui/thunder_bar_dragon.png").convert("RGBA").resize((84, 84), Image.LANCZOS)
    sheet.paste(face, (124, 224))
    stamp(sheet, orb(BOLT), (220, 224))
    stamp(sheet, orb(LOW), (280, 224))
    sheet.save(OUT + "sheet.png", optimize=True)

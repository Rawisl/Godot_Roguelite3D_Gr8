"""Draws the pictures of Ma Kiem's rage bar (ui/hud/parts/rage_bar.tscn) pixel by pixel.
Run from the project folder: python tools/ui/make_rage_bar.py
A chipped stone frame with bone thorns, a pale track, a medallion with a horned skull that lights up, and the jade light
that fills the track. One pixel of the drawing is ZOOM pixels of the files, so the bar stays sharp at every HUD scale."""
import random
from PIL import Image, ImageDraw, ImageFilter

OUT = "art/ui/hud/rage_bar/"
ZOOM = 4
W, H = 150, 40
LINE = (13, 13, 18, 255)
STONE = [(33, 33, 41, 255), (46, 47, 56, 255), (60, 61, 71, 255), (78, 80, 91, 255), (104, 106, 118, 255)]
TRACK = [(23, 23, 31, 255), (120, 120, 132, 255), (146, 146, 158, 255), (166, 166, 178, 255)]
BONE = [(243, 240, 232, 255), (196, 191, 198, 255), (132, 127, 141, 255)]
JADE = [(9, 58, 47, 255), (20, 128, 97, 255), (43, 211, 154, 255), (131, 247, 192, 255), (232, 255, 244, 255)]
# The track inside the frame: x, y, width, height. The scene's Track node has the same box (times ZOOM, scaled).
BOX = (15, 13, 120, 10)
MID = (75, 17)
SKULL = [
    "#.........#",
    "##.......##",
    ".##.###.##.",
    ".#########.",
    ".#########.",
    ".#..###..#.",
    ".#..###..#.",
    ".####.####.",
    "..#######..",
    "...#.#.#...",
    "...#.#.#...",
]


def save(img, name):
    img.resize((img.width * ZOOM, img.height * ZOOM), Image.NEAREST).save(OUT + name + ".png", optimize=True)


def thorn(d, root, tip, wide):
    """A bone spike from root to tip, lit on its upper side."""
    (x, y), (tx, ty) = root, tip
    dx, dy = tx - x, ty - y
    n = max(1.0, (dx * dx + dy * dy) ** 0.5)
    px, py = -dy / n * wide, dx / n * wide
    d.polygon([(x + px * 1.6, y + py * 1.6), (tx + dx / n, ty + dy / n), (x - px * 1.6, y - py * 1.6)], fill=LINE)
    d.polygon([(x + px, y + py), (tx, ty), (x - px, y - py)], fill=BONE[1])
    up = 1 if py < 0 else -1
    d.polygon([(x + px * up, y + py * up), (tx, ty), (x, y)], fill=BONE[0])
    d.line([(x - px * up, y - py * up), (tx - dx * 0.3, ty - dy * 0.3)], fill=BONE[2])


def stone_shape():
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    d.polygon([(12, 7), (138, 7), (142, 11), (142, 26), (138, 30), (12, 30), (8, 26), (8, 11)], fill=255)
    for x0, x1 in ((5, 24), (126, 145)):
        d.polygon([(x0 + 4, 4), (x1 - 3, 4), (x1, 7), (x1, 29), (x1 - 3, 32), (x0 + 4, 32), (x0, 28), (x0, 8)], fill=255)
    d.ellipse([MID[0] - 15, MID[1] - 15, MID[0] + 15, MID[1] + 15], fill=255)
    return mask


def frame():
    rng = random.Random(9)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for sx in (1, -1):
        at = lambda x: x if sx > 0 else W - 1 - x
        thorn(d, (at(11), 26), (at(1), 38), 2.6)
        thorn(d, (at(17), 29), (at(12), 39), 2.2)
        thorn(d, (at(9), 9), (at(1), 1), 2.2)
        thorn(d, (at(63), 27), (at(54), 38), 2.4)
        thorn(d, (at(64), 8), (at(53), 1), 2.4)
    mask = stone_shape()
    px, m = img.load(), mask.load()
    inside = lambda x, y: 0 <= x < W and 0 <= y < H and m[x, y] > 0
    for y in range(H):
        for x in range(W):
            if not inside(x, y):
                continue
            if not (inside(x - 1, y) and inside(x + 1, y) and inside(x, y - 1) and inside(x, y + 1)):
                px[x, y] = LINE
                continue
            shade = 2
            if not inside(x, y - 2) or not inside(x - 2, y):
                shade = 4
            elif not inside(x, y - 3):
                shade = 3
            elif not inside(x, y + 3) or not inside(x + 2, y):
                shade = 0
            elif not inside(x, y + 5):
                shade = 1
            if shade in (1, 2, 3) and rng.random() < 0.12:
                shade += rng.choice((-1, 1))
            px[x, y] = STONE[max(0, min(4, shade))]
    # Chips out of the edges and cracks across the stone.
    for x in (33, 47, 98, 117):
        d.line([(x, 7), (x + 2, 7)], fill=(0, 0, 0, 0))
        d.line([(x - 1, 8), (x + 3, 8)], fill=LINE)
    for x in (40, 104, 112):
        d.line([(x, 30), (x + 1, 30)], fill=(0, 0, 0, 0))
        d.line([(x - 1, 29), (x + 2, 29)], fill=LINE)
    for pts in ([(17, 6), (16, 8), (18, 10)], [(133, 31), (134, 28), (132, 26)], [(88, 25), (91, 27), (90, 29)]):
        d.line(pts, fill=STONE[0])
    # The track.
    x, y, w, h = BOX
    d.rectangle([x - 2, y - 2, x + w + 1, y + h + 1], fill=TRACK[0])
    d.rectangle([x - 2, y - 2, x + w + 1, y - 2], fill=LINE)
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=TRACK[2])
    d.rectangle([x, y, x + w - 1, y + 1], fill=TRACK[1])
    d.rectangle([x, y + h - 3, x + w - 1, y + h - 3], fill=TRACK[3])
    return img


def medallion():
    img = Image.new("RGBA", (27, 27), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([0, 0, 26, 26], fill=LINE)
    d.ellipse([1, 1, 25, 25], fill=TRACK[2])
    d.arc([1, 1, 25, 25], 20, 160, fill=TRACK[1])
    d.arc([1, 1, 25, 25], 200, 340, fill=(206, 206, 216, 255))
    d.ellipse([4, 4, 22, 22], fill=LINE)
    d.ellipse([5, 5, 21, 21], fill=(31, 34, 40, 255))
    d.arc([5, 5, 21, 21], 200, 340, fill=(20, 21, 27, 255))
    return img


def skull(lit):
    """The horned skull: cold while the bar fills, lit when it is full."""
    img = Image.new("RGBA", (11, 11), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(SKULL):
        for x, c in enumerate(row):
            if c != "#":
                continue
            level = 3 if y <= 3 else 2
            if lit:
                level += 1
            px[x, y] = JADE[min(4, level)]
    for x, y in ((2, 5), (3, 5), (2, 6), (3, 6), (7, 5), (8, 5), (7, 6), (8, 6), (5, 7)):
        px[x, y] = JADE[4] if lit and y == 6 else JADE[0]
    return img


def fill():
    img = Image.new("RGBA", (8, BOX[3]), JADE[2])
    d = ImageDraw.Draw(img)
    d.line([(0, 0), (8, 0)], fill=JADE[1])
    d.line([(0, 2), (8, 2)], fill=JADE[3])
    d.line([(0, 3), (8, 3)], fill=JADE[3])
    d.line([(0, BOX[3] - 2), (8, BOX[3] - 2)], fill=JADE[1])
    d.line([(0, BOX[3] - 1), (8, BOX[3] - 1)], fill=JADE[1])
    return img


def orb():
    img = Image.new("RGBA", (12, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(3, 0), (8, 0), (11, 3), (11, 10), (8, 13), (3, 13), (0, 10), (0, 3)], fill=JADE[0])
    d.polygon([(3, 1), (8, 1), (10, 3), (10, 10), (8, 12), (3, 12), (1, 10), (1, 3)], fill=JADE[2])
    d.polygon([(6, 5), (10, 4), (10, 10), (8, 12), (6, 12)], fill=JADE[1])
    d.polygon([(3, 2), (7, 2), (5, 6), (2, 6), (2, 4)], fill=JADE[3])
    d.line([(3, 3), (4, 3)], fill=JADE[4])
    return img


def glow(shape):
    """The frame's outline as soft jade light, a margin of 10 all round."""
    big = Image.new("L", ((W + 20) * ZOOM, (H + 20) * ZOOM), 0)
    alpha = shape.getchannel("A").resize((W * ZOOM, H * ZOOM), Image.NEAREST)
    big.paste(alpha, (10 * ZOOM, 10 * ZOOM))
    near = big.filter(ImageFilter.GaussianBlur(2.2 * ZOOM))
    far = big.filter(ImageFilter.GaussianBlur(5.0 * ZOOM))
    a = Image.eval(near, lambda v: min(255, int(v * 0.75)))
    a = Image.composite(a, far, Image.eval(near, lambda v: 255 if v > 60 else 0)).filter(ImageFilter.GaussianBlur(ZOOM))
    out = Image.new("RGBA", big.size, JADE[2][:3] + (0,))
    out.putalpha(a)
    out.resize((big.width // 2, big.height // 2), Image.LANCZOS).save(OUT + "glow.png", optimize=True)


if __name__ == "__main__":
    import os
    os.makedirs(OUT, exist_ok=True)
    body = frame()
    save(body, "frame")
    save(medallion(), "medallion")
    save(skull(False), "skull")
    save(skull(True), "skull_lit")
    save(fill(), "fill")
    save(orb(), "orb")
    glow(body)

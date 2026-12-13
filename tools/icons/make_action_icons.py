"""Draws the Battlecry and Dash HUD icons: python tools/icons/make_action_icons.py

Flat ice-white shapes with gold trim and a dark outline, on transparency, so the HUD cell's own
disc stays the background.
"""

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "art" / "icons"
SIZE = 256
SCALE = 4

OUTLINE = (20, 22, 28, 255)
WHITE = (246, 249, 255, 255)
ICE = (176, 196, 224, 255)
GOLD = (240, 194, 92, 255)
GOLD_DARK = (178, 128, 48, 255)


def bezier(p0, p1, p2, p3, steps=60):
    points = []
    for i in range(steps + 1):
        t = i / steps
        u = 1 - t
        points.append(tuple(
            u ** 3 * p0[k] + 3 * u * u * t * p1[k] + 3 * u * t * t * p2[k] + t ** 3 * p3[k]
            for k in range(2)))
    return points


def scaled(points):
    return [(x * SCALE, y * SCALE) for x, y in points]


def poly(draw, points, fill):
    draw.polygon(scaled(points), fill=fill)


def line(draw, points, fill, width):
    """A thick round-ended stroke, stamped dot by dot so a curve has no seams."""
    pts = scaled(points)
    r = width * SCALE / 2
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        steps = max(1, int(max(abs(x1 - x0), abs(y1 - y0)) / 2))
        for i in range(steps + 1):
            x, y = x0 + (x1 - x0) * i / steps, y0 + (y1 - y0) * i / steps
            draw.ellipse((x - r, y - r, x + r, y + r), fill=fill)


def streak(draw, start, end, width, fill):
    """A speed line: pointed at its tail, round at its head."""
    (x0, y0), (x1, y1) = start, end
    dx, dy = x1 - x0, y1 - y0
    length = (dx * dx + dy * dy) ** 0.5
    nx, ny = -dy / length * width / 2, dx / length * width / 2
    poly(draw, [(x0, y0), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny)], fill)
    r = width / 2
    draw.ellipse(((x1 - r) * SCALE, (y1 - r) * SCALE, (x1 + r) * SCALE, (y1 + r) * SCALE), fill=fill)


def finish(glyph, name):
    # The outline is the glyph's own shape grown outwards, so every part gets the same edge.
    alpha = glyph.getchannel("A")
    grown = alpha.filter(ImageFilter.GaussianBlur(5 * SCALE)).point(lambda a: min(255, max(0, (a - 18) * 14)))
    out = Image.new("RGBA", glyph.size, (0, 0, 0, 0))
    out.paste(Image.new("RGBA", glyph.size, OUTLINE), (0, 0), grown)
    out.alpha_composite(glyph)
    out.resize((SIZE, SIZE), Image.LANCZOS).save(OUT / name)


def canvas():
    image = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), (0, 0, 0, 0))
    return image, ImageDraw.Draw(image)


def along(curve, t):
    """Point and unit direction at share t of a bezier."""
    i = min(len(curve) - 2, int(t * (len(curve) - 1)))
    f = t * (len(curve) - 1) - i
    (x0, y0), (x1, y1) = curve[i], curve[i + 1]
    length = math.hypot(x1 - x0, y1 - y0)
    return (x0 + (x1 - x0) * f, y0 + (y1 - y0) * f), ((x1 - x0) / length, (y1 - y0) / length)


def tube(curve, start, end, width, side_a=-0.5, side_b=0.5):
    """The stretch start..end of a tube round curve, between two offsets given as shares of its width."""
    first, second = [], []
    for i in range(61):
        t = start + (end - start) * i / 60
        (x, y), (dx, dy) = along(curve, t)
        w = width(t)
        first.append((x - dy * w * side_a, y + dx * w * side_a))
        second.append((x - dy * w * side_b, y + dx * w * side_b))
    return first + second[::-1]


def oval(centre, axis, along_radius, across_radius):
    (cx, cy), (dx, dy) = centre, axis
    points = []
    for i in range(72):
        a = math.tau * i / 72
        u, v = math.cos(a) * along_radius, math.sin(a) * across_radius
        points.append((cx + dx * u - dy * v, cy + dy * u + dx * v))
    return points


def battle_cry():
    """A war horn blowing up and to the right."""
    image, draw = canvas()
    curve = bezier((46, 176), (52, 236), (112, 206), (146, 126))

    def width(t):
        return 18 + 66 * t ** 1.5

    # Mouthpiece, straight out of the thin end.
    (x, y), (dx, dy) = along(curve, 0.0)
    nx, ny = -dy, dx

    def at(back, side):
        return (x - dx * back + nx * side, y - dy * back + ny * side)

    poly(draw, [at(-4, 8), at(14, 8), at(24, 15), at(24, -15), at(14, -8), at(-4, -8)], GOLD)
    # Body, shaded down one side, with two bands that end exactly at its edges.
    poly(draw, tube(curve, 0.0, 1.0, width), WHITE)
    poly(draw, tube(curve, 0.0, 1.0, width, 0.16, 0.5), ICE)
    for start, end in ((0.22, 0.31), (0.62, 0.72)):
        poly(draw, tube(curve, start, end, width), GOLD)
        poly(draw, tube(curve, start, end, width, 0.16, 0.5), GOLD_DARK)
    # Bell mouth.
    mouth, axis = along(curve, 1.0)
    poly(draw, oval(mouth, axis, 20, 50), GOLD)
    poly(draw, oval(mouth, axis, 11, 36), GOLD_DARK)
    # The cry: two arcs round the mouth.
    heading = math.atan2(axis[1], axis[0])
    for radius, spread in ((46, 0.62), (74, 0.58)):
        arc = [(mouth[0] + math.cos(heading + a) * radius, mouth[1] + math.sin(heading + a) * radius)
               for a in (spread * (i / 30 - 1) for i in range(61))]
        line(draw, arc, WHITE, 13)
    finish(image, "battle_cry_icon.png")


def dash():
    """A boot thrown forward with speed lines behind it."""
    image, draw = canvas()
    def boot(points, fill):
        # The whole boot leans into the run.
        poly(draw, [(x + (212 - y) * 0.17 - 10, y) for x, y in points], fill)

    toe = bezier((172, 130), (188, 152), (236, 144), (238, 184))
    # Shaft and foot in one piece, shaded down the back.
    boot([(114, 50), (180, 50)] + toe + [(238, 192), (100, 192), (100, 150)], WHITE)
    boot([(114, 50), (134, 50), (124, 150), (126, 192), (100, 192), (100, 150)], ICE)
    # Cuff and sole, each a full band across the boot.
    boot([(108, 30), (188, 30), (184, 62), (110, 62)], GOLD)
    boot([(108, 30), (132, 30), (132, 62), (110, 62)], GOLD_DARK)
    boot([(96, 188), (242, 188), (238, 212), (206, 212), (202, 204), (138, 204), (134, 212), (98, 212)], GOLD_DARK)
    # Wind behind the heel.
    streak(draw, (12, 84), (90, 84), 16, WHITE)
    streak(draw, (30, 128), (80, 128), 16, WHITE)
    streak(draw, (6, 172), (74, 172), 16, WHITE)
    finish(image, "dash_icon.png")


if __name__ == "__main__":
    battle_cry()
    dash()

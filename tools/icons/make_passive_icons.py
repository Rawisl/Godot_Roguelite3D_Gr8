"""Draws the icons of the ten passive skills: python tools/icons/make_passive_icons.py [preview.png]

Each is a dark disc lit from its middle with one glowing shape on it, the thing the skill keeps in the world, in the skill's own
colours (art/palette.md). Drawn as SVG and rendered by a headless Edge or Chrome, four times too big, then scaled down. Writes
art/icons/skills/<id>_icon.png and _icon_plain.png, 256 x 256, the same picture: the tier ring round it is drawn by the UI.
"""
import math
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "art" / "icons" / "skills"
SIZE, SCALE, COLS, DISC = 256, 4, 5, 101
BROWSERS = ["msedge", "chrome", r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
            r"C:\Program Files\Google\Chrome\Application\chrome.exe"]


def at(radius, deg, centre=(128, 128)):
    """The point radius out from centre, 0 degrees up, turning clockwise."""
    a = math.radians(deg)
    return centre[0] + radius * math.sin(a), centre[1] - radius * math.cos(a)


def path(points, extra=""):
    return "<path d='M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in points) + f" Z' {extra}/>"


def star(x, y, r, fill="#fff"):
    k = r * 0.14
    return (f"<path d='M{x},{y - r} Q{x + k},{y - k} {x + r},{y} Q{x + k},{y + k} {x},{y + r} Q{x - k},{y + k} {x - r},{y} "
            f"Q{x - k},{y - k} {x},{y - r}Z' fill='{fill}'/>")


def sword(x, y, deg, length, edge, body, deep, hilt, wide=.085):
    """A sword with its point at (x, y), coming from deg."""
    w = length * wide
    return (f"<g transform='translate({x:.1f},{y:.1f}) rotate({deg})'>"
            f"<path d='M0,0 L{w},{-w * 2.2} L{w * .8},{-length * .7} L{-w * .8},{-length * .7} L{-w},{-w * 2.2}Z' fill='{body}' stroke='{edge}' stroke-width='2.5' stroke-linejoin='round'/>"
            f"<path d='M0,0 L{w},{-w * 2.2} L{w * .8},{-length * .7} L0,{-length * .7}Z' fill='{deep}' opacity='.55'/>"
            f"<path d='M{-w * 3},{-length * .74} Q0,{-length * .66} {w * 3},{-length * .74} L{w * 2.4},{-length * .69} Q0,{-length * .62} {-w * 2.4},{-length * .69}Z' fill='{hilt}' stroke='{edge}' stroke-width='1.5'/>"
            f"<rect x='{-w * .45}' y='{-length * .93}' width='{w * .9}' height='{length * .22}' rx='2' fill='{deep}' stroke='{edge}' stroke-width='1.5'/>"
            f"<circle cx='0' cy='{-length * .95}' r='{w * .8}' fill='{hilt}' stroke='{edge}' stroke-width='1.5'/></g>")


def shard(x, y, deg, length, wide):
    h, w = length / 2, wide / 2
    return (f"<g transform='translate({x:.1f},{y:.1f}) rotate({deg})'>"
            f"<path d='M0,{-h} L{w},{-h * .25} L{w * .7},{h * .55} L0,{h} L{-w * .7},{h * .45} L{-w},{-h * .3}Z' fill='#5bb8f2' stroke='#eafaff' stroke-width='3' stroke-linejoin='round'/>"
            f"<path d='M0,{-h} L{w},{-h * .25} L{w * .7},{h * .55} L0,{h} L{w * .1},{-h * .2}Z' fill='#1f6fbe'/>"
            f"<path d='M0,{-h} L{-w},{-h * .3} L{w * .1},{-h * .2}Z' fill='#d9f5ff'/></g>")


def soul(x, y, deg, s):
    """A soul with fox ears looking up, its tail of fire below."""
    return (f"<g transform='translate({x:.1f},{y:.1f}) rotate({deg}) scale({s})'>"
            "<path d='M-24,-6 Q-27,-24 -23,-44 Q-14,-36 -9,-26 Q0,-29 9,-26 Q14,-36 23,-44 Q27,-24 24,-6 Q27,16 14,28 Q22,40 12,58 Q8,46 0,42 Q6,54 -6,68 Q-8,52 -14,46 "
            "Q-14,54 -22,58 Q-18,42 -18,26 Q-26,12 -24,-6Z' fill='url(#soul)' stroke='#dcfff5' stroke-width='3' stroke-linejoin='round'/>"
            "<path d='M-15,-6 Q-8,-4 -5,3 Q-13,6 -15,-6Z M15,-6 Q8,-4 5,3 Q13,6 15,-6Z' fill='#032b24'/></g>")


def aftershock():
    out = "<ellipse cx='128' cy='176' rx='82' ry='27' fill='#2b0f04' stroke='#ff7a1f' stroke-width='3'/>"
    for deg in (-78, -40, 0, 42, 80, 130, 180, 230):
        x, y = math.sin(math.radians(deg)), -math.cos(math.radians(deg))
        pts = [(128 + x * r + (6 if i % 2 else -5) * y, 176 + y * r * .33 + (4 if i % 2 else -3)) for i, r in enumerate((8, 30, 52, 76))]
        out += "<polyline points='" + " ".join(f"{a:.1f},{b:.1f}" for a, b in pts) + "' fill='none' stroke='#ffb24a' stroke-width='4' stroke-linejoin='round'/>"
    for x, y, w, h, lean in ((74, 176, 34, 70, -20), (182, 176, 34, 74, 20), (100, 184, 38, 104, -9), (156, 184, 38, 98, 10), (128, 194, 46, 142, 0)):
        tip = (x + lean, y - h)
        out += path([(x - w / 2, y), (x - w * .42 + lean * .5, y - h * .55), tip, (x + w * .4 + lean * .5, y - h * .6), (x + w / 2, y)],
                    "fill='#5a4334' stroke='#ffd08a' stroke-width='3' stroke-linejoin='round'")
        out += path([tip, (x + w * .4 + lean * .5, y - h * .6), (x + w / 2, y), (x + 3, y), (x + lean * .6, y - h * .5)], "fill='#33241b'")
        out += (f"<polyline points='{x - 4},{y} {x + 5},{y - h * .2:.0f} {x - 3 + lean * .3:.0f},{y - h * .36:.0f} {x + 3 + lean * .5:.0f},{y - h * .55:.0f}' fill='none' "
                "stroke='#ff8a26' stroke-width='4.5' stroke-linejoin='round'/>")
    return out


def spirit_fox():
    tail = "M96,150 Q58,150 44,112 Q38,92 50,66 Q56,92 76,108 Q92,120 112,128Z"
    return ("<g fill='url(#fox)' stroke='#d8f4ff' stroke-width='3' stroke-linejoin='round'>"
            f"<path d='{tail}' transform='rotate(-34 100 140)'/><path d='{tail}' transform='rotate(22 100 140)'/><path d='{tail}' transform='rotate(-6 100 140)'/>"
            "<path d='M92,146 L70,178 L58,196 L76,192 L96,170 L112,160Z'/>"
            "<path d='M160,138 L186,160 L206,168 L196,176 L172,170 L148,154Z'/>"
            "<path d='M84,142 Q92,114 124,112 Q142,110 150,92 L148,56 L166,74 Q174,72 180,76 L196,64 L194,92 Q206,102 224,110 Q220,122 200,122 Q188,126 182,134 "
            "Q168,154 142,156 Q108,166 84,142Z'/></g>"
            "<path d='M182,97 L194,101 L184,106Z' fill='#04123c'/>"
            "<path d='M96,140 Q112,124 138,128 Q160,130 172,112' fill='none' stroke='#e9faff' stroke-width='4' stroke-linecap='round' opacity='.8'/>"
            + star(66, 58, 8, "#d8f4ff") + star(204, 192, 7, "#d8f4ff"))


def guard_breaker():
    half = "M124,70 Q104,84 78,84 Q74,146 118,186 L128,160 L114,136 L130,112Z"
    return (f"<g stroke-width='4' stroke-linejoin='round'><path d='{half}' fill='#6e7885' stroke='#dfe7ef' transform='translate(-12,8) rotate(-9 100 130)'/>"
            f"<path d='{half}' fill='#4a525d' stroke='#dfe7ef' transform='translate(268,8) scale(-1,1) rotate(-9 100 130)'/></g>"
            "<path d='M52,206 Q14,64 206,44 Q92,86 52,206Z' fill='url(#gold)' stroke='#fffbe8' stroke-width='4' stroke-linejoin='round' transform='rotate(8 128 128)'/>"
            "<path d='M48,170 Q46,82 168,56' fill='none' stroke='#fff' stroke-width='5' stroke-linecap='round' opacity='.85' transform='rotate(8 128 128)'/>"
            + path([(176, 170), (192, 160), (190, 180)], "fill='#dfe7ef'") + path([(154, 194), (168, 190), (160, 206)], "fill='#dfe7ef'")
            + path([(196, 128), (208, 126), (202, 138)], "fill='#dfe7ef'"))


def frost_circle():
    out = "<circle cx='128' cy='128' r='58' fill='none' stroke='#bfeaff' stroke-width='3'/>"
    for i in range(36):
        (a, b), (c, d) = at(58, i * 10), at(50 if i % 3 else 42, i * 10)
        out += f"<line x1='{a:.1f}' y1='{b:.1f}' x2='{c:.1f}' y2='{d:.1f}' stroke='#7fcdf8' stroke-width='2.5'/>"
    for i in range(6):
        out += (f"<g transform='rotate({i * 60} 128 128)' stroke='#eafaff' stroke-width='5' stroke-linecap='round' fill='none'>"
                "<path d='M128,128 V96 M128,108 L118,100 M128,108 L138,100'/></g>")
    for deg in (0, 120, 240):
        x, y = at(62, deg)
        out += shard(x, y, deg + 24, 82, 36)
    return out


def cleansing_fire():
    out = ""
    for i in range(16):
        inner = i % 2
        length, wide = (62, 15) if inner else (88, 21)
        out += (f"<path transform='rotate({i * 22.5} 128 128)' d='M128,{128 - length} Q{128 + wide * 1.1},{128 - length * .55} {128 + wide * .5},116 L{128 - wide * .5},116 "
                f"Q{128 - wide * .8},{128 - length * .5} 128,{128 - length}Z' fill='{'#8fd6ff' if inner else 'url(#flame)'}' stroke='#d9f5ff' stroke-width='2.5' stroke-linejoin='round'/>")
    return (out + "<path d='M128,88 Q164,88 164,122 Q164,138 152,144 L152,160 Q128,168 104,160 L104,144 Q92,138 92,122 Q92,88 128,88Z' fill='#f1fbff' stroke='#0b2a8c' stroke-width='5'/>"
            "<path d='M102,122 Q112,112 122,124 Q120,138 108,136 Q100,132 102,122Z M154,122 Q144,112 134,124 Q136,138 148,136 Q156,132 154,122Z M128,136 L134,147 L122,147Z' fill='#0b2a8c'/>"
            "<path d='M116,152 V162 M128,153 V164 M140,152 V162' stroke='#0b2a8c' stroke-width='4'/>")


def spell_snatcher():
    c = ("#f3e6ff", "#a566ff", "#4c17b8", "#d9b3ff")
    return ("<path d='M54,178 Q128,214 202,178' fill='none' stroke='#c99bff' stroke-width='3'/><path d='M70,190 Q128,222 186,190' fill='none' stroke='#8e45ff' stroke-width='3'/>"
            "<g transform='rotate(180 128 128)'>" + sword(196, 176, -33, 122, *c) + sword(56, 166, 33, 104, *c) + sword(128, 212, 0, 178, *c) + "</g>"
            + star(128, 44, 13) + star(62, 66, 7, "#e6ccff") + star(196, 76, 8, "#e6ccff"))


def riposte():
    arc = "M44,196 Q62,66 216,54 Q124,96 44,196Z"
    out = "<circle cx='128' cy='130' r='78' fill='none' stroke='#ffcc40' stroke-width='3' stroke-dasharray='20 9'/>"
    out += f"<path d='{arc}' fill='url(#gold)' stroke='#fffbe8' stroke-width='3.5' stroke-linejoin='round'/>"
    out += f"<path d='{arc}' transform='translate(256,0) scale(-1,1)' fill='url(#gold)' stroke='#fffbe8' stroke-width='3.5' stroke-linejoin='round'/>"
    for deg in range(20, 360, 40):
        (a, b), (c, d) = at(34, deg, (128, 124)), at(54, deg, (128, 124))
        out += f"<line x1='{a:.1f}' y1='{b:.1f}' x2='{c:.1f}' y2='{d:.1f}' stroke='#fff0b8' stroke-width='4' stroke-linecap='round'/>"
    return out + star(128, 124, 44, "#ffd24d") + star(128, 124, 34)


def soul_snatcher():
    out = "<ellipse cx='128' cy='140' rx='78' ry='56' fill='none' stroke='#1fc79e' stroke-width='3' stroke-dasharray='58 20' transform='rotate(-8 128 140)'/>"
    out += soul(76, 144, -16, .92) + soul(180, 144, 16, .92) + soul(128, 98, 0, 1.22)
    return out + star(128, 196, 11, "#dcfff5") + star(66, 76, 7, "#dcfff5") + star(190, 74, 8, "#dcfff5")


def spirit_swords():
    c = ("#eaf6ff", "#69b1ff", "#174fae", "#bfe0ff")
    out = ""
    for deg in (0, 120, 240):
        x, y = at(6, deg)
        out += sword(x, y, deg, 92, *c, wide=.125)
    for deg in range(30, 360, 60):
        (a, b), (e, f) = at(30, deg), at(52 if deg % 120 == 60 else 42, deg)
        out += f"<line x1='{a:.1f}' y1='{b:.1f}' x2='{e:.1f}' y2='{f:.1f}' stroke='#bfe0ff' stroke-width='4.5' stroke-linecap='round'/>"
    return out + star(128, 128, 38, "#8cc6ff") + star(128, 128, 27)


def resonance():
    out = ""
    for i in range(24):
        a, b = at(68, i * 15 - 4), at(68, i * 15 + 9)
        tip = at(90 if i % 2 else 80, i * 15 + 7)
        out += path([a, tip, b], f"fill='{'#ff9a38' if i < 12 else '#d060ff'}'")
    halves = "<path d='M128,62 A66,66 0 0 1 128,194' fill='none' stroke='#ffb45e' stroke-width='7'/><path d='M128,194 A66,66 0 0 1 128,62' fill='none' stroke='#dd86ff' stroke-width='7'/>"
    drops = ("<path d='M128,74 A54,54 0 0 1 128,182 A27,27 0 0 1 128,128 A27,27 0 0 0 128,74Z' fill='url(#steel)' stroke='#fff0d2' stroke-width='3'/>"
             "<path d='M128,182 A54,54 0 0 1 128,74 A27,27 0 0 1 128,128 A27,27 0 0 0 128,182Z' fill='url(#magic)' stroke='#fbe4ff' stroke-width='3'/>")
    return out + halves + f"<g transform='rotate(28 128 128)'>{drops}</g>" + star(*at(27, 28), 15) + star(*at(27, 208), 15)


# id: the drawing, the light in the middle of its disc and the disc's own dark
ICONS = {
    "aftershock": (aftershock, "#6b2a0a", "#160803"),
    "kill_streak": (spirit_fox, "#123f96", "#040b22"),
    "fourth_edge": (guard_breaker, "#5e4312", "#140d03"),
    "frost_edge": (frost_circle, "#0f4a80", "#030d1c"),
    "corpse_blast": (cleansing_fire, "#122f94", "#040822"),
    "spell_echo": (spell_snatcher, "#43188c", "#0d0424"),
    "perfect_rhythm": (riposte, "#6b4a0c", "#160e02"),
    "soul_harvest": (soul_snatcher, "#0b5a4a", "#021611"),
    "spirit_charge": (spirit_swords, "#143f8c", "#040c22"),
    "elemental_resonance": (resonance, "#5a1c54", "#140416"),
}


def ramp(name, *stops):
    return f"<linearGradient id='{name}' x1='0' y1='0' x2='0.6' y2='1'>" + "".join(
        f"<stop offset='{o}' stop-color='{c}'/>" for o, c in stops) + "</linearGradient>"


def disc(draw, light, dark, key):
    return (f"<svg xmlns='http://www.w3.org/2000/svg' width='{SIZE}' height='{SIZE}' viewBox='0 0 {SIZE} {SIZE}'><defs>"
            f"<radialGradient id='b{key}'><stop offset='0' stop-color='{light}'/><stop offset='1' stop-color='{dark}'/></radialGradient>"
            f"<clipPath id='c{key}'><circle cx='128' cy='128' r='{DISC}'/></clipPath>"
            "<filter id='g' x='-30%' y='-30%' width='160%' height='160%'><feGaussianBlur stdDeviation='6' result='far'/>"
            "<feGaussianBlur in='SourceGraphic' stdDeviation='2' result='near'/><feMerge><feMergeNode in='far'/><feMergeNode in='near'/><feMergeNode in='SourceGraphic'/></feMerge></filter>"
            + ramp("gold", (0, "#fff6c8"), (.45, "#ffc23d"), (1, "#c2590c")) + ramp("fox", (0, "#a6e0ff"), (.5, "#2e8cff"), (1, "#0f35a8"))
            + ramp("flame", (0, "#5cb4ff"), (1, "#1236c8")) + ramp("soul", (0, "#c6fff0"), (.5, "#22d9ae"), (1, "#067a62"))
            + ramp("steel", (0, "#ffe3a8"), (.5, "#ff8a1f"), (1, "#a63c06")) + ramp("magic", (0, "#f3c2ff"), (.5, "#b93df2"), (1, "#5a0f9e"))
            + f"</defs><circle cx='128' cy='128' r='{DISC}' fill='url(#b{key})'/><g clip-path='url(#c{key})'><g filter='url(#g)'>{draw()}</g></g></svg>")


def browser():
    for name in BROWSERS:
        found = shutil.which(name) or (name if Path(name).exists() else None)
        if found:
            return found
    raise SystemExit("needs Edge or Chrome to render")


def main():
    rows = math.ceil(len(ICONS) / COLS)
    cells = "".join(disc(draw, light, dark, i) for i, (draw, light, dark) in enumerate(ICONS.values()))
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        page, shot = Path(folder) / "icons.html", Path(folder) / "icons.png"
        page.write_text(f"<body style='margin:0;width:{COLS * SIZE}px;font-size:0;line-height:0'>{cells}</body>", encoding="utf-8")
        subprocess.run([browser(), "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--user-data-dir={folder}/profile",
                        "--default-background-color=00000000", f"--force-device-scale-factor={SCALE}",
                        f"--window-size={COLS * SIZE},{rows * SIZE}", f"--screenshot={shot}", page.as_uri()],
                       check=True, capture_output=True, timeout=60)
        sheet = Image.open(shot).convert("RGBA")
        sheet.load()
    big = SIZE * SCALE
    for i, name in enumerate(ICONS):
        x, y = i % COLS * big, i // COLS * big
        icon = sheet.crop((x, y, x + big, y + big)).resize((SIZE, SIZE), Image.LANCZOS)
        for kind in ("icon", "icon_plain"):
            icon.save(OUT / f"{name}_{kind}.png", optimize=True)
    if len(sys.argv) > 1:
        sheet.resize((COLS * SIZE, rows * SIZE), Image.LANCZOS).save(sys.argv[1])


if __name__ == "__main__":
    main()

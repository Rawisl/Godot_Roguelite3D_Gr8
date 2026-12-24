"""Finishes the pictures of campaign 1's bosses after tools/boss_looks/pictures.tscn: a dark comic
outline round each intro splash, the lettering of each name (<look>_title.png) and the encyclopedia's
pictures. Run it from the project's folder, once per render:  python tools/boss_looks/finish_pictures.py"""
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

LOOKS = "ui/screens/bulwark_intro/looks/"
CARDS = "art/cards/portraits/"
BOOK = "contents/assets/encyclopedia/enemy_%s.png"
FONT = "ui/theme/fonts/BeVietnamPro-Bold.ttf"
NAMES = {
    "gatebreaker": "PHÁ THÀNH", "white_bone": "BẠCH CỐT", "iron_wall": "THIẾT BÍCH", "stinger": "ĐỘC VĨ",
    "butcher": "ĐỒ TỂ", "night_blade": "DẠ ĐAO", "soul_caller": "CHIÊU HỒN",
}
PAGES = {
    "bulwark": ["gatebreaker", "iron_wall", "butcher"],
    "skeletal_centipede": ["white_bone", "stinger", "night_blade"],
}
RED = (204, 10, 14, 255)
PALE = (247, 246, 243, 255)
INK = (14, 10, 18, 255)


def outlined(picture, width):
    alpha = picture.getchannel("A").point(lambda a: 255 if a > 110 else 0)
    around = alpha
    for _ in range(width):
        around = around.filter(ImageFilter.MaxFilter(3))
    around = around.filter(ImageFilter.GaussianBlur(0.8))
    out = Image.new("RGBA", picture.size, INK)
    out.putalpha(around)
    out.alpha_composite(picture)
    return out


def words(text, size, color):
    font = ImageFont.truetype(FONT, size)
    left, top, right, bottom = font.getbbox(text)
    word = Image.new("RGBA", (right - left + 40, bottom - top + 40), (0, 0, 0, 0))
    ImageDraw.Draw(word).text((20 - left, 20 - top), text, font=font, fill=color, stroke_width=size // 40, stroke_fill=color)
    return word


def title(name):
    """BOSS in red over the name in white, slanted and climbing, with a torn red line below."""
    big = words(name, 250, PALE)
    boss = words("BOSS", 150, RED)
    sheet = Image.new("RGBA", (max(big.width, 900) + 120, boss.height + big.height + 90), (0, 0, 0, 0))
    sheet.alpha_composite(boss, (110, 0))
    sheet.alpha_composite(big, (30, boss.height - 6))
    line = sheet.height - 34
    top, foot = [], []
    for k in range(25):
        x = 10 + k * (sheet.width - 20) / 24
        wave = (k * 37 % 11) - 5
        top.append((x, line - 9 + wave))
        foot.append((x, line + 9 + (k * 53 % 9) - 4))
    ImageDraw.Draw(sheet).polygon(top + foot[::-1], fill=RED)
    slant, climb = 0.16, 0.11
    rise = int(sheet.width * climb)
    lean = int(sheet.height * slant)
    wide = sheet.width + lean
    high = sheet.height + rise
    # Output point -> the sheet's: undo the climb, then the slant.
    a = 1.0 / (1.0 + slant * climb)
    sheet = sheet.transform((wide, high), Image.Transform.AFFINE,
                            (a, a * slant, -lean * a - rise * slant * a,
                             climb * a, a, -rise * a), Image.Resampling.BICUBIC)
    shade = Image.new("RGBA", sheet.size, (0, 0, 0, 255))
    shade.putalpha(sheet.getchannel("A").point(lambda v: int(v * 0.55)).filter(ImageFilter.GaussianBlur(5)))
    out = Image.new("RGBA", (wide + 24, high + 24), (0, 0, 0, 0))
    out.alpha_composite(shade, (14, 14))
    out.alpha_composite(sheet, (4, 4))
    return out.crop(out.getbbox())


if __name__ == "__main__":
    for look, name in NAMES.items():
        title(name).save(LOOKS + look + "_title.png")
        picture = Image.open(LOOKS + look + ".png").convert("RGBA")
        outlined(picture, 7).save(LOOKS + look + ".png")
    for page, looks in PAGES.items():
        # Its three looks side by side, the first in front.
        sheet = Image.new("RGBA", (780, 408), (0, 0, 0, 0))
        for look, x in zip(looks[1:] + looks[:1], [0, 372, 186]):
            picture = Image.open(LOOKS + look + ".png").resize((408, 408), Image.Resampling.LANCZOS)
            sheet.alpha_composite(picture, (x, 0))
        sheet.save(BOOK % page)
    Image.open(LOOKS + "soul_caller.png").resize((512, 512), Image.Resampling.LANCZOS).save(BOOK % "necromancer")
    # His splash is comic art of his own.
    os.remove(LOOKS + "soul_caller.png")

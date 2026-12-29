"""Letters the names of the dark point's and the Inferno's bosses for their entrances, as finish_pictures.py does those of campaign 1.
Run it from the project's folder:  python tools/boss_looks/demon_titles.py"""
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import finish_pictures as letters

OUT = "ui/screens/bulwark_intro/"
NAMES = {"demon": {
    "black_dragon": "HẮC LONG", "brood_queen": "LONG HẬU", "abyss_duelist": "KIẾM QUỶ", "shadow_dragon": "ẢNH LONG",
    "sacrifice_hierophant": "HUYẾT TẾ SƯ", "chained_dragon": "XÍCH LONG", "demon_lord": "CHÚA QUỶ",
}, "inferno": {
    "vac_lua": "VẠC LỬA", "hoa_son": "HỎA SƠN", "thiet_quyen": "THIẾT QUYỀN", "xich_kiem": "XÍCH KIẾM", "tan_ky": "TÀN KỲ",
    "viem_long": "VIÊM LONG",
}}
WIDEST = 1200

if __name__ == "__main__":
    # A folder's name after the command letters that map's alone.
    for folder in sys.argv[1:] or NAMES:
        os.makedirs(OUT + folder, exist_ok=True)
        for boss, name in NAMES[folder].items():
            picture = letters.title(name)
            if picture.width > WIDEST:
                picture = picture.resize((WIDEST, round(picture.height * WIDEST / picture.width)), Image.Resampling.LANCZOS)
            picture.save("%s%s/%s_title.png" % (OUT, folder, boss))

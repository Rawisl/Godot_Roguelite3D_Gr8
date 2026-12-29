"""Joins the surfaces of a skinned model into one, its pictures laid side by side on one sheet.

The renderer moves the body of a unit once for each surface, and once more for each of its shape keys that is at
work, so a monster of three surfaces and three shapes (the spore fiend) cost as much as ten of the others. Nothing
of how it looks or moves changes. build_inferno_monsters.py does this as it builds; by itself it is for a model
that is already built:

    python tools/art/join_surfaces.py contents/assets/characters/inferno_monsters/spore_fiend.glb

Needs numpy and Pillow.
"""
import io
import sys

import numpy as np
from PIL import Image

from glb_tools import Glb

# Pixels of its own picture kept round each part, so nothing bleeds in from the next.
MARGIN = 8
# The renderer's compressed pictures are made of blocks of this many pixels.
BLOCK = 4


def picture(glb, texture):
    source = glb.g["textures"][texture["index"]]["source"]
    return Image.open(io.BytesIO(glb.image(source))).convert("RGB")


def packed(sheet):
    out = io.BytesIO()
    sheet.save(out, "JPEG", quality=96, subsampling=0)
    return out.getvalue()


def join(glb):
    """The one mesh of glb becomes one surface with one material, that of the surface that glows."""
    g = glb.g
    primitives = g["meshes"][0]["primitives"]
    if len(g["meshes"]) != 1 or len(primitives) < 2:
        return glb
    first = primitives[0]
    for other in primitives[1:]:
        if other["attributes"] != first["attributes"] or other.get("targets") != first.get("targets"):
            raise ValueError("the surfaces do not share their points")
    uv = glb.floats(first["attributes"]["TEXCOORD_0"]).copy()
    parts, taken = [], np.zeros(len(uv), bool)
    for primitive in primitives:
        index = glb.acc(primitive["indices"]).ravel().astype(int)
        used = np.unique(index)
        if taken[used].any():
            raise ValueError("a point belongs to two surfaces")
        taken[used] = True
        material = g["materials"][primitive["material"]]
        base = picture(glb, material["pbrMetallicRoughness"]["baseColorTexture"])
        size = np.array(base.size)
        low = np.maximum(np.floor(uv[used].min(0) * size).astype(int) - MARGIN, 0)
        high = np.minimum(np.ceil(uv[used].max(0) * size).astype(int) + MARGIN, size)
        glow = picture(glb, material["emissiveTexture"]).resize(base.size) if "emissiveTexture" in material else None
        parts.append((index, used, base, glow, low, high, material))
    # In a row, the tallest first.
    row = sorted(parts, key=lambda part: part[4][1] - part[5][1])
    width, height, places = 0, 0, []
    for part in row:
        places.append(width)
        width += int(part[5][0] - part[4][0])
        height = max(height, int(part[5][1] - part[4][1]))
    width, height = (-(-side // BLOCK) * BLOCK for side in (width, height))
    painted, glowing = Image.new("RGB", (width, height)), Image.new("RGB", (width, height))
    for (_, used, base, glow, low, high, _), x in zip(row, places):
        box = (*low.tolist(), *high.tolist())
        painted.paste(base.crop(box), (x, 0))
        if glow is not None:
            glowing.paste(glow.crop(box), (x, 0))
        uv[used] = (uv[used] * base.size - low + (x, 0)) / (width, height)
    lit = next((part[6] for part in parts if part[3] is not None), parts[0][6])
    material = {**lit, "name": "painted"}
    material["pbrMetallicRoughness"] = {**lit["pbrMetallicRoughness"], "baseColorTexture": {"index": 0}}
    sampler = {k: v for k, v in g["textures"][0].items() if k == "sampler"}
    g["textures"] = [{**sampler, "source": 0}]
    g["images"] = [{"name": "painted"}]
    glb.images = {0: packed(painted)}
    if "emissiveTexture" in lit:
        material["emissiveTexture"] = {"index": 1}
        g["textures"].append({**sampler, "source": 1})
        g["images"].append({"name": "glow"})
        glb.images[1] = packed(glowing.resize((width // 2, height // 2), Image.Resampling.LANCZOS))
    g["materials"] = [material]
    first["attributes"]["TEXCOORD_0"] = glb.add(uv, 5126, "VEC2")
    first["indices"] = glb.add(np.concatenate([part[0] for part in parts]), 5123, "SCALAR")
    first["material"] = 0
    g["meshes"][0]["primitives"] = [first]
    return glb


if __name__ == "__main__":
    for path in sys.argv[1:] or sys.exit(__doc__):
        join(Glb(path)).save(path)

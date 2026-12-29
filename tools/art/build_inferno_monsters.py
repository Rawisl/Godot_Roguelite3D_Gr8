"""Builds the Inferno map's monster models. Most come from downloaded CC-BY originals, with their
textures turned to the map's colours and a skeleton for the ones that had none. The crab, the lava
elemental, the dragon, the beetle and the wasp keep their own meshes and get textures painted by
rule (handpaint.py); the ember golem, which keeps its original head, chest and feet with new parts around
them, is painted the same way. All get the same four clips (idle,
walk, attack, death), stand on the origin, face +Z and have a chosen size. The forge knight is
so far a look only: it keeps its own painted picture, turned to fire, and has no skeleton or clips.

The originals are not kept in the project; their pages are listed in CREDITS.md.
Needs numpy and ffmpeg. Run from the project root:
    python tools/art/build_inferno_monsters.py <folder with the downloaded .glb files>
"""
import copy
import os
import subprocess
import sys

from types import SimpleNamespace

import numpy as np

from glb_tools import Glb, axis_quat, mat_quat, quat_mat, quat_mul, sample, slerp
import dragon
import dragon_anims
import dragon_stand
from decimate import decimate
from handpaint import atlas, cells, edge_lines, grad, mix, noise, sharp_edges, soften, srgb, stick_eyes
from handpaint import paint as hand_paint
from join_surfaces import join
from lowpoly import Sculpt

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "contents", "assets", "characters", "inferno_monsters")
FPS = 30
TAU = np.pi * 2


# ---------------------------------------------------------------- colour
def rgb(code):
    return [int(code[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]


# A few ramps from shadow to light, so the whole set reads as one family.
BASALT = [(0.0, "0c0909"), (0.35, "221a19"), (0.68, "43332f"), (1.0, "8a7268")]
CHAR = [(0.0, "0e0808"), (0.35, "2a1211"), (0.68, "581c14"), (1.0, "c4592a")]
CRIMSON = [(0.0, "170304"), (0.35, "530b0a"), (0.68, "a81e10"), (1.0, "ff7040")]
EMBER = [(0.0, "3a0b02"), (0.35, "9a2606"), (0.68, "e8560c"), (1.0, "ffc04a")]
ASH = [(0.0, "181314"), (0.45, "4a3f3c"), (1.0, "c2b2a4")]
LAVA = [(0.0, "b32204"), (0.5, "f5600a"), (1.0, "ffd35a")]
# Paler stone, so the biggest ones stand out from the map's dark ground.
SLAG = [(0.0, "1b1211"), (0.35, "46332e"), (0.68, "826156"), (1.0, "cdb09c")]


def ramp(stops, value):
    xs = [s[0] for s in stops]
    colours = np.array([rgb(s[1]) for s in stops])
    return np.stack([np.interp(value, xs, colours[:, c]) for c in range(3)], axis=-1)


def hsv(colour):
    high = colour.max(axis=-1)
    low = colour.min(axis=-1)
    chroma = high - low
    safe = np.where(chroma == 0, 1, chroma)
    r, g, b = colour[..., 0], colour[..., 1], colour[..., 2]
    hue = np.where(high == r, ((g - b) / safe) % 6,
                   np.where(high == g, (b - r) / safe + 2, (r - g) / safe + 4)) * 60
    return hue, np.where(high == 0, 0, chroma / np.where(high == 0, 1, high)), high


def luma(colour):
    return colour @ np.array([0.299, 0.587, 0.114])


def within(value, low, high, soft):
    return np.clip((value - low) / soft + 0.5, 0, 1) * np.clip((high - value) / soft + 0.5, 0, 1)


def stretched(colour):
    """The brightness, spread over 0..1 by the texture's own darkest and lightest painted parts."""
    light = luma(colour)
    painted = light[light > 0.03]
    if painted.size == 0:
        return light
    low, high = np.percentile(painted, [2, 98])
    return np.clip((light - low) / max(high - low, 1e-3), 0, 1)


def paint(colour, stops, mask=None):
    out = ramp(stops, stretched(colour))
    if mask is None:
        return out
    return colour + (out - colour) * mask[..., None]


def blur(value, radius):
    for axis in (0, 1):
        pad = [(radius + 1, radius) if a == axis else (0, 0) for a in (0, 1)]
        total = np.cumsum(np.pad(value, pad, mode="edge"), axis=axis)
        size = 2 * radius + 1
        length = value.shape[axis]
        upper = np.take(total, range(size, size + length), axis=axis)
        lower = np.take(total, range(0, length), axis=axis)
        value = (upper - lower) / size
    return value


def cracks(colour, depth=0.72):
    """The dark seams painted between the stones, 0..1."""
    light = luma(colour)
    around = blur(light, max(3, light.shape[0] // 90))
    seam = np.clip((depth - light / np.maximum(around, 1e-3)) / 0.22, 0, 1)
    return seam * np.clip((around - 0.08) / 0.08, 0, 1)


def is_blue(colour):
    hue, sat, _ = hsv(colour)
    return within(hue, 170, 285, 14) * np.clip((sat - 0.16) / 0.14, 0, 1)


def is_glow(colour):
    hue, sat, value = hsv(colour)
    return within(hue, 5, 60, 8) * np.clip((sat - 0.55) / 0.15, 0, 1) * np.clip((value - 0.55) / 0.15, 0, 1)


def rocks(c):
    return paint(c, BASALT, 1 - is_glow(c))


def lava_seams(c):
    glow = is_glow(c)[..., None]
    return ramp(LAVA, stretched(c)) * cracks(c)[..., None] * (1 - glow) + c * glow


def golem_skin(c):
    out = rocks(c)
    seam = cracks(c)[..., None] * (1 - is_glow(c))[..., None]
    return out + (ramp(LAVA, stretched(c)) - out) * seam


# Its armour gone, the stone itself runs hot: red plates with white-gold seams.
MOLTEN = [(0.0, "150201"), (0.35, "480c07"), (0.68, "94200a"), (1.0, "dc5a12")]


def molten_skin(c):
    keep = is_glow(c)[..., None]
    out = paint(c, MOLTEN, 1 - is_glow(c))
    seam = cracks(c, 0.86)[..., None] * (1 - keep)
    return out + (ramp([(0.0, "ffb21e"), (1.0, "fff3b8")], stretched(c)) - out) * seam


def brute_skin(c):
    seam = cracks(c, 0.86)[..., None]
    out = paint(c, SLAG)
    return out + (ramp(LAVA, stretched(c)) - out) * seam


def brute_glow(c):
    return ramp(LAVA, stretched(c)) * cracks(c, 0.86)[..., None]


def wolf(c):
    hue, sat, value = hsv(c)
    red = (within(hue, -30, 25, 8) + within(hue, 335, 390, 8)) * np.clip((sat - 0.45) / 0.15, 0, 1)
    bright = np.clip((value - 0.72) / 0.1, 0, 1) * np.clip((0.35 - sat) / 0.1, 0, 1)
    return paint(c, [(0.0, "0b0707"), (0.35, "231818"), (0.68, "4a2f29"), (1.0, "a96a4c")], 1 - np.clip(red + bright, 0, 1))


# The map's own colours, set against its dark red-brown ground: a burnt-orange cap over a stalk
# pale as ash, bone spines, and spots the yellow of brimstone.
CAP = [(0.0, "2a0a05"), (0.4, "712008"), (0.72, "b84812"), (1.0, "e8872e")]
STALK = [(0.0, "2a2120"), (0.4, "63554e"), (0.72, "998875"), (1.0, "cdbc9e")]
SPINE = [(0.0, "1e1210"), (0.35, "57342a"), (0.7, "ae8a68"), (1.0, "e6d4b0")]
SPOT = "ffd23e"


def shade(c, low=0.08, high=0.62):
    return np.clip((luma(c) - low) / (high - low), 0, 1)


def spots(c):
    return np.clip((luma(c) - 0.56) / 0.12, 0, 1)


def mushroom_cap(c):
    out = ramp(CAP, shade(c))
    return out + (ramp([(0.0, SPOT), (1.0, "fff0b0")], shade(c, 0.6, 0.95)) - out) * spots(c)[..., None]


def mushroom_stalk(c):
    hue, sat, value = hsv(c)
    eyes = within(hue, 35, 70, 8) * np.clip((sat - 0.6) / 0.15, 0, 1) * np.clip((value - 0.7) / 0.1, 0, 1)
    # A dark socket round each eye, or the yellow is lost on the pale stalk.
    socket = np.clip(blur(eyes, 14) * 4.0, 0, 1) * (1 - eyes)
    out = ramp(STALK, shade(c, 0.06, 0.42))
    out = out + (np.array(srgb("22100c")) - out) * socket[..., None]
    return out + (c - out) * eyes[..., None]


def mushroom_parts(glb):
    """Cap, stalk and spines each with a painting of their own, from the one picture."""
    first = glb.g["materials"][0]
    picture = glb.g["textures"][first["pbrMetallicRoughness"]["baseColorTexture"]["index"]]
    original = image_of(glb, first["pbrMetallicRoughness"]["baseColorTexture"])
    source = glb.image(original)

    def painted(name, function):
        pixels = decode(source)
        pixels[..., :3] = function(pixels[..., :3])
        pixels[..., 3] = 1.0
        glb.g["images"].append({"name": name})
        glb.images[len(glb.g["images"]) - 1] = encode(pixels, False)
        glb.g["textures"].append(dict(picture, source=len(glb.g["images"]) - 1))
        return {"index": len(glb.g["textures"]) - 1}

    looks = [("cap", mushroom_cap), ("stalk", mushroom_stalk), ("spine", lambda c: ramp(SPINE, shade(c)))]
    materials = [0]
    for name, function in looks[1:]:
        material = copy.deepcopy(first)
        material["name"] = name
        material["pbrMetallicRoughness"]["baseColorTexture"] = painted("painted_" + name, function)
        materials.append(len(glb.g["materials"]))
        glb.g["materials"].append(material)
    # The cap takes the first place, so no picture is left in the file that nothing wears.
    first["name"] = "cap"
    pixels = decode(source)
    pixels[..., :3] = looks[0][1](pixels[..., :3])
    glb.images[original] = encode(pixels, False)
    # The spots give off a light of their own.
    cap = glb.g["materials"][materials[0]]
    cap["emissiveTexture"] = painted("glow_cap", lambda c: np.array(srgb(SPOT)) * spots(c)[..., None])
    cap["emissiveFactor"] = [0.8, 0.8, 0.8]
    for mesh in glb.g["meshes"]:
        split = []
        for primitive in mesh["primitives"]:
            positions = glb.acc(primitive["attributes"]["POSITION"])
            triangles = glb.acc(primitive["indices"])[:, 0].astype(int).reshape(-1, 3)
            labels = np.asarray(loose_parts(positions, triangles))
            sizes = {label: int((labels == label).sum()) for label in np.unique(labels)}
            body = sorted(sizes, key=sizes.get, reverse=True)[:2]
            # Of the two big pieces the higher one is the cap; all the rest are spines.
            top, bottom = sorted(body, key=lambda label: -positions[labels == label, 1].mean())
            kind = np.where(labels == top, 0, np.where(labels == bottom, 1, 2))
            for index, material in enumerate(materials):
                picked = triangles[kind[triangles[:, 0]] == index]
                split.append(dict(primitive, material=material,
                                  indices=glb.add(picked.reshape(-1, 1).astype(np.uint32), 5125, "SCALAR")))
        mesh["primitives"] = split


def image_size(data):
    if data[:4] == b"\x89PNG":
        return int.from_bytes(data[16:20], "big"), int.from_bytes(data[20:24], "big")
    i = 2
    while i < len(data) - 9:
        marker = data[i + 1]
        if 0xC0 <= marker <= 0xC3:
            return int.from_bytes(data[i + 7:i + 9], "big"), int.from_bytes(data[i + 5:i + 7], "big")
        i += 2 + int.from_bytes(data[i + 2:i + 4], "big")
    raise ValueError("unknown image")


def decode(data):
    width, height = image_size(data)
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", "-", "-f", "rawvideo", "-pix_fmt", "rgba", "-"],
                         input=data, check=True, capture_output=True).stdout
    return np.frombuffer(raw, np.uint8).reshape(height, width, 4).astype(float) / 255.0


def encode(pixels, png):
    data = (np.clip(pixels, 0, 1) * 255 + 0.5).astype(np.uint8)
    height, width = data.shape[:2]
    codec = ["-c:v", "png"] if png else ["-c:v", "mjpeg", "-q:v", "3"]
    return subprocess.run(["ffmpeg", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgba", "-s",
                           "%dx%d" % (width, height), "-i", "-", "-frames:v", "1", *codec, "-f", "image2pipe", "-"],
                          input=data.tobytes(), check=True, capture_output=True).stdout


def image_of(glb, reference):
    return glb.g["textures"][reference["index"]]["source"]


def retexture(glb, material, function, slot="base"):
    """Repaints the image of one material. Each image is painted once however many use it."""
    m = glb.g["materials"][material]
    reference = m["pbrMetallicRoughness"]["baseColorTexture"] if slot == "base" else m["emissiveTexture"]
    index = image_of(glb, reference)
    data = glb.image(index)
    pixels = decode(data)
    pixels[..., :3] = function(pixels[..., :3])
    glb.images[index] = encode(pixels, data[:4] == b"\x89PNG")


def new_texture(glb, material, function):
    """A texture of its own for one slot, painted from the material's base picture as it was."""
    reference = glb.g["materials"][material]["pbrMetallicRoughness"]["baseColorTexture"]
    source = image_of(glb, reference)
    pixels = decode(glb.image(source))
    pixels[..., :3] = function(pixels[..., :3])
    pixels[..., 3] = 1.0
    glb.g["images"].append({"name": "glow"})
    index = len(glb.g["images"]) - 1
    glb.images[index] = encode(pixels, False)
    texture = dict(glb.g["textures"][reference["index"]])
    texture["source"] = index
    glb.g["textures"].append(texture)
    return {"index": len(glb.g["textures"]) - 1}


# ---------------------------------------------------------------- rigging
def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def loose_parts(positions, triangles):
    """A label per vertex, the same for all vertices of one connected piece."""
    key = np.round(positions / (np.ptp(positions, axis=0).max() * 1e-4)).astype(np.int64)
    _, joined = np.unique(key, axis=0, return_inverse=True)
    joined = joined.ravel()
    parent = np.arange(joined.max() + 1)

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for triangle in triangles:
        first = find(joined[triangle[0]])
        for vertex in triangle[1:]:
            parent[find(joined[vertex])] = first
    return np.array([find(j) for j in joined])


def rig(glb, bones, weigh, only=None):
    """Gives a still model a skeleton. bones is a list of (name, parent, position in model space);
    weigh(positions, parts, mesh name) returns {bone: weight per vertex}. The mesh is baked to
    model space and bound to bones that are not turned, so clips rotate them about model axes."""
    worlds = glb.worlds(glb.pose())
    baked = []
    for ni, node in enumerate(glb.g["nodes"]):
        if "mesh" not in node or (only is not None and ni not in only):
            continue
        mesh = copy.deepcopy(glb.g["meshes"][node["mesh"]])
        world = worlds[ni]
        turn = np.linalg.inv(world[:3, :3]).T
        for primitive in mesh["primitives"]:
            attributes = primitive["attributes"]
            positions = glb.floats(attributes["POSITION"]) @ world[:3, :3].T + world[:3, 3]
            attributes["POSITION"] = glb.add(positions, 5126, "VEC3", True)
            if "NORMAL" in attributes:
                normals = glb.floats(attributes["NORMAL"]) @ turn.T
                normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
                attributes["NORMAL"] = glb.add(normals, 5126, "VEC3")
            attributes.pop("TANGENT", None)
            count = len(positions)
            triangles = glb.acc(primitive["indices"])[:, 0].astype(int).reshape(-1, 3) \
                if "indices" in primitive else np.arange(count).reshape(-1, 3)
            weights = weigh(positions, loose_parts(positions, triangles), node.get("name", ""))
            table = np.zeros((count, len(bones)))
            for name, value in weights.items():
                table[:, [b[0] for b in bones].index(name)] += np.broadcast_to(value, count)
            picks = np.argsort(-table, axis=1)[:, :4]
            chosen = np.take_along_axis(table, picks, axis=1)
            chosen /= chosen.sum(axis=1, keepdims=True)
            picks = np.where(chosen > 0, picks, 0)
            picks = np.pad(picks, ((0, 0), (0, 4 - picks.shape[1])))
            chosen = np.pad(chosen, ((0, 0), (0, 4 - chosen.shape[1])))
            attributes["JOINTS_0"] = glb.add(picks, 5123, "VEC4")
            attributes["WEIGHTS_0"] = glb.add(chosen, 5126, "VEC4")
        baked.append((node.get("name", "mesh"), mesh))

    glb.g["meshes"] = [m for _, m in baked]
    nodes = []
    names = [b[0] for b in bones]
    for name, parent, position in bones:
        base = np.array(bones[names.index(parent)][2], float) if parent else np.zeros(3)
        nodes.append({"name": name, "translation": (np.array(position, float) - base).tolist()})
    for i, (name, parent, _) in enumerate(bones):
        if parent:
            nodes[names.index(parent)].setdefault("children", []).append(i)
    binds = []
    for _, _, position in bones:
        m = np.eye(4)
        m[:3, 3] = -np.array(position, float)
        binds.append(m.T.ravel())
    glb.g["skins"] = [{"joints": list(range(len(bones))), "skeleton": 0,
                       "inverseBindMatrices": glb.add(binds, 5126, "MAT4")}]
    roots = [0]
    for i, (name, _) in enumerate(baked):
        nodes.append({"name": name, "mesh": i, "skin": 0})
        roots.append(len(nodes) - 1)
    glb.g["nodes"] = nodes
    glb.g["scenes"] = [{"nodes": roots}]
    glb.g["scene"] = 0
    glb.g["animations"] = []


def limbs(main, extras):
    """Shares the weight: each extra bone takes its mask, the main bone what is left."""
    out = dict(extras)
    taken = sum(extras.values()) if extras else 0
    total = np.maximum(taken, 1)
    out = {k: v / total for k, v in out.items()}
    out[main] = np.clip(1 - taken, 0, 1)
    return out


class Box:
    def __init__(self, glb, only=None):
        points = np.vstack([p for n, _, p in glb.points(glb.pose()) if only is None or n in only])
        self.low = points.min(0)
        self.size = points.max(0) - self.low

    def at(self, x, y, z):
        return self.low + self.size * np.array([x, y, z])

    def frac(self, positions):
        q = (positions - self.low) / self.size
        return q[:, 0], q[:, 1], q[:, 2]


def face(glb, degrees):
    """Turns a source that looks some other way down +Z, which is forward in the game. Call it
    before any bone or clip, so that theirs are the finished model's own axes."""
    roots = glb.g["scenes"][glb.g.get("scene", 0)]["nodes"]
    glb.g["nodes"].append({"name": "Face", "children": list(roots), "rotation": axis_quat("y", degrees).tolist()})
    glb.g["scenes"] = [{"nodes": [len(glb.g["nodes"]) - 1]}]
    glb.g["scene"] = 0


# ---------------------------------------------------------------- legs
def between(a, b):
    """The turn that takes direction a onto direction b by the shortest way."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    q = np.array([*np.cross(a, b), 1.0 + float(a @ b)])
    return q / np.linalg.norm(q)


class Legs:
    """Poses legs from where their paws should be rather than from their joints, so a paw on the
    ground stays there while the body moves over it."""

    def __init__(self, glb):
        self.glb = glb
        self.parents = glb.parents()

    def turn(self, pose, node, way):
        """Turns node about its own pivot by a turn in model axes."""
        worlds = self.glb.worlds(pose)
        frame = worlds[self.parents[node]] if node in self.parents else np.eye(4)
        facing = mat_quat(frame[:3, :3] / np.linalg.norm(frame[:3, :3], axis=0))
        inverse = facing * np.array([-1, -1, -1, 1])
        t, q, scale = pose[node]
        pose[node] = (t, quat_mul(quat_mul(quat_mul(inverse, way), facing), q), scale)

    def at(self, pose, node):
        return self.glb.worlds(pose)[node][:3, 3]

    def aim(self, pose, node, child, direction):
        self.turn(pose, node, between(self.at(pose, child) - self.at(pose, node), direction))

    def reach(self, pose, root, mid, end, target, pole):
        """Two bones: brings end onto target, the joint between them bending toward pole."""
        here = self.at(pose, root)
        upper = np.linalg.norm(self.at(pose, mid) - here)
        lower = np.linalg.norm(self.at(pose, end) - self.at(pose, mid))
        to = target - here
        away = np.clip(np.linalg.norm(to), abs(upper - lower) + 1e-4, (upper + lower) * 0.999)
        along = to / np.linalg.norm(to)
        cos = np.clip((upper * upper + away * away - lower * lower) / (2 * upper * away), -1, 1)
        side = pole - along * (pole @ along)
        side = side / np.linalg.norm(side)
        self.aim(pose, root, mid, along * cos + side * np.sqrt(1 - cos * cos))
        self.aim(pose, mid, end, here + along * away - self.at(pose, mid))


# ---------------------------------------------------------------- clips
class Model:
    """A loaded model and the four clips being built for it."""

    def __init__(self, glb):
        self.glb = glb
        glb.use_trs()
        self.sources = {}
        for i, a in enumerate(glb.g.get("animations", [])):
            channels = glb.channels(i)
            if channels:
                self.sources[a.get("name", str(i)).split("|")[-1]] = channels
        self.clips = {}
        self.grounded = set()
        self.stepping = {}

    def node(self, name):
        for i, n in enumerate(self.glb.g["nodes"]):
            if n.get("name", "").startswith(name):
                return i
        raise KeyError(name)

    def base(self, source=None, start=0.0, end=None):
        """The pose at u (0..1) of a stretch of an original clip, or the bind pose."""
        if source is None:
            rest = self.glb.pose()
            return lambda u: rest
        channels = self.sources[source]
        if end is None:
            end = max(c[0][-1] for c in channels.values())
        if start is None:
            start = min(c[0][0] for c in channels.values())

        def posed(u):
            return self.glb.pose(channels, start + (end - start) * u)

        # The blend shapes the same stretch moves, by node.
        posed.weights = lambda u: {node: sample(*c, start + (end - start) * u)
                                   for (node, path), c in channels.items() if path == "weights"}
        return posed

    def own(self, source):
        """A whole original clip, from its first key to its last, and how long it is."""
        channels = self.sources[source]
        start = min(c[0][0] for c in channels.values())
        end = max(c[0][-1] for c in channels.values())
        return self.base(source, start, end), end - start

    def clip(self, name, seconds, base, move=None, loop=False, close=0.0, ground=False, legs=None):
        """move(u) returns {node name or "motion": {"turn": [(axis, degrees)], "shift": (x, y, z),
        "grow": (x, y, z)}}. Turns are about model axes at the node's pivot; shifts are in metres
        of the finished model. close blends the last part of a looping stretch into its start.
        ground keeps the lowest point on the floor, so a walking body dips and rises over its legs.
        legs(u, pose, place) poses the legs after everything else; place(point, direction=False) takes
        a point, or a direction, of the floor's frame into the body's before its "motion"."""
        self.clips[name] = (seconds, base, move, loop, close)
        self.stepping.pop(name, None)
        if legs:
            self.stepping[name] = legs
        self.grounded.discard(name)
        if ground:
            self.grounded.add(name)

    def lift_clear(self, pose, motion, scale, centre, hover, stand=False):
        """Raises a falling body that would sink through the floor; with stand, also lowers one
        that would float."""
        shift, turn, grow = motion
        points = np.vstack([p for _, _, p in self.glb.points(pose)])
        placed = (points - centre) * scale + np.array([0, hover, 0])
        lowest = ((placed * grow) @ quat_mat(turn).T + shift)[:, 1].min()
        raise_by = hover - lowest if stand else max(0.0, -0.08 - lowest)
        return shift + np.array([0, raise_by, 0]), turn, grow

    def build(self, height=None, span=None, hover=0.0, centre=None, scale=None):
        glb = self.glb
        rest = glb.pose()
        first_seconds, first_base, _, _, _ = self.clips["idle"]
        if "hit" not in self.clips:
            self.clip("hit", 0.4, lambda u: first_base(0.0), flinch())
        points = np.vstack([p for _, _, p in glb.points(first_base(0.0))])
        low, high = points.min(0), points.max(0)
        size = high - low
        # Neither height, span nor scale: the size it already is.
        scale = scale or (height / size[1] if height else span / max(size[0], size[2]) if span else 1.0)
        if centre is None:
            centre = np.array([(low[0] + high[0]) / 2, low[1], (low[2] + high[2]) / 2])

        frames = {}
        for name, (seconds, base, move, loop, close) in self.clips.items():
            count = max(2, int(round(seconds * FPS)) + 1)
            poses = []
            motions = []
            for i in range(count):
                u = i / (count - 1)
                pose = list(base(u))
                if close and u > 1 - close:
                    f = smooth(1 - close, 1.0, u)
                    start = base(0.0)
                    pose = [(a[0] + (b[0] - a[0]) * f, slerp(a[1], b[1], f), a[2] + (b[2] - a[2]) * f)
                            for a, b in zip(pose, start)]
                motion = (np.zeros(3), np.array([0.0, 0, 0, 1]), np.ones(3))
                changes = move(u) if move else {}
                worlds = glb.worlds(pose)
                parents = glb.parents()
                for target, change in changes.items():
                    turn = np.array([0.0, 0, 0, 1])
                    for axis, degrees in change.get("turn", []):
                        turn = quat_mul(axis_quat(axis, degrees), turn)
                    shift = np.array(change.get("shift", (0, 0, 0)), float)
                    grow = np.array(change.get("grow", (1, 1, 1)), float)
                    if target == "motion":
                        motion = (shift, turn, grow)
                        continue
                    node = self.node(target)
                    t, q, s = pose[node]
                    frame = worlds[parents[node]] if node in parents else np.eye(4)
                    lengths = np.linalg.norm(frame[:3, :3], axis=0)
                    facing = mat_quat(frame[:3, :3] / lengths)
                    inverse = facing * np.array([-1, -1, -1, 1])
                    q = quat_mul(quat_mul(quat_mul(inverse, turn), facing), q)
                    t = t + np.linalg.inv(frame[:3, :3]) @ (shift / scale)
                    pose[node] = (t, q, s * grow)
                if name in self.stepping:
                    shift, turn, grow = motion
                    back = quat_mat(turn).T

                    def place(point, direction=False):
                        if direction:
                            return (back @ point) / grow
                        placed = (point - centre) * scale + np.array([0, hover, 0])
                        local = (back @ (placed - shift)) / grow
                        return (local - np.array([0, hover, 0])) / scale + centre

                    self.stepping[name](u, pose, place)
                if name == "death" or name in self.grounded:
                    motion = self.lift_clear(pose, motion, scale, centre, hover, name in self.grounded)
                poses.append(pose)
                motions.append(motion)
            frames[name] = (seconds, poses, motions)

        shaped = sorted({node for channels in self.sources.values() for node, path in channels if path == "weights"})
        still_shape = {}
        for node in shaped:
            mesh = glb.g["meshes"][glb.g["nodes"][node]["mesh"]]
            count = len(mesh["primitives"][0]["targets"])
            still_shape[node] = np.array(mesh.get("weights", [0.0] * count), float)

        # Every clip keys every part any clip moves, so none is left where the last clip put it.
        moving = []
        for node in range(len(glb.g["nodes"])):
            for part, path in enumerate(("translation", "rotation", "scale")):
                still = rest[node][part]
                far = max(np.abs(np.abs(pose[node][part]) - np.abs(still)).max() if part == 1 else
                          np.abs(pose[node][part] - still).max()
                          for _, poses, _ in frames.values() for pose in poses)
                if far > 1e-5 * max(1.0, np.abs(still).max()):
                    moving.append((node, part, path))

        nodes = glb.g["nodes"]
        roots = glb.g["scenes"][glb.g.get("scene", 0)]["nodes"]
        nodes.append({"name": "Fit", "children": list(roots), "scale": [scale] * 3,
                      "translation": (-centre * scale + np.array([0, hover, 0])).tolist()})
        nodes.append({"name": "Motion", "children": [len(nodes) - 1]})
        glb.g["scenes"] = [{"nodes": [len(nodes) - 1]}]
        glb.g["scene"] = 0
        motion_node = len(nodes) - 1

        animations = []
        for name, (seconds, poses, motions) in frames.items():
            loop = self.clips[name][3]
            times = glb.add(np.linspace(0, seconds, len(poses)), 5126, "SCALAR", True)
            samplers = []
            channels = []

            def track(node, path, values, kind):
                values = np.array(values)
                if path == "rotation":
                    for i in range(1, len(values)):
                        if np.dot(values[i], values[i - 1]) < 0:
                            values[i] = -values[i]
                samplers.append({"input": times, "output": glb.add(values, 5126, kind), "interpolation": "LINEAR"})
                channels.append({"sampler": len(samplers) - 1, "target": {"node": node, "path": path}})

            for node, part, path in moving:
                track(node, path, [pose[node][part] for pose in poses], "VEC4" if part == 1 else "VEC3")
            weights = getattr(self.clips[name][1], "weights", lambda u: {})
            for node in shaped:
                rows = [weights(i / (len(poses) - 1)).get(node, still_shape[node]) for i in range(len(poses))]
                track(node, "weights", np.array(rows).reshape(-1, 1), "SCALAR")
            track(motion_node, "translation", [m[0] for m in motions], "VEC3")
            track(motion_node, "rotation", [m[1] for m in motions], "VEC4")
            track(motion_node, "scale", [m[2] for m in motions], "VEC3")
            # Godot takes "-loop" off the name and loops the clip.
            animations.append({"name": name + ("-loop" if loop else ""), "samplers": samplers, "channels": channels})
        glb.g["animations"] = animations


# ---------------------------------------------------------------- whole-body moves
def wave(u, times=1.0, phase=0.0):
    return np.sin(TAU * (u * times + phase))


def rise(u, start, end):
    return float(smooth(start, end, u))


def strike(u):
    """Wind up (negative), hit (1 at the blow), settle."""
    if u < 0.4:
        return -rise(u, 0.0, 0.35)
    if u < 0.55:
        return -1 + 2 * rise(u, 0.4, 0.52)
    return 1 - rise(u, 0.62, 1.0)


def breathe(amount=0.02, bob=0.0):
    return lambda u: {"motion": {"grow": (1 - amount * 0.5 * wave(u), 1 + amount * wave(u), 1 - amount * 0.5 * wave(u)),
                                 "shift": (0, bob * wave(u), 0)}}


def stride(height, roll=4.0, lean=5.0):
    return lambda u: {"motion": {"shift": (0, height * abs(wave(u)), 0), "turn": [("z", roll * wave(u)), ("x", lean)]}}


def lunge(reach, lean=18.0, hop=0.0):
    def move(u):
        s = strike(u)
        forward = reach * max(s, 0) - reach * 0.3 * max(-s, 0)
        return {"motion": {"shift": (0, hop * max(s, 0), forward), "turn": [("x", lean * s if s > 0 else 0.6 * lean * s)]}}
    return move


def topple(half_width, height, axis="z"):
    """Falls onto its side (axis z) or its face (axis x) and stays down."""
    def move(u):
        fall = rise(u, 0.1, 0.65) ** 1.5
        bounce = 0.06 * np.sin(np.pi * np.clip((u - 0.65) / 0.2, 0, 1))
        angle = 90 * fall - 90 * bounce
        lift = half_width * np.sin(np.radians(angle))
        return {"motion": {"turn": [(axis, angle)], "shift": (0, lift, 0)}}
    return move


def both(*moves):
    """Adds several sets of moves together; "motion" entries are merged."""
    def move(u):
        out = {}
        for one in moves:
            for target, change in one(u).items():
                entry = out.setdefault(target, {})
                entry["turn"] = entry.get("turn", []) + change.get("turn", [])
                entry["shift"] = np.add(entry.get("shift", (0, 0, 0)), change.get("shift", (0, 0, 0)))
                entry["grow"] = np.multiply(entry.get("grow", (1, 1, 1)), change.get("grow", (1, 1, 1)))
        return out
    return move


# ---------------------------------------------------------------- built from shapes


# ---------------------------------------------------------------- keyframed moves
EASES = {
    "smooth": lambda t: t * t * (3 - 2 * t),
    "in": lambda t: t ** 3,
    "out": lambda t: 1 - (1 - t) ** 3,
    "back": lambda t: 1 + 2.7 * (t - 1) ** 3 + 1.7 * (t - 1) ** 2,
    "linear": lambda t: t,
}


def pose(x=0.0, y=0.0, z=0.0, at=(0, 0, 0), size=(1, 1, 1)):
    """One part at one moment: turns about the model's axes (degrees), a shift and a scale."""
    size = (size, size, size) if np.isscalar(size) else size
    return (np.array([x, y, z], float), np.array(at, float), np.array(size, float))


def keys(*frames):
    """A move through keyframes: (u, {part: pose(...)}) or (u, {...}, ease). A part a frame leaves
    out is at rest there; the ease shapes the way into that frame."""
    parts = {part for frame in frames for part in frame[1]}
    rest = pose()

    def move(u):
        i = 0
        while i < len(frames) - 2 and u > frames[i + 1][0]:
            i += 1
        first, second = frames[i], frames[i + 1]
        t = np.clip((u - first[0]) / max(second[0] - first[0], 1e-6), 0.0, 1.0)
        t = EASES[second[2] if len(second) > 2 else "smooth"](t)
        out = {}
        for part in parts:
            a, b = first[1].get(part, rest), second[1].get(part, rest)
            turn, shift, grow = [a[k] + (b[k] - a[k]) * t for k in range(3)]
            out[part] = {"turn": [(axis, float(turn[k])) for k, axis in enumerate("xyz")],
                         "shift": shift, "grow": np.maximum(grow, 0.001)}
        return out
    return move


def shiver(part, degrees, times, axis="z"):
    return lambda u: {part: {"turn": [(axis, degrees * wave(u, times))]}}


def cycled(base, times):
    """A stretch of an original clip run `times` over in one clip."""
    return lambda u: base(u * times % 1.0 if u < 1.0 else 1.0)


def flinch():
    """Every monster's answer to a blow that stops it: knocked back, squashed, and back up."""
    return keys((0.0, {}), (0.18, {"motion": pose(x=-14, at=(0, 0.02, -0.22), size=(1.12, 0.86, 1.12))}, "out"),
                (0.5, {"motion": pose(x=5, at=(0, 0, -0.08), size=(0.95, 1.08, 0.95))}), (1.0, {}, "out"))


def sides():
    return (("_L", 1.0), ("_R", -1.0))


def magma_crab(source):
    glb = Glb(source("batulabapi_el_cangrejo_samurai.glb"))
    worlds = glb.worlds(glb.pose())
    joint = {n.get("name", "").split(".")[-1].rsplit("_", 1)[0] + ("_R" if n.get("name", "")[:2] == "R." else ""):
             worlds[i][:3, 3] for i, n in enumerate(glb.g["nodes"])}

    def zone_of(face):
        part = face.bone.split(".")[-1].rsplit("_", 1)[0]
        if part.startswith("mandibula"):
            return "fang"
        if part in ("mano", "brazo"):
            return "claw"
        if part in ("antebrazo", "clavicula"):
            return "arm"
        if part.startswith(("pierna", "pelvis")):
            return "leg"
        return "belly" if face.normal[1] < -0.3 else "shell"

    def brush(t):
        x, y, z = t.p.T
        if t.zone == "shell":
            c = grad([(0.25, "6e1614"), (0.55, "b22a1c"), (0.85, "d8432a"), (1.0, "ee6a32")], t.high)
            # Magma spots on the back: a hot middle in a dark ring.
            warp = (noise(t.p, 0.06, 4) - 0.5) * 0.45
            spot = np.full(len(x), 9.0)
            for sx, sz, radius in ((0, -0.05, 0.1), (-0.15, -0.24, 0.072), (0.15, -0.24, 0.072), (0.01, -0.47, 0.085),
                                   (-0.11, 0.14, 0.05), (0.11, 0.14, 0.05), (-0.01, -0.72, 0.06)):
                spot = np.minimum(spot, np.hypot(x - sx, z - sz) / radius + warp)
            spot = np.where(t.n[:, 1] > 0.15, spot, 9.0)
            c = mix(c, srgb("4c0e10"), np.clip((1.55 - spot) / 0.25, 0, 1) * 0.85)
            hot = grad([(0.0, "ffe680"), (0.5, "ff9a22"), (1.0, "d8401a")], spot)
            inside = np.clip((1.05 - spot) / 0.12, 0, 1)
            return mix(c, hot, inside), hot * (inside * np.clip(1.15 - spot, 0, 1))[:, None]
        if t.zone == "belly":
            c = grad([(0.0, "c4582a"), (1.0, "f7a552")], noise(t.p, 0.12, 2))
            return mix(c, srgb("8a2c18"), np.clip(1 - np.abs((z / 0.13) % 1 - 0.5) / 0.09, 0, 1) * 0.8), None
        if t.zone == "claw":
            side = np.where((x < 0)[:, None], joint["brazo_R"], joint["brazo"])
            along = np.linalg.norm(t.p - side, axis=1) / 0.62 + (noise(t.p, 0.05, 6) - 0.5) * 0.16
            c = grad([(0.05, "8a1c16"), (0.3, "c83a22"), (0.55, "f4702a"), (0.8, "ffac42"), (1.0, "ffe6a0")], along)
            return c, c * (np.clip((along - 0.75) / 0.25, 0, 1) * 0.45)[:, None]
        if t.zone == "arm":
            return grad([(0.0, "571210"), (0.6, "962418"), (1.0, "c8452a")], t.high * 1.3), None
        if t.zone == "leg":
            out = np.clip((np.abs(x) - 0.2) / 1.6, 0, 1)
            c = grad([(0.0, "c43a22"), (0.3, "9c281a"), (0.55, "641814"), (0.8, "4a1214"), (1.0, "8a4a30")], out)
            # A warm bead at each knee and a pale point at each foot.
            knee = np.clip(1 - np.abs(np.abs(x) - 0.63) / 0.09, 0, 1)
            c = mix(c, srgb("f07a30"), knee)
            return mix(c, srgb("f6dfae"), np.clip((0.1 - y) / 0.07, 0, 1)), None
        return grad([(0.0, "fff0c8"), (1.0, "c4905a")], np.clip((0.62 - z) / 0.22, 0, 1)), None

    hand_paint(glb, zone_of, brush, encode)
    model = Model(glb)
    take = "BatulabapiEsqueletoAction"
    model.clip("idle", 1.6, model.base(take, 0.05, 1.6), loop=True, close=0.2)
    model.clip("walk", 0.9, model.base(take, 2.4, 3.6), loop=True, close=0.25)
    model.clip("attack", 1.0, model.base(take, 5.6, 6.9), lunge(0.35, 8))
    model.clip("death", 1.2, model.base(take, 6.6, 7.5),
               lambda u: {"motion": {"turn": [("z", 14 * rise(u, 0.4, 0.9))], "shift": (0, -0.12 * rise(u, 0.4, 0.9), 0)}})
    claws = ("L.brazo", "R.brazo")
    hands = ("L.mano", "R.mano")

    def pincers(raise_=0.0, wide=0.0, snap=0.0):
        """Both claws: lifted, spread apart (negative closes them), and the hands clamped."""
        return {claws[0]: pose(x=-raise_, y=wide), claws[1]: pose(x=-raise_, y=-wide),
                hands[0]: pose(y=-snap), hands[1]: pose(y=snap)}

    crouch = {"motion": pose(x=-27, at=(0, 0.3, -0.45), size=(1.04, 1.04, 1.04)), **pincers(58, 56, -26)}
    model.clip("grab_windup", 0.7, model.base(take, 0.05, 0.9), keys((0.0, {}), (0.55, crouch, "out"), (1.0, crouch)))
    model.clip("grab_lunge", 0.35, model.base(take, 0.05, 0.5), keys(
        (0.0, crouch), (0.5, {"motion": pose(x=14, at=(0, 0.12, 0.3)), **pincers(16, 26, -10)}, "out"),
        (1.0, {"motion": pose(x=8, at=(0, 0, 0.15)), **pincers(8, -30, 30)}, "in")))
    model.clip("hold", 0.8, model.base(take, 0.05, 0.9), lambda u: {
        "motion": {"turn": [("x", 6), ("z", 4 * wave(u, 3))], "shift": (0, 0.03 * abs(wave(u, 3)), 0.15)},
        claws[0]: {"turn": [("x", -8), ("y", -26 - 8 * wave(u, 2))]},
        claws[1]: {"turn": [("x", -8), ("y", 26 + 8 * wave(u, 2))]},
        hands[0]: {"turn": [("y", -26 - 10 * wave(u, 4))]}, hands[1]: {"turn": [("y", 26 + 10 * wave(u, 4))]}}, True)
    model.clip("release", 0.6, model.base(take, 0.05, 0.9), keys(
        (0.0, {"motion": pose(x=8), **pincers(8, -30, 30)}),
        (0.3, {"motion": pose(x=-18, at=(0, 0.14, -0.4)), **pincers(40, 62, -20)}, "out"), (1.0, {})))
    model.clip("attack", 1.0, model.base(take, 0.05, 0.9), keys(
        (0.0, {}), (0.34, {"motion": pose(x=-8, y=12, at=(0, 0, -0.12)), claws[1]: pose(x=-62, y=-40), hands[1]: pose(y=-24),
                           claws[0]: pose(x=-10, y=14)}),
        (0.52, {"motion": pose(x=11, y=-14, at=(0, 0, 0.32)), claws[1]: pose(x=-6, y=42), hands[1]: pose(y=34),
                claws[0]: pose(x=-22, y=26)}, "in"),
        (0.7, {"motion": pose(x=6, y=-7, at=(0, 0, 0.18)), claws[1]: pose(y=22)}, "out"), (1.0, {})))
    model.build(span=2.6)
    return model.glb


def part_triangles(path):
    """The loose pieces of a rigged source model: the faces that follow each of its bones."""
    glb = Glb(path)
    names = [glb.g["nodes"][j]["name"] for j in glb.g["skins"][0]["joints"]]
    out = {}
    for ni, pi, points in glb.points(glb.pose()):
        primitive = glb.g["meshes"][glb.g["nodes"][ni]["mesh"]]["primitives"][pi]
        joints = glb.acc(primitive["attributes"]["JOINTS_0"]).astype(int)
        weights = glb.floats(primitive["attributes"]["WEIGHTS_0"])
        bone = joints[np.arange(len(joints)), weights.argmax(1)]
        indices = glb.acc(primitive["indices"])[:, 0].astype(int).reshape(-1, 3)
        material = glb.g["materials"][primitive["material"]]["name"]
        for triangle in indices:
            out.setdefault((material, names[bone[triangle[0]]].rsplit("_", 1)[0]), []).append(points[triangle])
    return out


def fist(s, bone, x):
    """One of the ember golem's boulder fists, on the side x."""
    s.blob(bone, (1.02 * x, 0.82, 0.1), (0.38, 0.36, 0.38), "a47466", rough=0.1)
    for k in (-1, 0, 1):
        s.blob(bone, (1.02 * x + 0.2 * k, 0.72, 0.45), (0.11, 0.12, 0.12), "b87c60", detail=0)


def ember_golem(source):
    """The horned floating golem: its own head, chest and feet, given boulder fists, shoulders,
    bone horn tips and a lava heart."""
    pieces = part_triangles(source("rock_golem.glb"))
    s = Sculpt(23)
    s.bone("torso", None, (0, 1.1, 0))
    s.bone("head", "torso", (0, 2.1, 0))
    s.bone("arm_L", "torso", (0.85, 1.2, 0))
    s.bone("arm_R", "torso", (-0.85, 1.2, 0))
    s.bone("leg_L", None, (0.5, 0.3, 0))
    s.bone("leg_R", None, (-0.5, 0.3, 0))
    # The fists are parts of their own: the golem throws them.
    s.bone("fist_L", "arm_L", (1.02, 0.82, 0.1))
    s.bone("fist_R", "arm_R", (-1.02, 0.82, 0.1))

    horns = lambda at: "f2d9ae" if abs(at[0]) > 0.62 and at[1] > 2.55 else "a47466"
    s.triangles("head", pieces[("Rock", "Head")], horns)
    s.triangles("head", pieces[("glow", "Head")], "ffffff", "eye")
    s.triangles("torso", pieces[("Rock", "Torso")], "92655a")
    s.triangles("leg_L", pieces[("Rock", "LeftLeg")], "92655a")
    s.triangles("leg_R", pieces[("Rock", "RightLeg")], "92655a")

    s.blob("torso", (0, 1.12, 0.42), (0.19, 0.24, 0.13), material="lava", detail=0, rough=0)
    for at, size in (((-0.27, 1.34, 0.36), (0.17, 0.11, 0.12)), ((0.27, 1.34, 0.36), (0.17, 0.11, 0.12)),
                     ((0.0, 0.84, 0.36), (0.22, 0.1, 0.12))):
        s.blob("torso", at, size, "6c443e", detail=0)
    s.blob("torso", (0, 1.7, 0), (0.17, 0.11, 0.17), material="lava", detail=0)
    s.blob("torso", (0, 0.44, 0), (0.13, 0.09, 0.13), material="lava", detail=0)
    for x, y in ((-0.22, 1.45), (0.2, 1.2)):
        s.spike("torso", (x, y, -0.3), (x * 1.8, y + 0.45, -0.72), 0.17, "6c443e", sides=5)
    for suffix, x in sides():
        arm = "arm" + suffix
        s.blob(arm, (0.8 * x, 1.62, -0.02), (0.36, 0.3, 0.36), "b87c60")
        s.spike(arm, (0.92 * x, 1.78, -0.04), (1.2 * x, 2.18, -0.12), 0.14, "f2d9ae")
        s.blob(arm, (0.96 * x, 1.2, 0.02), (0.12, 0.12, 0.12), material="lava", detail=0)
        fist(s, "fist" + suffix, x)

    glb = s.glb()

    def zone_of(face):
        if face.material == "eye":
            return "eye"
        if face.material == "lava":
            return "glow_lava"
        x, y = abs(face.at[0]), face.at[1]
        if face.bone == "head":
            return "horn" if x > 0.62 and y > 2.55 else "head"
        if face.bone.startswith(("arm", "fist")):
            if y > 1.93:
                return "horn"
            return "shoulder" if y > 1.3 else "fist"
        return "leg" if face.bone.startswith("leg") else "torso"

    def brush(t):
        size = t.scale
        x, y, z = t.p.T
        if t.zone == "eye":
            slit = np.abs(x)
            c = grad([(0.0, "c22c00"), (0.018, "ff9a00"), (0.05, "ffe030"), (0.11, "fff8a0")], slit)
            return c * 0.15, c
        if t.zone == "glow_lava":
            c = grad([(0.2, "e8400a"), (0.5, "ff9416"), (0.85, "ffe46a")], noise(t.p, size * 0.05, 31))
            return c * 0.15, c
        if t.zone == "horn":
            # Bone, darker at the root, with growth rings.
            c = grad([(1.75, "7a4a34"), (2.2, "d8a870"), (2.6, "a8744c"), (2.9, "e8c48c"), (3.2, "fff0c8")], y)
            return mix(c, srgb("6a3a28"), np.clip(1 - np.abs((y / 0.13) % 1 - 0.5) / 0.14, 0, 1) * 0.4), None
        stops = {"head": [(0.55, "3c2628"), (0.75, "64423a"), (1.0, "94644c")],
                 "torso": [(0.2, "2e1e22"), (0.45, "4c322e"), (0.65, "6e4a3e")],
                 "shoulder": [(0.4, "4a2e2c"), (0.65, "8a5a46")],
                 "fist": [(0.12, "38201e"), (0.4, "74483a")],
                 "leg": [(0.0, "3c2628"), (0.25, "6e4a40")]}[t.zone]
        c = grad(stops, t.high)
        gap, offset, pick = cells(t.p, size * 0.12, 41)
        c = c * (0.86 + 0.3 * pick)[:, None]
        # Each slab of stone catches light on its upper side and has a dark joint round it.
        c = mix(c, srgb("b0805e"), np.clip(-offset[:, 1] * 1.8 - 0.3, 0, 1) * 0.35)
        c = c * (1 - 0.25 * np.clip((0.09 - gap) / 0.06, 0, 1))[:, None]
        # The heart's heat runs out along the joints: from the chest, and across the knuckles.
        heart = np.clip(1 - np.linalg.norm(t.p - (0, 1.12, 0.45), axis=1) / 0.75, 0, 1)
        knuckle = np.where(t.zone == "fist", np.clip((z - 0.2) / 0.2, 0, 1) * np.clip((1.0 - y) / 0.2, 0, 1), 0.0)
        heat = np.maximum(np.clip(heart * 2.2, 0, 1), knuckle)
        heat = heat * np.clip((noise(t.p, size * 0.09, 43) - 0.3) / 0.2, 0, 1)
        seam = heat * np.clip((0.1 - gap) / 0.06, 0, 1)
        halo = heat * np.clip((0.26 - gap) / 0.2, 0, 1)
        c = mix(c, srgb("c8401a"), halo * 0.55)
        hot = grad([(0.0, "c82c0a"), (1.0, "ffb62c")], seam)
        return mix(c, hot, seam), hot * seam[:, None]

    hand_paint(glb, zone_of, brush, encode)
    model = Model(glb)
    rest = model.base()
    model.clip("idle", 2.4, rest, lambda u: {
        "torso": {"shift": (0, 0.05 * wave(u), 0)},
        "head": {"shift": (0, 0.05 * wave(u, 1, -0.15), 0), "turn": [("y", 7 * wave(u, 1, 0.3))]},
        "arm_L": {"shift": (0, 0.08 * wave(u, 1, -0.3), 0)}, "arm_R": {"shift": (0, 0.08 * wave(u, 1, -0.45), 0)}}, True)
    model.clip("walk", 1.2, rest, ember_walk, True)
    # Both fists up over the horns, then down in front with the whole body behind them.
    lifted = {"arm_L": pose(x=-158, at=(-0.3, 0.85, 0.0)), "arm_R": pose(x=-158, at=(0.3, 0.85, 0.0)),
              "fist_L": pose(size=1.3), "fist_R": pose(size=1.3), "torso": pose(x=-18), "head": pose(x=-12),
              "motion": pose(x=-7, at=(0, 0.14, -0.24), size=(0.95, 1.07, 0.95))}
    cocked = {**lifted, "arm_L": pose(x=-178, at=(-0.34, 0.95, -0.14)), "arm_R": pose(x=-178, at=(0.34, 0.95, -0.14)),
              "torso": pose(x=-24), "motion": pose(x=-11, at=(0, 0.22, -0.34), size=(0.92, 1.1, 0.92))}
    landed = {"arm_L": pose(x=-58, at=(-0.34, 0.95, 0.75)), "arm_R": pose(x=-58, at=(0.34, 0.95, 0.75)),
              "fist_L": pose(size=1.38), "fist_R": pose(size=1.38), "torso": pose(x=34), "head": pose(x=18),
              "motion": pose(x=8, at=(0, -0.2, 0.5), size=(1.16, 0.82, 1.16))}
    model.clip("attack", 1.2, rest, keys(
        (0.0, {}), (0.27, lifted, "out"), (0.42, cocked), (0.52, landed, "in"),
        (0.68, {**landed, "motion": pose(x=6, at=(0, -0.16, 0.46), size=(1.04, 0.95, 1.04))}, "out"), (1.0, {})))
    model.clip("death", 1.4, rest, lambda u: {
        "head": {"shift": (0, -1.2 * rise(u, 0.2, 0.65) ** 2, 0.7 * rise(u, 0.15, 0.6)),
                 "turn": [("x", 72 * rise(u, 0.2, 0.7))]},
        "torso": {"shift": (0, -0.6 * rise(u, 0.25, 0.65) ** 2, 0), "turn": [("z", 26 * rise(u, 0.3, 0.7))]},
        "arm_L": {"shift": (0.4 * rise(u, 0.0, 0.5), -0.5 * rise(u, 0.05, 0.5) ** 2, 0)},
        "arm_R": {"shift": (-0.4 * rise(u, 0.0, 0.5), -0.5 * rise(u, 0.1, 0.55) ** 2, 0)}})
    fists = ("fist_L", "fist_R")
    gone = {name: pose(size=0.001) for name in fists}
    wound = {"torso": pose(x=-12, y=-22), "head": pose(y=18), "arm_L": pose(at=(0.25, 0.35, -0.55)),
             "arm_R": pose(at=(-0.25, 0.55, -0.8)), "motion": pose(at=(0, -0.08, -0.15))}
    model.clip("wind", 0.8, rest, keys((0.0, {}), (0.7, wound, "out"), (1.0, {**wound, "motion": pose(at=(0, -0.14, -0.2))})))
    flung = {"torso": pose(x=18, y=14), "head": pose(x=8), "arm_L": pose(at=(0.05, 0.1, 0.75)),
             "arm_R": pose(at=(-0.05, 0.1, 0.75)), "motion": pose(at=(0, 0, 0.22))}
    model.clip("throw", 0.45, rest, keys(
        (0.0, wound), (0.4, flung, "in"), (0.42, {**flung, **gone}, "linear"), (1.0, {**flung, **gone}, "linear")))
    model.clip("handless", 1.6, rest, lambda u: {
        "torso": {"turn": [("x", 7), ("z", 6 * wave(u))], "shift": (0, 0.06 * wave(u, 2), 0)},
        "head": {"turn": [("y", 24 * wave(u)), ("x", -6)], "shift": (0, 0.05 * wave(u, 2, -0.2), 0)},
        "arm_L": {"shift": (0.12, 0.1 * wave(u, 2, 0.2), 0.1)}, "arm_R": {"shift": (-0.12, 0.1 * wave(u, 2, 0.45), 0.1)},
        fists[0]: {"grow": (0.001, 0.001, 0.001)}, fists[1]: {"grow": (0.001, 0.001, 0.001)}}, True)
    model.clip("catch", 0.6, rest, keys(
        (0.0, {**gone, "torso": pose(x=6)}), (0.04, {"arm_L": pose(at=(0, 0, 0.3)), "arm_R": pose(at=(0, 0, 0.3))}, "linear"),
        (0.3, {"torso": pose(x=-18), "head": pose(x=-10), "arm_L": pose(at=(0.15, 0.1, -0.45)),
               "arm_R": pose(at=(-0.15, 0.1, -0.45)), "fist_L": pose(size=1.3), "fist_R": pose(size=1.3),
               "motion": pose(at=(0, 0, -0.2))}, "out"),
        (1.0, {}, "back")))
    model.build(height=2.5)

    # The fist that flies: the same boulder, painted by the same rules, at the golem's scale.
    loose = Sculpt(23)
    loose.bone("fist", None, (1.02, 0.82, 0.1))
    fist(loose, "fist", 1.0)
    flying = loose.glb()
    hand_paint(flying, zone_of, brush, encode, scale=3.0, size=256)
    scale = next(n["scale"][0] for n in model.glb.g["nodes"] if n.get("name") == "Fit")
    nodes = flying.g["nodes"]
    scene = flying.g["scenes"][flying.g.get("scene", 0)]
    nodes.append({"name": "Fit", "children": list(scene["nodes"]), "scale": [scale] * 3,
                  "translation": (-np.array([1.02, 0.82, 0.1]) * scale).tolist()})
    scene["nodes"] = [len(nodes) - 1]
    flying.save(os.path.join(OUT, "ember_fist.glb"))
    return model.glb


def ember_walk(u):
    """Stone lumbering along: each foot swings up and over and is planted, the hips drop onto it,
    the shoulders wind against the legs and the fists swing a beat behind."""
    out = {}
    for suffix, phase in (("_L", u), ("_R", (u + 0.5) % 1.0)):
        if phase < 0.45:
            t = phase / 0.45
            reach = -0.4 + 0.8 * float(smooth(0.0, 1.0, t))
            out["leg" + suffix] = {"shift": (0, 0.46 * np.sin(np.pi * t), reach),
                                   "turn": [("x", -26 * np.sin(2 * np.pi * t))]}
        else:
            out["leg" + suffix] = {"shift": (0, 0, 0.4 - 0.8 * (phase - 0.45) / 0.55)}
    # 1 while the left foot is furthest ahead, -1 while the right is.
    ahead = np.cos(TAU * (u - 0.45))
    step = np.cos(2 * TAU * (u - 0.45))
    lag = np.cos(TAU * (u - 0.58))
    out["motion"] = {"turn": [("z", 9 * np.sin(TAU * u)), ("x", 10)],
                     "shift": (-0.13 * np.sin(TAU * u), -0.11 * step, 0),
                     "grow": (1 + 0.035 * max(step, 0), 1 - 0.06 * max(step, 0), 1 + 0.035 * max(step, 0))}
    out["torso"] = {"turn": [("y", 17 * ahead)]}
    out["head"] = {"turn": [("y", -11 * ahead), ("x", 8 * np.cos(2 * TAU * (u - 0.58)))],
                   "shift": (0, 0.08 * np.cos(2 * TAU * (u - 0.6)), 0)}
    for suffix, way in (("_L", -1.0), ("_R", 1.0)):
        swing = way * lag
        out["arm" + suffix] = {"turn": [("x", -38 * swing)], "shift": (0, 0.14 * max(swing, 0), 0.34 * swing)}
        out["fist" + suffix] = {"turn": [("x", -24 * way * np.cos(TAU * (u - 0.68)))]}
    return out


def skull_triangles(centre, size):
    """A low-poly skull looking down +Z, as [(triangles, zone), ...]; size is its half width."""
    s = Sculpt(5)
    for name in ("bone", "dark", "eyes"):
        s.bone(name, None, (0, 0, 0))
    s.blob("bone", (0, 0.16, -0.08), (0.94, 0.86, 0.95), rough=0.03)
    for side in (-1, 1):
        # A heavy brow that drops to the middle: it glares.
        s.limb("bone", (0.04 * side, 0.08, 0.86), (0.72 * side, 0.4, 0.6), 0.17, 0.12, sides=5)
        s.blob("bone", (0.6 * side, -0.32, 0.55), (0.28, 0.2, 0.3), detail=0, rough=0.02)
        s.blob("dark", (0.34 * side, -0.08, 0.8), (0.28, 0.23, 0.14), detail=1, rough=0)
        s.blob("eyes", (0.33 * side, -0.1, 0.93), (0.14, 0.11, 0.07), detail=0, rough=0)
    s.spike("dark", (0, -0.45, 0.9), (0, -0.2, 0.95), 0.12, sides=3)
    s.blob("bone", (0, -0.56, 0.52), (0.52, 0.2, 0.4), detail=1, rough=0.02)
    s.blob("bone", (0, -1.06, 0.4), (0.48, 0.17, 0.4), detail=1, rough=0.02)
    s.blob("dark", (0, -0.82, 0.42), (0.4, 0.2, 0.32), detail=0, rough=0)
    for x in (-0.33, -0.11, 0.11, 0.33):
        s.spike("bone", (x, -0.66, 0.82), (x, -0.9, 0.84), 0.1)
        s.spike("bone", (x * 0.92, -0.98, 0.74), (x * 0.92, -0.76, 0.76), 0.085)
    out = []
    for i, zone in enumerate(("skull", "skull_dark", "eye_skull")):
        faces = [f[0] * size + np.array(centre, float) for f in s.faces if f[3] == i]
        out.append((faces, zone))
    return out


# The champion's stance, in the source's units: where the ball of a foot stands and where a fist is
# held, the latter from its shoulder (out, up, forward).
LAVA_BALL = (1.75, 0.05, 0.8)
GUARD = (0.7, -3.5, 1.5)


def stance(feet=((0, 0, 0), (0, 0, 0)), tips=(0.0, 0.0), fists=(GUARD, GUARD)):
    """The champion's limbs at one moment, left then right: how far each foot is from standing, how
    far each heel is raised (degrees) and where each fist is."""
    return {"feet": np.array(feet, float), "tips": np.array(tips, float), "fists": np.array(fists, float)}


def lava_limbs(glb, model):
    legs = Legs(glb)
    arm = [[model.node("Lava_%s_arm_%s" % (side, part)) for part in ("Shoulder", "Elbow", "Wrist")] for side in "lr"]
    leg = [[model.node("Lava_%s_leg_%s" % (side, part)) for part in ("Hip", "Knee", "Ankle", "Ball", "Toe")]
           for side in "lr"]

    def limbs(targets):
        def pose_limbs(u, pose, place):
            now = targets(u)
            for i, side in ((0, 1.0), (1, -1.0)):
                mirror = np.array((side, 1.0, 1.0))
                hip, knee, ankle, ball, toe = leg[i]
                spot = (np.array(LAVA_BALL) + now["feet"][i]) * mirror
                heel = np.radians(51.0 + now["tips"][i])
                instep = np.array((side * 0.14, -np.sin(heel), np.cos(heel)))
                instep /= np.linalg.norm(instep)
                # The ball of the foot keeps its place; raising the heel carries the ankle up over it.
                above = spot - instep * np.linalg.norm(legs.at(pose, ball) - legs.at(pose, ankle))
                legs.reach(pose, hip, knee, ankle, place(above), place(np.array((side * 0.3, 0, 1.0)), True))
                legs.aim(pose, ankle, ball, place(instep, True))
                flat = np.radians(2.0 + 0.7 * now["tips"][i])
                legs.aim(pose, ball, toe, place(np.array((side * 0.2, -np.sin(flat), np.cos(flat))), True))
                shoulder, elbow, wrist = arm[i]
                legs.reach(pose, shoulder, elbow, wrist, legs.at(pose, shoulder) + now["fists"][i] * mirror,
                           np.array((side, -0.25, -0.7)))
        return pose_limbs

    return limbs


def moves(frames, limbs):
    """Keyframes of a body move and its limbs: (u, body pose, limbs, ease)."""
    body = keys(*[(f[0], f[1], *f[3:]) for f in frames])

    def targets(u):
        i = 0
        while i < len(frames) - 2 and u > frames[i + 1][0]:
            i += 1
        a, b = frames[i], frames[i + 1]
        t = np.clip((u - a[0]) / max(b[0] - a[0], 1e-6), 0.0, 1.0)
        t = EASES[b[3] if len(b) > 3 else "smooth"](t)
        return {part: a[2][part] + (b[2][part] - a[2][part]) * t for part in a[2]}
    return body, limbs(targets)


def lava_walk(limbs):
    """A heavy march: heel up, leg swung through, set down ahead; the hips drop onto each step and
    ride over the standing leg, chest and fists winding against them."""
    chest, crown = "Lava_spine_02", "Lava_spine_TopSHJnt"

    def targets(u):
        feet, tips = [], []
        for late in (0.0, 0.5):
            t = (u - late) % 1.0
            if t < 0.5:
                t /= 0.5
                feet.append((0, 0, 2.1 * (1 - 2 * t)))
                tips.append(30.0 * float(smooth(0.7, 1.0, t)))
            else:
                t = (t - 0.5) / 0.5
                feet.append((0, 1.25 * np.sin(np.pi * t), 2.1 * (2 * float(smooth(0.0, 1.0, t)) - 1)))
                tips.append(30.0 * (1 - float(smooth(0.0, 0.8, t))))
        ahead = np.cos(TAU * u)
        fists = [(0.9, -3.8 + 0.5 * max(-way * ahead, 0), 0.7 - way * 1.9 * ahead) for way in (1.0, -1.0)]
        return stance(feet, tips, fists)

    def body(u):
        ahead = np.cos(TAU * u)
        return {"motion": {"turn": [("y", -7 * ahead), ("z", -3 * wave(u)), ("x", 8)],
                           "shift": (0.11 * wave(u), -0.12 - 0.07 * np.cos(2 * TAU * u), 0)},
                chest: {"turn": [("y", 14 * ahead), ("x", 4 * np.cos(2 * TAU * (u - 0.08)))]},
                crown: {"turn": [("y", -6 * ahead), ("x", 5 * np.cos(2 * TAU * (u - 0.14)))]}}
    return body, limbs(targets)


def lava_elemental(source):
    glb = Glb(source("lava_elemental.glb"))
    picture = decode(glb.image(0))

    def zone_of(face):
        hue, sat, value = hsv(face.texel)
        if "fire" in face.bone:
            return "glow_fire"
        if ((hue < 55) & (sat > 0.55) & (value > 0.6)).mean() > 0.5:
            return "glow_fire" if face.high > 0.72 else "glow_core"
        if ((hue < 40) & (sat > 0.45) & (value > 0.3)).mean() > 0.5:
            return "ember"
        for part, zone in (("Clavicle", "plate"), ("Shoulder", "plate"), ("Elbow", "arm"),
                           ("Wrist", "hand"), ("leg", "leg")):
            if part in face.bone:
                return zone
        return "torso"

    def brush(t):
        size = t.scale
        flicker = noise(t.p, size * 0.06, 12) - 0.5
        if t.zone == "eye_skull":
            c = grad([(0.0, "fff6b0"), (1.0, "ffc21e")], noise(t.p, 0.2, 3))
            return c * 0.3, c
        if t.zone == "skull_dark":
            c = grad([(0.0, "1c0604"), (1.0, "4a1206")], noise(t.p, 0.3, 4))
            return c, c * 0.25
        if t.zone == "skull":
            # Ivory at the face, charred toward the back, hot at the crown where it burns.
            front = (t.p[:, 2] - skull_at[2]) / 1.25
            c = grad([(-0.9, "3a1c14"), (-0.2, "8a4a2c"), (0.35, "dcae78"), (0.9, "fff0c8")], front + flicker * 0.3)
            burnt = np.clip((t.p[:, 1] - skull_at[1] - 0.55) / 0.7, 0, 1)
            hot = grad([(0.0, "a8240a"), (1.0, "ffa424")], burnt)
            c = mix(c, hot, burnt)
            return c, c * (0.1 + 0.5 * burnt)[:, None]
        if t.zone == "glow_fire":
            along = (t.high - t.high.min()) / max(np.ptp(t.high), 1e-6) + flicker * 0.45
            c = grad([(0.0, "ffe468"), (0.3, "ffa01e"), (0.65, "f0560e"), (1.0, "b0200a")], along)
            return c * 0.15, c
        if t.zone == "glow_core":
            away = np.linalg.norm(t.p - t.p.mean(0), axis=1)
            away = away / max(np.percentile(away, 90), 1e-6) + flicker * 0.4
            c = grad([(0.0, "fff4a8"), (0.4, "ffb224"), (1.0, "e0440c")], away)
            return c * 0.15, c
        if t.zone == "ember":
            c = grad([(0.0, "7a1c12"), (0.5, "b83a1a"), (1.0, "ea6c26")], t.high + flicker * 0.5)
            return c, c * 0.18
        stops = {"plate": [(0.3, "473036"), (0.65, "6c464a"), (0.9, "a06a52")],
                 "torso": [(0.3, "33222a"), (0.6, "523840"), (0.85, "7a5048")],
                 "arm": [(0.2, "3a282e"), (0.65, "62423e")],
                 "hand": [(0.2, "6a3226"), (0.55, "a05a3c")],
                 "leg": [(0.0, "22181e"), (0.45, "4e3638")]}[t.zone]
        c = grad(stops, t.high)
        # Slabs of rock, each a slightly different stone, with magma showing between some of them.
        gap, _, pick = cells(t.p, size * 0.15)
        c = c * (0.9 + 0.22 * pick)[:, None]
        fade = np.clip((noise(t.p, size * 0.16, 9) - 0.52) / 0.12, 0, 1) * np.clip((0.2 - t.near) / 0.08, 0, 1)
        seam = fade * np.clip((0.07 - gap) / 0.04, 0, 1)
        halo = fade * np.clip((0.2 - gap) / 0.17, 0, 1)
        c = mix(c, srgb("c8401a"), halo * 0.45)
        hot = grad([(0.0, "c82c0a"), (1.0, "ffb62c")], seam)
        return mix(c, hot, seam), hot * seam[:, None]

    face(glb, 40.5)
    skull_at = np.array((0.02, 11.15, 0.75))

    def skull(triangles):
        return [(t, zone, "Lava_spine_TopSHJnt_05") for faces, zone in skull_triangles(skull_at, 1.25)
                for t in faces]

    hand_paint(glb, zone_of, brush, encode, picture=picture, extra=skull)
    model = Model(glb)
    limbs = lava_limbs(glb, model)
    stand = model.base("Take 001", 6.1, 6.1)
    chest, crown = "Lava_spine_02", "Lava_spine_TopSHJnt"
    home = stance()
    planted = limbs(lambda u: home)

    model.clip("idle", 2.4, stand, lambda u: {
        "motion": {"shift": (0.05 * wave(u), -0.05 + 0.035 * wave(u, 2), 0), "turn": [("x", 3)]},
        chest: {"turn": [("x", 3 * wave(u, 2, -0.1)), ("y", 4 * wave(u))]},
        crown: {"turn": [("y", 9 * wave(u, 1, 0.2)), ("x", 2 * wave(u, 2, -0.2))]}}, True,
        legs=limbs(lambda u: stance(fists=[(0.7 + 0.15 * wave(u, 2), -3.5 + 0.25 * wave(u, 2, k), 1.5) for k in (0.0, 0.1)])))
    body, feet = lava_walk(limbs)
    model.clip("walk", 0.8, stand, body, True, legs=feet)
    model.clip("death", 1.8, stand, topple(0.3, 3.2, "x"))
    model.clip("hit", 0.4, stand, flinch(), legs=planted)

    # Its plain blow, at walls and towers: a step in, the right fist hauled up behind its head and
    # driven down to the ground with the whole body behind it, landing 0.73 s in.
    dip = stance(fists=[(0.6, -3.6, 0.2), (0.8, -3.2, -1.2)])
    cocked = stance(feet=[(0, 0.5, 1.4), (0, 0, -0.5)], fists=[(-0.2, -0.6, 3.4), (2.0, 3.4, -0.8)])
    struck = stance(feet=[(0.2, 0, 2.3), (0, 0.2, -0.1)], tips=(0.0, 34.0), fists=[(1.9, -2.2, -1.7), (-1.5, -3.7, 3.2)])
    wound = {"motion": pose(y=-26, x=-9, at=(0, 0.08, -0.16)), chest: pose(x=-16, y=-18), crown: pose(x=4, y=16)}
    hit = {"motion": pose(y=20, x=17, at=(0, -0.34, 0.45)), chest: pose(x=24, y=18), crown: pose(x=-16, y=-10)}
    body, feet = moves([(0.0, {}, home), (0.14, {"motion": pose(x=8, at=(0, -0.2, 0)), chest: pose(x=10)}, dip, "out"),
                        (0.36, wound, cocked, "out"), (0.45, {**wound, chest: pose(x=-19, y=-21)}, cocked),
                        (0.52, hit, struck, "in"), (0.6, {**hit, "motion": pose(y=22, x=19, at=(0, -0.38, 0.47))}, struck, "out"),
                        (0.76, hit, struck), (1.0, {}, home)], limbs)
    model.clip("attack", 1.4, stand, body, legs=feet)

    # The challenge: it hunches over crossed fists, then rears, arms flung wide, and bellows.
    crossed = stance(fists=[(-1.6, -1.8, 2.6), (-1.6, -2.3, 2.4)])
    flung = stance(feet=[(0.75, 0, 0.3), (0.75, 0, -0.3)], fists=[(3.9, 0.9, 0.3), (3.9, 0.9, 0.3)])
    hunch = {"motion": pose(x=12, at=(0, -0.34, 0)), chest: pose(x=22), crown: pose(x=14)}
    roar = {"motion": pose(x=-7, at=(0, -0.06, 0), size=1.04), chest: pose(x=-22), crown: pose(x=-18)}
    body, feet = moves([(0.0, {}, home), (0.28, hunch, crossed, "out"), (0.36, hunch, crossed), (0.48, roar, flung, "back"),
                        (0.58, {**roar, crown: pose(x=-22, y=12)}, flung), (0.68, {**roar, crown: pose(x=-20, y=-12)}, flung),
                        (0.78, roar, flung), (1.0, {}, home)], limbs)
    model.clip("challenge", 1.3, stand, body, legs=feet)

    # Three blows, each with its own step: the right fist swung across, the left back, then a leap
    # with both fists brought down. They land 0.55, 1.06 and 1.8 s in.
    back_r = stance(feet=[(0, 0, 0.3), (0, 0.3, -0.8)], fists=[(0.2, -2.0, 2.8), (3.4, 0.2, -2.6)])
    over_r = stance(feet=[(0, 0, 1.6), (0, 0, -0.4)], tips=(0.0, 24.0), fists=[(1.8, -2.4, -1.4), (-3.9, -0.7, 2.7)])
    back_l = stance(feet=[(0, 0, 1.5), (0, 0.6, 0.4)], fists=[(3.4, 0.2, -2.6), (-0.6, -2.6, 2.6)])
    over_l = stance(feet=[(0, 0, 0.5), (0, 0, 2.3)], tips=(24.0, 0.0), fists=[(-3.9, -0.7, 2.7), (1.8, -2.4, -1.4)])
    aloft = stance(feet=[(0.2, 1.7, 1.8), (0.2, 2.0, 1.0)], tips=(30.0, 34.0), fists=[(1.0, 3.9, -0.4), (1.0, 3.9, -0.4)])
    crashed = stance(feet=[(0.7, 0, 3.5), (0.7, 0, 2.2)], tips=(0.0, 18.0), fists=[(-1.2, -3.9, 3.3), (-1.2, -3.9, 3.3)])
    body, feet = moves([
        (0.0, {}, home),
        (0.14, {"motion": pose(y=-30, at=(0, -0.14, -0.1)), chest: pose(y=-24), crown: pose(y=22)}, back_r, "out"),
        (0.23, {"motion": pose(y=28, x=10, at=(0, -0.2, 0.3)), chest: pose(y=30, x=8), crown: pose(y=-20)}, over_r, "in"),
        (0.35, {"motion": pose(y=32, at=(0, -0.14, 0.3)), chest: pose(y=26), crown: pose(y=-18)}, back_l, "out"),
        (0.44, {"motion": pose(y=-28, x=10, at=(0, -0.2, 0.5)), chest: pose(y=-30, x=8), crown: pose(y=20)}, over_l, "in"),
        (0.64, {"motion": pose(x=-14, at=(0, 0.62, 0.5)), chest: pose(x=-22), crown: pose(x=8)}, aloft, "out"),
        (0.69, {"motion": pose(x=-18, at=(0, 0.66, 0.6)), chest: pose(x=-26), crown: pose(x=8)}, aloft),
        (0.75, {"motion": pose(x=24, at=(0, -0.42, 0.82), size=(1.08, 0.9, 1.08)), chest: pose(x=26), crown: pose(x=-22)},
         crashed, "in"),
        (0.86, {"motion": pose(x=20, at=(0, -0.36, 0.8)), chest: pose(x=22), crown: pose(x=-18)}, crashed, "out"),
        (1.0, {}, home)], limbs)
    model.clip("combo", 2.4, stand, body, legs=feet)
    model.build(height=3.2)
    return model.glb


def rock_dragon(source):
    """The Inferno map's final boss: the downloaded dragon stood up on four jointed legs, its two
    flat wing slabs drawn again as wings that fold, with horns, a crest, breast plates and a barbed
    tail (tools/art/dragon.py, dragon_stand.py), and its own clips on the ground and in the air
    (dragon_anims.py)."""
    glb = Glb(source("rock_dragon.glb"))
    # Measured on the model: it faces +Z, its wings and hind legs are loose pieces and its tail
    # curls to +X.
    tail = np.array([(-60, 25, -10), (0, 20, -70), (125, 12, -65), (205, 8, -10), (265, 6, 65)], float)

    (node, _, points), = glb.points(glb.pose())
    primitive = glb.g["meshes"][glb.g["nodes"][node]["mesh"]]["primitives"][0]
    world = glb.worlds(glb.pose())[node]
    normals = glb.floats(primitive["attributes"]["NORMAL"]) @ np.linalg.inv(world[:3, :3])
    indices = glb.acc(primitive["indices"])[:, 0].astype(int).reshape(-1, 3)
    piece = loose_parts(points, indices)
    main_piece = np.bincount(piece).argmax()
    # Of the source only the trunk, neck, head and tail stay: its wings are slabs, and its legs lie
    # folded under it, the front pair part of the trunk.
    kept = indices[piece[indices[:, 0]] == main_piece]
    legs = dragon_stand.front_legs(points[kept])
    # Its old neck goes too: dragon_stand.neck() builds the new one.
    pivot = np.array((-88.0, 120.0, 115.0))

    def bigger(p, seat):
        """A head a fifth bigger, to sit with the game's big-headed characters."""
        return p + 0.22 * dragon_stand.neck_weights(seat)[0][:, None] * (p - pivot)

    flat_points = points[kept].reshape(-1, 3)
    stood_old = dragon_stand.stand(bigger(flat_points, flat_points))[0].reshape(-1, 3, 3)
    gone = legs | dragon_stand.neck_faces(stood_old.mean(1))
    caps = dragon_stand.caps(points[kept[~gone]], points[kept[gone]])
    kept = kept[~gone]
    # Its own horns are thin sticks: cut down to stubs among the new ones.
    sticks = (points[:, 2] > 105) & (points[:, 1] > 152) & (np.abs(points[:, 0] + 92) < 36) & (piece == main_piece)
    points = points.copy()
    points[sticks, 1] = 152 + (points[sticks, 1] - 152) * 0.4
    body, body_normals, sockets = dragon.carve(points[kept], normals[kept])
    parts = dragon.Parts(body)
    dragon.head(parts)
    of_head = len(parts.faces)
    keel = dragon.breast(parts)
    dragon.tail_end(parts, tail)
    for a, b, c in caps:
        parts.face(a, b, c, "cap")
    before_eyes = len(parts.faces)
    dragon.eyes(parts, sockets)

    # Each face of the trunk and its parts: where it was, and the point each corner is carried by (a
    # rigid part by where it is rooted).
    was = [bigger(body.reshape(-1, 3), body.reshape(-1, 3)).reshape(-1, 3, 3)]
    seats = [body.reshape(-1, 3)]
    stood, turns, far_down = [], [], []
    at, s, turn = dragon_stand.stand(was[0].reshape(-1, 3))
    stood.append(at.reshape(-1, 3, 3))
    turns.append(turn)
    far_down.append(s)
    for triangle, _, anchor, _, _ in parts.faces:
        if anchor is None:
            corners = bigger(triangle, triangle)
            at, s, turn = dragon_stand.stand(corners)
            seats.append(triangle)
        else:
            seat = np.repeat(anchor[None], 3, 0)
            corners = bigger(triangle, seat)
            root = bigger(anchor[None], anchor[None])
            to, s, turn = dragon_stand.stand(root)
            at = to + dragon_stand.turn_y(corners - root, np.repeat(turn, 3))
            s, turn = np.repeat(s, 3), np.repeat(turn, 3)
            seats.append(seat)
        was.append(corners[None])
        stood.append(at[None])
        turns.append(turn)
        far_down.append(s)
    was, stood = np.vstack(was), np.vstack(stood)
    dragon_stand.draw_in(stood.reshape(-1, 3))
    seats = np.vstack([np.reshape(x, (-1, 3)) for x in seats])
    # What is carried where it is rooted, and the head's own parts and eyes with the head.
    rooted = stood.reshape(-1, 3).copy()
    skull = np.zeros(len(rooted), bool)
    for i, (_, _, anchor, _, _) in enumerate(parts.faces):
        corners = slice((len(body) + i) * 3, (len(body) + i + 1) * 3)
        if i < of_head or i >= before_eyes:
            skull[corners] = True
        if anchor is not None:
            rooted[corners] = dragon_stand.stand(bigger(anchor[None], anchor[None]))[0]
    weights = dragon_stand.body_weights(seats, rooted, np.concatenate(far_down), skull)

    limbs = dragon_stand.Limbs()
    dragon_stand.neck(limbs)
    bones = dragon_stand.skeleton()
    names = [b[0] for b in bones]
    faces = len(body) + len(parts.faces)
    share = np.zeros((faces * 3, len(names)))
    for bone, value in weights.items():
        share[:, names.index(bone)] = value
    # The crest is seated on the dragon as it stands, each blade carried as the skin at its root is.
    necked = np.array([f[0] for f in limbs.faces])
    ridge = dragon.Parts(np.concatenate([stood[:len(body)], necked]))
    dragon_stand.crest(ridge)
    skin = np.concatenate([stood[:len(body)].reshape(-1, 3), necked.reshape(-1, 3)])
    skin_binds = [{names[i]: row[i] for i in np.flatnonzero(row)} for row in share[:len(body) * 3]]
    skin_binds += [bind for f in limbs.faces for bind in f[3]]
    for triangle, zone, root, mark, _ in ridge.faces:
        bind = skin_binds[np.linalg.norm(skin - root, axis=1).argmin()]
        limbs.faces.append((triangle, zone, mark, [bind] * 3))
    dragon_stand.legs(limbs)
    dragon_stand.wings(limbs)
    new_share = np.zeros((len(limbs.faces) * 3, len(names)))
    for f, (_, _, _, binds) in enumerate(limbs.faces):
        for c, bind in enumerate(binds):
            for bone, value in bind.items():
                new_share[f * 3 + c, names.index(bone)] += value

    # What zone each face of the source and its parts is, judged where it lay.
    heights, middles = [y for y, _ in keel], [x for _, x in keel]
    lead = share.reshape(faces, 3, -1).sum(1).argmax(1)
    zones, marks = [], np.zeros((faces, 3))
    lain = (was[:, :, 1] + 0.5) / 316.0  # how high it lay, for the hide's colours
    for f in range(faces):
        if f >= len(body):
            _, zone, _, mark, _ = parts.faces[f - len(body)]
            zones.append("skin" if zone == "cap" else zone)
            marks[f] = lain[f] if zone == "cap" else mark
            continue
        x, y, z = was[f].mean(0)
        normal = np.cross(was[f, 1] - was[f, 0], was[f, 2] - was[f, 0])
        normal /= max(np.linalg.norm(normal), 1e-12)
        bone = names[lead[f]]
        wide = np.interp(y, [30.0, 60.0, 90.0, 130.0], [16.0, 20.0, 13.0, 9.0])
        middle = np.interp(z, [25.0, 75.0, 115.0], [-70.0, -80.0, -88.0])
        if bone in ("head", "jaw") and y > 154:
            zones.append("horn")
            marks[f] = np.clip((was[f, :, 1] - 146) / 16, 0, 1)
            continue
        # Fire behind the breast plates.
        if 28 < y < 132 and z > 80 and normal[2] > 0.15 and abs(x - np.interp(y, heights, middles)) < wide:
            zones.append("glow_breast")
        elif abs(x - middle) < 17 and bone in ("hips", "spine", "chest") and normal[1] < -0.45:
            zones.append("belly")
        else:
            zones.append("tail" if bone.startswith("tail") else "skin")
        marks[f] = lain[f]

    # The eyes go last: the boss drafts find the eyeballs at the end of the mesh.
    cut = len(body) + before_eyes
    extra = np.array([f[0] for f in limbs.faces])
    everything = np.concatenate([stood[:cut], extra, stood[cut:]])
    share = np.concatenate([share[:cut * 3], new_share, share[cut * 3:]])
    zones = zones[:cut] + [f[1] for f in limbs.faces] + zones[cut:]
    low_marks = [np.clip((t[:, 1] - 20) / 316.0, 0, 1) if z == "leg" else m for t, z, m, _ in limbs.faces]
    marks = np.concatenate([marks[:cut], low_marks, marks[cut:]])

    flat = np.cross(everything[:, 1] - everything[:, 0], everything[:, 2] - everything[:, 0])
    flat /= np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-12)
    normals = np.repeat(flat[:, None], 3, 1)
    own = dragon_stand.turn_y(body_normals.reshape(-1, 3), turns[0]).reshape(-1, 3, 3)
    normals[:len(body)] = own
    everything = everything.reshape(-1, 3)
    normals = normals.reshape(-1, 3)
    back = np.linalg.inv(world)  # rig() bakes the node's own transform back in
    primitive.pop("indices")
    primitive["attributes"] = {
        "POSITION": glb.add(everything @ back[:3, :3].T + back[:3, 3], 5126, "VEC3", True),
        "NORMAL": glb.add(normals @ world[:3, :3], 5126, "VEC3"),
        "TEXCOORD_0": glb.add(np.zeros((len(everything), 2)), 5126, "VEC2")}
    rig(glb, bones, lambda p, pieces, name: {bone: share[:, i] for i, bone in enumerate(names) if share[:, i].any()})

    wing = {side: dragon_stand.wing_points(side) for side in "LR"}
    tail_tip = dragon_stand.stand(tail[-1:])[0][0]

    def zone_of(face):
        return zones[face.index]

    def brush(t):
        x, y, z = t.p.T
        mottle = noise(t.p, 14.0, 8) - 0.5
        if t.zone == "eye_iris":
            c = grad([(0.0, "fff6a0"), (0.3, "ffd21c"), (0.68, "ff8a06"), (1.0, "c23404")], t.mark)
            return c * 0.15, c
        if t.zone == "eye_pupil":
            return grad([(0.0, "170200"), (1.0, "170200")], t.mark), None
        if t.zone == "eye_glint":
            c = grad([(0.0, "fffbe8"), (1.0, "fffbe8")], t.mark)
            return c * 0.2, c
        if t.zone == "eye_socket":
            return grad([(0.0, "4a100e"), (0.35, "200608"), (1.0, "0a0203")], t.mark), None
        if t.zone == "glow_breast":
            warped = t.p + 14 * noise(t.p, 17.0, 5)[:, None]
            heat = noise(warped, 26.0, 4)
            c = grad([(0.0, "6a1404"), (0.4, "b42e08"), (0.68, "f06a0e"), (1.0, "ffb83a")], heat)
            return c * 0.4, c * 0.85
        if t.zone.startswith("wingbone"):
            c = grad([(0.0, "4a1418"), (1.0, "2a0a10")], t.mark + mottle * 0.3)
            return c, None
        if t.zone.startswith("wingclaw") or t.zone == "claw":
            return grad([(0.0, "3a1810"), (0.45, "a06a40"), (1.0, "fff0c4")], t.mark), None
        if t.zone.startswith("wing"):
            shoulder, _, wrist, _, _, _ = wing[t.zone[-1]]
            out = t.mark + mottle * 0.16
            c = grad([(0.0, "360a12"), (0.32, "621418"), (0.62, "9c2a1c"), (0.86, "d65422"), (1.0, "ff9a38")], out)
            turn = np.arctan2(y - wrist[1], z - wrist[2])
            vein = np.clip(1 - np.abs((turn / 0.23 + noise(t.p, 30.0, 9)) % 1 - 0.5) / 0.1, 0, 1)
            vein *= np.clip((0.9 - t.mark) / 0.2, 0, 1) * np.clip(t.mark / 0.25, 0, 1)
            c = mix(c, srgb("4a0c10"), vein * 0.75)
            shine = np.clip((t.mark - 0.72) / 0.28, 0, 1) * 0.22 * (1 - vein)
            return c, c * shine[:, None]
        if t.zone == "horn":
            c = grad([(0.0, "24100e"), (0.3, "4a2016"), (0.65, "a86c3e"), (1.0, "fff0c4")], t.mark)
            return c, None
        if t.zone == "fang":
            return grad([(0.0, "c89060"), (0.6, "ffe8c0"), (1.0, "fff8e4")], t.mark), None
        if t.zone == "spine":
            c = grad([(0.0, "220810"), (0.45, "4c1014"), (0.72, "a82c14"), (1.0, "ffb040")], t.mark + mottle * 0.1)
            return c, c * (np.clip((t.mark - 0.6) / 0.4, 0, 1) * 0.55)[:, None]
        if t.zone == "tailblade":
            c = grad([(0.0, "2a080e"), (0.5, "5c1214"), (0.8, "b83416"), (1.0, "ffb040")], t.mark + mottle * 0.12)
            return c, c * (np.clip((t.mark - 0.65) / 0.35, 0, 1) * 0.6)[:, None]
        if t.zone == "plate":
            c = grad([(0.0, "4a1a10"), (0.45, "8a3c1c"), (0.82, "d07a2c"), (1.0, "ffcc6c")], t.mark + mottle * 0.15)
            return c, None
        if t.zone == "plate_edge":
            return grad([(0.0, "6a2410"), (1.0, "6a2410")], t.mark), None
        if t.zone == "belly":
            band = ((z + y * 0.7) / 13.0) % 1
            c = grad([(0.0, "5a2010"), (0.1, "5a2010"), (0.18, "e8a050"), (0.6, "c87030"), (1.0, "8c3a1a")], band)
            return c, None
        # Hide: near black along the back, deep crimson down the flanks, covered in overlapping scales,
        # split here and there by seams with the fire in them.
        c = grad([(0.0, "a63a24"), (0.3, "8c241a"), (0.65, "6c161a"), (1.0, "7c1c1c")], t.mark + mottle * 0.25)
        c = mix(c, srgb("2e0a14"), np.clip(t.n[:, 1], 0, 1) * 0.65)
        gap, offset, pick = cells(t.p, 16.0)
        c = c * (0.94 + 0.12 * pick)[:, None]
        c = mix(c, srgb("d4542c"), np.clip(-offset[:, 1] * 2.0 - 0.25, 0, 1) * 0.4)
        c = c * (1 - 0.2 * np.clip((0.1 - gap) / 0.07, 0, 1))[:, None]
        if t.zone == "tail":
            end = np.clip(1 - np.linalg.norm(t.p - tail_tip, axis=1) / 110, 0, 1)
            c = mix(c, srgb("2a080e"), end * 0.5)
        split, _, _ = cells(t.p + 9 * noise(t.p, 12.0, 14)[:, None], 34.0, 11)
        hot = np.clip((0.06 - split) / 0.035, 0, 1) * np.clip((noise(t.p, 48.0, 13) - 0.6) * 5, 0, 1)
        hot *= np.clip((0.3 - t.mark) / 0.08, 0, 1)
        c = mix(c, srgb("ff9a20"), hot)
        return c, srgb("ff6a10") * (hot * 0.8)[:, None]

    hand_paint(glb, zone_of, brush, encode, size=2048, marks=marks, line=0.007)
    model = Model(glb)
    dragon_anims.animate(model, Legs(glb))
    # 4.1 m of this dragon's height was its wings' reach when it lay: the body keeps that size.
    model.build(scale=4.1 / 316.0, centre=np.array((0.0, 0.0, 36.0)))
    return model.glb


# ---------------------------------------------------------------- the forge knight
# Where the old picture has its slits and holes (left, top, right, bottom, in its 1024 pixels).
KNIGHT_VISOR = (10, 814, 64, 876)
KNIGHT_HOLES = ((108, 826, 136, 858), (20, 426, 74, 466), (162, 470, 181, 487), (119, 510, 144, 534),
                (54, 688, 108, 720), (386, 738, 430, 770), (90, 126, 116, 160))
KNIGHT_CLOTH = (128, 0, 362, 256)
# Triangles left of the source's 3688, to sit with the other monsters' plain shapes.
KNIGHT_TRIANGLES = 2500
# Scorched plate, gilding run molten, dyed cloth and bone, each from shadow to light.
SCORCHED = [(0.0, "0f0a0c"), (0.25, "23181d"), (0.5, "3d2b31"), (0.72, "644543"), (0.9, "8c5a48"), (1.0, "bc8464")]
MOLTEN_TRIM = [(0.0, "2a0803"), (0.3, "751a05"), (0.55, "c23e08"), (0.78, "ff8616"), (1.0, "ffd468")]
BRONZE = [(0.0, "0d0605"), (0.45, "2c140e"), (0.75, "6c361e"), (1.0, "c07844")]
BANNER = [(0.0, "150405"), (0.35, "49090b"), (0.65, "86140e"), (1.0, "c83a1a")]


def forge_knight(source):
    """An empty suit of plate that never cooled: the downloaded knight's mesh and painting, the
    steel scorched black, the gilding run molten, fire behind every slit, hole and strap, bone horns
    and spikes, both grown. Its mesh is thinned, its faces cut flat and the painting's fine detail
    smoothed into broad tones, or it looks far more real than the rest of the map's monsters."""
    glb = Glb(source("chunky_knight.glb"))
    (node, _, points), = glb.points(glb.pose())
    world = glb.worlds(glb.pose())[node]
    primitive = glb.g["meshes"][glb.g["nodes"][node]["mesh"]]["primitives"][0]
    triangles = glb.acc(primitive["indices"])[:, 0].astype(int).reshape(-1, 3)
    uv = glb.floats(primitive["attributes"]["TEXCOORD_0"])
    normals = glb.floats(primitive["attributes"]["NORMAL"]) @ np.linalg.inv(world[:3, :3])
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)

    # Vertices at one place as one, to follow the surface across the seams of the picture.
    _, first, weld = np.unique(np.round(points / 2e-3).astype(np.int64), axis=0, return_index=True,
                               return_inverse=True)
    weld = weld.ravel()
    spots, joined = points[first], weld[triangles]
    near = [set() for _ in spots]
    for a, b, c in joined:
        near[a] |= {b, c}
        near[b] |= {a, c}
        near[c] |= {a, b}
    # The studs of the shoulders are eight-sided cones: a point with eight neighbours all as far off.
    tips = []
    for v, ring in enumerate(near):
        if len(ring) == 8 and abs(spots[v, 0]) > 0.6 and spots[v, 1] > 2.2:
            far = np.linalg.norm(spots[list(ring)] - spots[v], axis=1)
            if far.max() < 0.2 and far.max() < far.min() * 1.25:
                tips.append(v)
    studded = set(tips).union(*[near[v] for v in tips])
    triangles = decimate(points, uv, triangles, KNIGHT_TRIANGLES, np.where(np.isin(weld, list(studded)))[0])
    joined = weld[triangles]
    part = loose_parts(points, triangles)[triangles[:, 0]]
    horns = [label for label in np.unique(part) if points[triangles[part == label], 1].min() > 4.1]
    assert len(horns) == 2 and len(tips) == 12, "the source model is not the one measured"

    shaped = points.copy()
    # How far along its horn or stud each vertex is, 0 at the root.
    along = np.zeros(len(points))
    for label in horns:
        mine = np.unique(triangles[part == label])
        root = points[mine][points[mine, 1] < points[mine, 1].min() + 0.25].mean(0)
        far = np.linalg.norm(points[mine] - root, axis=1)
        t = far / far.max()
        along[mine] = t
        shaped[mine] = root + (points[mine] - root) * (1 + 0.22 * t)[:, None]
        shaped[mine, 1] += 0.3 * t ** 2
        shaped[mine, 0] += np.sign(root[0]) * 0.18 * t
    studs = np.isin(joined, tips).any(1)
    for v in tips:
        base = spots[list(near[v])].mean(0)
        mine = np.where(weld == v)[0]
        along[mine] = 1.0
        shaped[mine] = base + (points[mine] - base) * 2.6
    corners = shaped[triangles]
    flat = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    flat /= np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-9)
    # Wound the way its own normals look, so that no face is lit from behind.
    backward = (flat * normals[triangles].sum(1)).sum(1) < 0
    triangles[backward] = triangles[backward][:, ::-1]
    joined[backward] = joined[backward][:, ::-1]
    corners[backward] = corners[backward][:, ::-1]
    flat[backward] *= -1
    # Mostly the face's own way, with a little of the old rounding.
    shading = 0.82 * flat[:, None, :] + 0.18 * normals[triangles]
    shading[studs] = flat[studs, None, :]
    shading /= np.maximum(np.linalg.norm(shading, axis=2, keepdims=True), 1e-9)

    size = 1024
    old = decode(glb.image(0))
    face, weight = atlas(uv[triangles], size)
    used = face >= 0

    def spread_over(values):
        return np.einsum("nk,nkj->nj", weight[used], values[triangles][face[used]])

    p = spread_over(points)
    on_model = spread_over(shaped)
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    p = np.stack([x, y, z], 1)
    up = flat[face[used], 1]
    t_along = spread_over(along[:, None])[:, 0]
    horn = np.isin(part, horns)[face[used]]
    stud = studs[face[used]]
    rows, columns = np.where(used)
    # Colours and tones from the smoothed painting; slits and holes from the sharp one.
    was = soften(old[..., :3], used, 3)[rows, columns]
    hue, sat, value = hsv(was)
    light = luma(was)
    sharp = luma(old[rows, columns, :3])

    def boxed(box):
        return (columns >= box[0]) & (rows >= box[1]) & (columns < box[2]) & (rows < box[3])

    cloth = boxed(KNIGHT_CLOTH) & ((hue < 22) | (hue > 335)) & (sat > 0.45)
    gold = np.where(cloth, 0.0, within(hue, 21, 65, 5) * np.clip((sat - 0.4) / 0.12, 0, 1)
                    * np.clip((value - 0.24) / 0.12, 0, 1))
    strap = np.where(cloth, 0.0, ((hue < 22) | (hue > 340)) * np.clip((sat - 0.46) / 0.1, 0, 1)
                     * np.clip((0.42 - value) / 0.08, 0, 1))
    slit = np.clip((0.24 - sharp) / 0.08, 0, 1)
    eyes = slit * boxed(KNIGHT_VISOR)
    holes = slit * np.any([boxed(b) for b in KNIGHT_HOLES], axis=0)
    visor = (y > 3.0) & (y < 4.7) & (x < 0.55) & (z > 0.25) & ~horn

    low, high = np.percentile(light[(gold < 0.5) & ~cloth], [2, 98])
    tone = np.clip((light - low) / (high - low), 0, 1)
    # Broad tones: half of each face's own average, then gathered towards a few steps.
    mine = face[used]
    average = np.bincount(mine, tone, len(triangles)) / np.maximum(np.bincount(mine, minlength=len(triangles)), 1)
    tone = tone + (average[mine] - tone) * 0.5
    step = tone * 4
    stepped = (np.floor(step) + smooth(0.3, 0.7, step - np.floor(step))) / 4
    tone = tone + (stepped - tone) * 0.6
    core = np.linalg.norm(p - (0.0, 2.55, 0.75), axis=1)
    blotch = noise(p, 0.3, 17) - 0.5

    # Plate: black with heat, warm where the light falls, and lit from below by the ground's fire.
    colour = grad(SCORCHED, np.clip(tone + blotch * 0.14, 0, 1))
    colour *= (0.86 + 0.26 * np.clip(y / 4.5, 0, 1))[:, None]
    under = np.clip(np.maximum(-up, 0) * 0.55 + np.clip((1.3 - y) / 1.3, 0, 1) * 0.4, 0, 1)
    colour = mix(colour, srgb("d2501a"), under * (0.35 + 0.5 * tone))
    colour = mix(colour, srgb("e06a20"), np.clip(1 - core / 1.3, 0, 1) ** 2 * (0.2 + 0.5 * tone))
    glow = srgb("ff5a12") * (under * 0.1)[:, None]

    # The gilding: metal at a red heat, whiter near the furnace in the chest.
    heat = np.clip(1.25 - core / 2.4, 0, 1)
    molten = grad(MOLTEN_TRIM, np.clip(light * 0.95 + heat * 0.2 - 0.05 + blotch * 0.1, 0, 1))
    colour = mix(colour, molten, gold)
    glow = mix(glow, molten * (0.18 + 0.5 * heat * np.clip((light - 0.2) / 0.5, 0, 1))[:, None], gold)
    colour = mix(colour, grad(BRONZE, np.clip(light * 1.15, 0, 1)), gold * visor)
    glow = mix(glow, np.zeros(3), gold * visor)

    # Under the plates, where the leather was, the fire that moves it.
    seam, _, pick = cells(p, 0.5, 31)
    lava = grad([(0.0, "ff9a1e"), (0.5, "e8500a"), (1.0, "8a1604")], np.clip(seam / 0.2, 0, 1))
    crust = grad([(0.0, "1c0908"), (1.0, "4a160c")], pick)
    inside = mix(lava, crust, np.clip((seam - 0.08) / 0.1, 0, 1))
    colour = mix(colour, inside, strap)
    glow = mix(glow, inside * (0.16 + 0.7 * np.clip((0.12 - seam) / 0.1, 0, 1))[:, None], strap)

    # The banner: deep red, charred towards the hem, its last edge still burning.
    if cloth.any():
        hem = y[cloth].min()
        ragged = y + (noise(p, 0.14, 37) - 0.5) * 0.3
        red = grad(BANNER, np.clip(light / 0.36, 0, 1))
        red = mix(red, srgb("150707"), np.clip((hem + 0.55 - ragged) / 0.3, 0, 1) * 0.92)
        ember = np.clip((hem + 0.14 - ragged) / 0.12, 0, 1)
        fire = grad([(0.0, "a82208"), (1.0, "ff8a1e")], ember)
        red = mix(red, fire, ember)
        colour[cloth] = red[cloth]
        glow[cloth] = (fire * ember[:, None] + red * 0.08)[cloth]

    # Bone: the horns charred at the root and heated at the point, the studs pale.
    ringed = 1 - 0.3 * np.clip(1 - np.abs((t_along / 0.11) % 1 - 0.5) / 0.14, 0, 1) * (t_along < 0.75)
    bone = grad([(0.0, "22100c"), (0.18, "4e2a1e"), (0.42, "a87a58"), (0.66, "ecd6ae"), (0.82, "ffb24c"),
                 (1.0, "ff5408")], t_along) * (ringed * (0.72 + 0.42 * tone))[:, None]
    colour[horn] = bone[horn]
    glow[horn] = (bone * np.clip((t_along - 0.72) / 0.2, 0, 1)[:, None])[horn]
    pale = grad([(0.0, "8a5c40"), (0.4, "cfa880"), (1.0, "fff0cc")], t_along)
    colour[stud] = pale[stud]
    glow[stud] = 0.0

    # A light line along the ridges and a dark one in the creases, as on the other painted monsters.
    ridge, crease = edge_lines(sharp_edges(corners, 5.0), mine, on_model, 5.0 * 0.009)
    lit = np.clip(colour * 1.3 + np.array([0.08, 0.05, 0.03]), 0, 1)
    colour = mix(colour, lit, ridge ** 1.3 * 0.55 * ~cloth)
    colour *= (1 - 0.25 * crease)[:, None]

    # Fire behind every opening, and what it lights round about.
    for mask, centre, reach, strength in ((eyes, "fff6b4", 9, 0.9), (holes, "ffd450", 4, 0.55)):
        sheet = np.zeros((size, size))
        sheet[rows, columns] = mask
        spill = np.clip(blur(blur(sheet, reach), reach)[rows, columns] * 3.2, 0, 1) * (1 - mask) * strength
        colour = mix(colour, srgb("ff6a10"), spill)
        glow = mix(glow, srgb("ff5008"), spill)
        colour = mix(colour, srgb(centre), np.clip(mask * 1.6, 0, 1))
        glow = mix(glow, srgb(centre), np.clip(mask * 1.6, 0, 1))

    pictures = []
    for values in (colour, glow):
        sheet = np.zeros((size, size, 4))
        sheet[rows, columns, :3] = np.clip(values, 0, 1)
        filled = used.copy()
        for _ in range(6):  # bleed outwards so that smaller mip levels do not pick up black
            for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
                moved = np.roll(sheet, step, axis)
                grow = ~filled & np.roll(filled, step, axis)
                sheet[grow] = moved[grow]
                filled |= grow
        pictures.append(sheet)
    pictures[0][..., 3] = old[..., 3]
    pictures[1][..., 3] = 1.0

    height = 3.1
    floor, top = shaped.min(0), shaped.max(0)
    scale = height / (top[1] - floor[1])
    centre = np.array([(floor[0] + top[0]) / 2, floor[1], (floor[2] + top[2]) / 2])
    primitive["attributes"] = {
        "POSITION": glb.add((corners.reshape(-1, 3) - centre) * scale, 5126, "VEC3", True),
        "NORMAL": glb.add(shading.reshape(-1, 3), 5126, "VEC3"),
        "TEXCOORD_0": glb.add(uv[triangles].reshape(-1, 2), 5126, "VEC2")}
    primitive.pop("indices", None)
    primitive["material"] = 0
    glb.g["materials"] = [{"name": "painted", "doubleSided": True, "alphaMode": "MASK", "alphaCutoff": 0.5,
                           "emissiveFactor": [1.0, 1.0, 1.0], "emissiveTexture": {"index": 1},
                           "pbrMetallicRoughness": {"baseColorTexture": {"index": 0},
                                                    "metallicFactor": 0.0, "roughnessFactor": 1.0}}]
    glb.g["images"] = [{"name": "painted"}, {"name": "glow"}]
    glb.g["textures"] = [{"source": 0, "sampler": 0}, {"source": 1, "sampler": 0}]
    glb.g["samplers"] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}]
    glb.images = {0: encode(pictures[0], True), 1: encode(pictures[1], False)}
    for unused in ("extensionsUsed", "extensionsRequired"):
        glb.g.pop(unused, None)
    glb.g["nodes"] = [{"name": "forge_knight", "mesh": 0}]
    glb.g["scenes"] = [{"nodes": [0]}]
    glb.g["scene"] = 0
    return glb


# ---------------------------------------------------------------- the monsters
def fire_golem(source):
    model = Model(Glb(source("fire_golem_anim.glb")))
    for name, clip, loop in (("idle", "Idle1", True), ("walk", "Walk", True), ("attack", "Attack1", False),
                             ("death", "Death", False)):
        base, seconds = model.own(clip)
        model.clip(name, seconds, base, loop=loop)
    stand = model.clips["idle"][1]
    spine, neck = "G_Fire Spine", "G_Fire Neck"
    arm = ("G_Fire L UpperArm", "G_Fire R UpperArm")
    fore = ("G_Fire L Forearm", "G_Fire R Forearm")
    # Both fists over its head, then into the ground with everything it weighs.
    high = {spine: pose(x=-22), neck: pose(x=10), arm[0]: pose(x=-158, y=-12), arm[1]: pose(x=-158, y=12),
            fore[0]: pose(x=-26), fore[1]: pose(x=-26), "motion": pose(at=(0, 0.14, -0.3), size=(0.95, 1.08, 0.95))}
    higher = {**high, spine: pose(x=-30), arm[0]: pose(x=-176, y=-10), arm[1]: pose(x=-176, y=10),
              "motion": pose(x=-5, at=(0, 0.24, -0.42), size=(0.93, 1.11, 0.93))}
    sunk = {spine: pose(x=34), neck: pose(x=-22), arm[0]: pose(x=-34, y=-8), arm[1]: pose(x=-34, y=8),
            fore[0]: pose(x=12), fore[1]: pose(x=12), "motion": pose(x=5, at=(0, -0.08, 0.4), size=(1.08, 0.92, 1.08))}
    model.clip("slam", 1.2, cycled(stand, 1), keys(
        (0.0, {}), (0.4, high, "out"), (0.62, higher), (0.75, sunk, "in"),
        (0.86, {**sunk, "motion": pose(x=4, at=(0, -0.04, 0.38), size=(1.02, 0.98, 1.02))}, "out"), (1.0, sunk)))
    model.clip("wedged", 1.0, cycled(stand, 1), lambda u: {
        **{name: {"turn": list(zip("xyz", map(float, value[0])))} for name, value in sunk.items() if name != "motion"},
        spine: {"turn": [("x", 34 - 6 * max(wave(u, 2), 0)), ("z", 5 * wave(u))]},
        neck: {"turn": [("x", -22 + 12 * wave(u, 2))]},
        "motion": {"turn": [("x", 5)], "shift": (0.04 * wave(u), -0.08 + 0.07 * max(wave(u, 2), 0), 0.4),
                   "grow": (1.04, 0.95, 1.04)}}, True)
    model.clip("wrench", 0.8, cycled(stand, 1), keys(
        (0.0, sunk), (0.35, {**sunk, spine: pose(x=44), "motion": pose(x=9, at=(0, -0.18, 0.46), size=(1.12, 0.86, 1.12))}),
        (0.62, {spine: pose(x=-22), neck: pose(x=8), arm[0]: pose(x=-70), arm[1]: pose(x=-70),
                "motion": pose(at=(0, 0.14, -0.3), size=(0.94, 1.08, 0.94))}, "out"), (1.0, {})))
    model.build(height=3.0)
    return model.glb


def slag_brute(source):
    glb = Glb(source("rock_monster.glb"))
    glow = new_texture(glb, 0, brute_glow)
    retexture(glb, 0, brute_skin)
    glb.g["materials"][0]["emissiveTexture"] = glow
    glb.g["materials"][0]["emissiveFactor"] = [1, 1, 1]
    model = Model(glb)
    for name, clip, loop in (("idle", "idle", True), ("walk", "walk", True), ("attack", "attack", False),
                             ("death", "Death", False)):
        base, seconds = model.own(clip)
        model.clip(name, seconds, base, loop=loop)
    model.build(height=3.4)
    return model.glb


# The wasp's wing, a scythe blade drawn flat: x along the wing from its root, y towards the head, both
# in lengths of the wing it came with. Each blade is (leading edge, trailing edge back to the root,
# veins' ends, degrees it is turned towards the head).
WASP_WING = [([(0, .05), (.3, .2), (.62, .24), (.95, .16), (1.18, 0), (1.34, -.36)],
              [(1.02, -.14), (.74, -.18), (.44, -.14), (.16, -.08), (0, -.05)],
              [(1.34, -.36), (1.02, -.14), (.74, -.18)], 0)]


def triangulate(outline):
    """Ear clipping: the triangles, as indices, of a simple polygon."""
    points = np.array(outline, float)
    order = list(range(len(points)))
    x, y = points.T
    if (x * np.roll(y, -1) - np.roll(x, -1) * y).sum() < 0:
        order.reverse()

    def turn(a, b, c):
        u, v = points[b] - points[a], points[c] - points[a]
        return u[0] * v[1] - u[1] * v[0]

    out = []
    while len(order) > 3:
        for i in range(len(order)):
            a, b, c = order[i - 1], order[i], order[(i + 1) % len(order)]
            if turn(a, b, c) <= 1e-12:
                continue
            if any(turn(a, b, p) >= 0 and turn(b, c, p) >= 0 and turn(c, a, p) >= 0
                   for p in order if p not in (a, b, c)):
                continue
            out.append((a, b, c))
            order.pop(i)
            break
        else:
            raise SystemExit("a wing outline crosses itself")
    out.append(tuple(order))
    return out


def blade_wings(glb, blades):
    """Swaps the wasp's two egg-shaped wings for pointed ones on the same bones. Returns, per side
    (+1 left, -1 right), the frame and the lines the painter needs."""
    names = [glb.g["nodes"][j]["name"] for j in glb.g["skins"][0]["joints"]]
    worlds = glb.worlds(glb.pose())
    binds = glb.floats(glb.g["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    for ni, pi, points in glb.points(glb.pose()):
        primitive = glb.g["meshes"][glb.g["nodes"][ni]["mesh"]]["primitives"][pi]
        if glb.g["materials"][primitive["material"]]["name"] == "Wings":
            break
    frames, position, normal, joint = {}, [], [], []
    for side, bone in ((1, "Wing.l_025"), (-1, "Wing.r_035")):
        at = names.index(bone)
        node = glb.g["skins"][0]["joints"][at]
        root = worlds[node][:3, 3]
        mine = points[points[:, 0] * side > 0]
        long = 1.2 * np.linalg.norm(mine - root, axis=1).max()
        # Held out, up and swept back, the flat of the blade towards a camera looking down.
        along = np.array([0.66 * side, 0.55, -0.52])
        along /= np.linalg.norm(along)
        ahead = np.array([0.0, 0.0, 1.0]) - along * along[2]
        ahead /= np.linalg.norm(ahead)
        flat = np.cross(along, ahead)
        frame = SimpleNamespace(root=root, along=along, ahead=ahead, long=long, lead=[], trail=[], veins=[])
        back = np.linalg.inv(worlds[node] @ binds[at])
        for index, (lead, trail, veins, angle) in enumerate(blades):
            c, s_ = np.cos(np.radians(angle)), np.sin(np.radians(angle))

            def turned(p):
                return np.array([p[0] * c - p[1] * s_, p[0] * s_ + p[1] * c])

            outline = [turned(p) for p in lead + trail]
            frame.lead += [(turned(a), turned(b)) for a, b in zip(lead, lead[1:])]
            run = [lead[-1]] + trail
            frame.trail += [(turned(a), turned(b)) for a, b in zip(run, run[1:])]
            frame.veins += [(turned((.06, .02)), turned(end)) for end in veins]
            # A hair apart, so that two blades of one side do not flicker where they cross.
            # Twisted and drooping a little, so that no view catches the whole blade edge-on.
            world = [root + long * (p[0] * along + p[1] * ahead + side * flat * (0.6 * p[0] * p[1] - 0.1 * p[0] ** 2))
                     + flat * 0.006 * index for p in outline]
            for triangle in triangulate(outline):
                kept = np.array([world[i] for i in triangle]) @ back[:3, :3].T + back[:3, 3]
                n = np.cross(kept[1] - kept[0], kept[2] - kept[0])
                if n[1] < 0:
                    kept, n = kept[::-1], -n
                position += list(kept)
                normal += [n / np.linalg.norm(n)] * 3
                joint += [[at, 0, 0, 0]] * 3
        frames[side] = frame
    primitive.pop("indices", None)
    primitive["attributes"] = {
        "POSITION": glb.add(position, 5126, "VEC3", True), "NORMAL": glb.add(normal, 5126, "VEC3"),
        "TEXCOORD_0": glb.add(np.zeros((len(position), 2)), 5126, "VEC2"),
        "JOINTS_0": glb.add(joint, 5123, "VEC4"),
        "WEIGHTS_0": glb.add(np.tile([1.0, 0, 0, 0], (len(position), 1)), 5126, "VEC4")}
    return frames


def off_lines(points, lines):
    """For flat points (N x 2), the distance to the closest of the line pieces."""
    best = np.full(len(points), 9.0)
    for a, b in lines:
        t = np.clip((points - a) @ (b - a) / max((b - a) @ (b - a), 1e-12), 0, 1)
        best = np.minimum(best, np.linalg.norm(points - a - t[:, None] * (b - a), axis=1))
    return best


def ember_wasp(source):
    glb = Glb(source("cartoony_wasp_animated.glb"))
    picture = decode(glb.image(0))

    def heights():
        all_of_it = np.vstack([p for _, _, p in glb.points(glb.pose())])
        return all_of_it[:, 1].max() - all_of_it[:, 1].min()

    before = heights()
    frames = blade_wings(glb, WASP_WING)
    # build() sizes by total height: keep the body the size it was, whatever the wings reach.
    taller = heights() / before

    def zone_of(face):
        if face.material == "Wings":
            return "wing"
        red, green, blue = np.median(face.texel, axis=0)
        yellow = red > 0.6 and green > 0.45 and blue < 0.3
        grey = not yellow and red > 0.4 and blue > 0.4
        if "Leg" in face.bone:
            return "leg"
        if "Antenna" in face.bone:
            return "feeler"
        if grey:
            return "sting"
        if face.bone.startswith("Head"):
            return "head" if yellow else "eye"
        return "coat" if yellow else "band"

    def brush(t):
        x, y, z = t.p.T
        fuzz = noise(t.p, t.scale * 0.022, 51) - 0.5
        if t.zone == "eye":
            c = grad([(0.0, "ff9a10"), (0.55, "ffd428"), (1.0, "fff8b0")],
                     (y - y.min()) / max(np.ptp(y), 1e-6))
            return c * 0.15, c
        if t.zone == "wing":
            colour, shine = np.zeros((len(x), 3)), np.zeros((len(x), 3))
            for side, frame in frames.items():
                mine = x * side > 0
                offset = t.p[mine] - frame.root
                flat = np.stack([offset @ frame.along, offset @ frame.ahead], 1) / frame.long
                out = np.linalg.norm(flat, axis=1) + fuzz[mine] * 0.16
                c = grad([(0.05, "360810"), (0.4, "84141a"), (0.75, "d63c16"), (1.05, "ff8420"), (1.35, "ffc848")], out)
                thick = np.clip(1.3 - np.linalg.norm(flat, axis=1) * 0.6, 0.4, 1)
                vein = np.clip((0.034 * thick - off_lines(flat, frame.veins)) / 0.012, 0, 1)
                c = mix(c, srgb("2a050b"), vein)
                ember = np.clip((0.06 - off_lines(flat, frame.trail)) / 0.025, 0, 1)
                c = mix(c, srgb("ffbe34"), ember)
                spar = np.clip((0.07 - off_lines(flat, frame.lead)) / 0.02, 0, 1)
                c = mix(c, srgb("2e060c"), spar)
                colour[mine] = c
                shine[mine] = c * (0.18 + 0.6 * ember * (1 - spar))[:, None]
            return colour, shine
        if t.zone == "coat":
            c = grad([(0.2, "4a0c14"), (0.45, "8c1a18"), (0.7, "bc2e1c"), (1.0, "e45026")], t.high + fuzz * 0.3)
            return c, None
        if t.zone == "band":
            c = grad([(0.2, "d8400e"), (0.45, "ff7e18"), (0.75, "ffb02e"), (1.0, "ffd85a")], t.high + fuzz * 0.35)
            return c, c * 0.32
        if t.zone == "head":
            return grad([(0.3, "5a1014"), (0.6, "a8241a"), (0.85, "e0522a")], t.high + fuzz * 0.15), None
        if t.zone == "sting":
            c = grad([(0.0, "fff2c8"), (0.5, "e0a868"), (1.0, "7a3018")], (y - y.min()) / max(np.ptp(y), 1e-6))
            return c, c * (np.clip((0.55 - y) / 0.2, 0, 1) * 0.5)[:, None]
        if t.zone == "leg":
            return grad([(0.3, "ffb45a"), (0.42, "a8301a"), (0.6, "4c0e14"), (0.8, "7c1a18")], y), None
        out = np.clip((y - 1.21) / 0.2, 0, 1)
        c = grad([(0.0, "4c0e14"), (0.5, "a8281a"), (1.0, "ffb02e")], out)
        return c, c * (np.clip((out - 0.7) / 0.3, 0, 1) * 0.5)[:, None]

    hand_paint(glb, zone_of, brush, encode, picture=picture, clear=("wing",), alpha=0.9)
    model = Model(glb)
    for name, clip, loop, seconds in (("idle", "Idle_Flying", True, None), ("walk", "Idle_Flying", True, None),
                                      ("attack", "Attacking", False, 1.2), ("death", "Death", False, 1.6)):
        base, length = model.own(clip)
        move = None
        if name == "walk":
            move = lambda u: {"motion": {"turn": [("x", 14)], "shift": (0, 0.06 * wave(u, 4), 0)}}
        elif name == "death":
            move = lambda u: {"motion": {"shift": (0, -0.55 * rise(u, 0.2, 0.8), 0)}}
        model.clip(name, seconds or length, base, move, loop)
    hover, _ = model.own("Idle_Flying")
    tail = ("Thorax_Base", "Thorax1", "Thorax2")

    def curl(degrees):
        """The abdomen bent under, stinger forward (negative lifts it)."""
        return {name: pose(x=-degrees) for name in tail}

    model.clip("aim", 0.9, cycled(hover, 1), lambda u: {
        "motion": {"turn": [("x", -20), ("z", 2.5 * wave(u, 9))], "shift": (0, 0.03 * wave(u, 9), -0.1)},
        "Head": {"turn": [("x", 24)]},
        **{name: {"turn": [("x", -22 - 3 * wave(u, 6))]} for name in tail}}, True)
    model.clip("dive", 0.4, cycled(hover, 1), keys(
        (0.0, {"motion": pose(x=-20), **curl(22)}),
        (0.35, {"motion": pose(x=34, at=(0, -0.2, 0.3)), **curl(36)}, "out"),
        (1.0, {"motion": pose(x=28, at=(0, -0.3, 0.35)), **curl(40)})))
    # Sting wedged in a wall ahead: hanging off it, yanking side to side and getting nowhere.
    model.clip("stuck", 1.1, cycled(hover, 2), lambda u: {
        "motion": {"turn": [("x", -34 + 10 * max(wave(u, 3), 0)), ("y", 15 * wave(u, 2)), ("z", 10 * wave(u, 4))],
                   "shift": (0.07 * wave(u, 2), -0.12 + 0.05 * wave(u, 6), 0.26 - 0.16 * max(wave(u, 3), 0))},
        "Head": {"turn": [("x", 14 * wave(u, 3))]},
        **{name: {"turn": [("x", -52 + 6 * wave(u, 3))]} for name in tail}}, True)
    wedged = {"motion": pose(x=-34, at=(0, -0.12, 0.26)), **curl(52)}
    model.clip("pull", 0.5, cycled(hover, 1), keys(
        (0.0, wedged),
        (0.3, {"motion": pose(x=-18, at=(0, -0.12, 0.18), size=(0.9, 0.95, 1.18)), **curl(56)}),
        (0.55, {"motion": pose(x=-46, at=(0, 0.14, -0.55), size=(1.1, 1.06, 0.88)), **curl(4)}, "out"), (1.0, {})))
    model.build(height=1.5 * taller, hover=0.55)
    return model.glb


def cinder_beetle(source):
    glb = Glb(source("beetle_skalbagge.glb"))
    points = np.vstack([p for _, _, p in glb.points(glb.pose())])
    low, size = points.min(0), points.max(0) - points.min(0)
    found = []

    def eyes(triangles):
        # It faces +X.
        starts = [(low + size * (0.775, 0.43, 0.5 + 0.9 * side), (0, 0, -side)) for side in (-1, 1)]
        found.extend(stick_eyes(triangles, starts, (1, 0, 0), size[0] * 0.028, size[0] * 0.02))
        return [(triangle, "eye", "ScarabHead_013") for eye in found for triangle in eye.triangles]

    def zone_of(face):
        if "Leg" in face.bone:
            return "leg"
        if "Arm" in face.bone:
            return "mandible"
        if face.rel[0] > 0.72 and face.high > 0.62:
            return "horn"
        if "Head" in face.bone or "Neck" in face.bone:
            return "head"
        return "belly" if face.normal[1] < -0.35 else "shell"

    def brush(t):
        x, high = t.rel[:, 0], t.high
        mottle = noise(t.p, t.scale * 0.05, 21) - 0.5
        if t.zone == "eye":
            c = grad([(0.0, "ffc21a"), (1.0, "ffef70")], noise(t.p, t.scale * 0.02, 2))
            return c * 0.15, c
        if t.zone == "shell":
            # 0 on the seam down the back, 1 at the outer rim of the wing cases.
            wide = np.abs(t.p[:, 2] - (t.p[:, 2].min() + t.p[:, 2].max()) / 2) / (np.ptp(t.p[:, 2]) / 2)
            c = grad([(0.3, "24070e"), (0.55, "4c0e18"), (0.75, "7c1a18"), (0.95, "ac3018")], high + mottle * 0.18)
            # A long shine down each wing case and cinders along the seam.
            shine = np.exp(-((wide - 0.48) / 0.11) ** 2) * np.clip(t.n[:, 1] * 2 - 0.3, 0, 1)
            c = mix(c, srgb("e25a22"), shine * 0.7)
            gap, _, pick = cells(t.p, t.scale * 0.11)
            c = c * (0.92 + 0.16 * pick)[:, None]
            up = np.clip(t.n[:, 1] * 2, 0, 1)
            crack = np.clip((0.09 - gap) / 0.05, 0, 1) * np.clip((0.42 - wide) / 0.14, 0, 1)
            seam = np.maximum(np.clip(1 - wide / 0.07, 0, 1), crack) * up
            c = mix(c, srgb("a82a0c"), np.clip(1 - wide / 0.18, 0, 1) * up * 0.6)
            hot = grad([(0.0, "d0340c"), (1.0, "ffc234")], seam)
            return mix(c, hot, seam), hot * seam[:, None]
        if t.zone == "horn":
            out = (x - 0.72) / 0.28 * 0.5 + (high - 0.62) / 0.38 * 0.5
            c = grad([(0.0, "2a080e"), (0.45, "6a1614"), (0.75, "c8481e"), (1.0, "ffcc70")], out)
            return c, c * (np.clip((out - 0.6) / 0.4, 0, 1) * 0.4)[:, None]
        if t.zone == "head":
            return grad([(0.25, "300a10"), (0.6, "781c18")], high + mottle * 0.15), None
        if t.zone == "leg":
            c = grad([(0.02, "d89a5c"), (0.08, "843c22"), (0.16, "300c10"), (0.4, "5e1814")], high)
            return c, None
        if t.zone == "mandible":
            return grad([(0.1, "ffdc98"), (0.3, "8a3a22")], high), None
        band = (x / 0.085) % 1
        c = grad([(0.0, "6a2014"), (0.12, "6a2014"), (0.22, "f09a46"), (1.0, "b44a22")], band)
        return c, None

    hand_paint(glb, zone_of, brush, encode, extra=eyes)
    face(glb, -90)
    model = Model(glb)
    for name, clip, loop in (("idle", "idle", True), ("walk", "walk", True), ("attack", "taunt", False),
                             ("death", "death", False)):
        base, seconds = model.own(clip)
        move = lunge(0.5, 16) if name == "attack" else None
        model.clip(name, seconds, base, move, loop)
    body, head = "ScarabHub001_01", "ScarabHead"
    arms = ("ScarabLArm1", "ScarabRArm1")
    scuttle = model.clips["walk"][1]
    # Scraping slag together: head down, the forelegs raking in turn.
    model.clip("gather", 1.2, cycled(scuttle, 2), lambda u: {
        "motion": {"turn": [("x", 17 + 4 * wave(u, 4)), ("z", 5 * wave(u, 2))], "shift": (0, 0.1, 0.06 * wave(u, 4))},
        head: {"turn": [("x", 16 * max(wave(u, 2), 0))]},
        arms[0]: {"turn": [("x", -40 * max(wave(u, 2), 0))]},
        arms[1]: {"turn": [("x", -40 * max(-wave(u, 2), 0))]}}, True, ground=True)
    model.clip("push", 0.67, scuttle, lambda u: {
        "motion": {"turn": [("x", 21 + 4 * wave(u, 2)), ("z", 6 * wave(u))], "shift": (0, 0.14, 0.09 * abs(wave(u)))},
        head: {"turn": [("x", 16)]}}, True, ground=True)
    model.clip("attack", 1.0, cycled(scuttle, 1), keys(
        (0.0, {}), (0.36, {body: pose(x=20, at=(0, 0.14, -0.2)), head: pose(x=30)}),
        (0.5, {body: pose(x=-26, at=(0, 0.2, 0.45)), head: pose(x=-42)}, "in"),
        (0.66, {body: pose(x=-16, at=(0, 0.1, 0.35)), head: pose(x=-30)}, "out"), (1.0, {})))
    model.build(span=2.2)
    return model.glb


# Height and depth of the middle of the golem curled into a boulder, in metres of the finished model.
BALL = (1.32, 0.37)


def golem_slam(glb, model):
    """The golem's two-handed pound. Its shoulders do not hang from its trunk, so they are carried
    along here as the trunk bends; its arms are aimed, so the fists go where they are sent."""
    legs = Legs(glb)
    arms = {side: [model.node(n) for n in names] for side, names in
            ((1.0, ("Shoulder.l", "Frontarm.l", "Fingermiddel")), (-1.0, ("Shoulder.r", "Boulder.r")))}

    def trunk(lean=0.0, drop=0.0, ahead=0.0, tip=0.0, size=(1, 1, 1)):
        bend = np.radians(lean)
        # The shoulders' place off the trunk's pivot, in metres, before and after it bends.
        up, out = 0.6, 0.28
        shoulder = (0, up * np.cos(bend) - out * np.sin(bend) - up - drop, up * np.sin(bend) + out * np.cos(bend) - out)
        return {"motion": pose(x=tip, at=(0, 0, ahead), size=size), "Torso": pose(x=lean, at=(0, -drop, 0)),
                "Head": pose(x=-0.6 * lean), "Legup.l": pose(at=(0, -drop, 0)), "Legup.r": pose(at=(0, -drop, 0)),
                "Shoulder.l": pose(at=shoulder), "Shoulder.r": pose(at=shoulder)}

    body = keys(
        (0.0, {}), (0.2, trunk(lean=26, drop=0.55, tip=6, size=(1.06, 0.94, 1.06)), "out"),
        (0.3, trunk(lean=4, ahead=0.1, size=(0.95, 1.07, 0.95))), (0.44, trunk(lean=-20, tip=-10), "out"),
        (0.5, trunk(lean=-24, tip=-12)), (0.55, trunk(lean=42, drop=0.7, ahead=0.35, tip=12, size=(1.16, 0.84, 1.16)), "in"),
        (0.62, trunk(lean=36, drop=0.55, ahead=0.35, tip=10, size=(1.04, 0.96, 1.04)), "out"),
        (0.76, trunk(lean=38, drop=0.6, ahead=0.35, tip=10)), (1.0, {}))

    # (u, how far the arms are taken off their own hang, upper arm, forearm), for the left arm.
    back, high = ((0.45, -0.6, -0.65), (0.2, -0.7, -0.7)), ((0.3, 0.92, 0.1), (-0.14, 0.86, -0.5))
    smash = ((0.22, -0.42, 0.88), (-0.02, -0.86, 0.5))
    frames = [(0.0, 0.0, *back), (0.2, 1.0, *back), (0.3, 1.0, (0.6, 0.2, 0.75), (0.2, 0.7, 0.7)),
              (0.44, 1.0, *high), (0.5, 1.0, *high), (0.55, 1.0, *smash), (0.76, 1.0, *smash), (1.0, 0.0, *smash)]

    def pose_arms(u, pose_, place):
        i = 0
        while i < len(frames) - 2 and u > frames[i + 1][0]:
            i += 1
        a, b = frames[i], frames[i + 1]
        t = np.clip((u - a[0]) / (b[0] - a[0]), 0.0, 1.0)
        t = EASES["in" if b[0] == 0.55 else "smooth"](t)
        weight = a[1] + (b[1] - a[1]) * t
        for side, chain in arms.items():
            for segment, (node, child) in enumerate(zip(chain[:-1], chain[1:])):
                way = np.array(a[2 + segment]) * (1 - t) + np.array(b[2 + segment]) * t
                if len(chain) == 2:
                    # The boulder arm has no elbow: one line, leaning to where the other forearm goes.
                    way = way + 2.0 * (np.array(a[3]) * (1 - t) + np.array(b[3]) * t)
                way = place(way * np.array((side, 1.0, 1.0)), True)
                way /= np.linalg.norm(way)
                own = legs.at(pose_, child) - legs.at(pose_, node)
                own /= np.linalg.norm(own)
                legs.aim(pose_, node, child, own * (1 - weight) + way * weight)

    return body, pose_arms


def basalt_golem(source):
    glb = Glb(source("drugdor_the_golem_animated (1).glb"))
    # The model lights itself with its own picture: give the glow a picture of its own.
    glow = new_texture(glb, 0, lava_seams)
    for material in glb.g["materials"]:
        material["emissiveTexture"] = dict(glow)
    # A second coat for when it is broken open, swapped in by the game.
    pixels = decode(glb.image(image_of(glb, glb.g["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"])))
    pixels[..., :3] = molten_skin(pixels[..., :3])
    with open(os.path.join(OUT, "basalt_golem_molten.png"), "wb") as file:
        file.write(encode(pixels, True))
    painted = set()
    for material in range(len(glb.g["materials"])):
        index = image_of(glb, glb.g["materials"][material]["pbrMetallicRoughness"]["baseColorTexture"])
        if index not in painted:
            painted.add(index)
            retexture(glb, material, golem_skin)
    model = Model(glb)
    for name, clip, loop, seconds in (("idle", "Idle", True, None), ("walk", "Walk", True, None),
                                      ("attack", "Attack1", False, 1.8)):
        base, length = model.own(clip)
        model.clip(name, seconds or length, base, loop=loop)
    # It dies the way it rests in pieces: from standing into the pile.
    standing = model.base("Idle")(0.0)
    pile = model.base("IdlePieces")(0.0)

    def fall(u):
        f = rise(u, 0.05, 0.75) ** 1.6
        return [(a[0] + (b[0] - a[0]) * f, slerp(a[1], b[1], f), a[2] + (b[2] - a[2]) * f)
                for a, b in zip(standing, pile)]

    model.clip("death", 1.6, fall)
    stand = model.clips["idle"][1]
    jolt = {"motion": pose(x=-18, at=(0, 0.1, -0.45)), "Torso": pose(x=-16), "Head": pose(x=-22),
            "Shoulder.l": pose(z=30), "Shoulder.r": pose(z=-30)}
    knelt = {"motion": pose(x=14, at=(0, -0.55, -0.3)), "Torso": pose(x=22), "Head": pose(x=20), "Shoulder.l": pose(x=-18),
             "Shoulder.r": pose(x=-18)}
    model.clip("crack", 2.0, cycled(stand, 1), both(keys(
        (0.0, {}), (0.1, jolt, "out"), (0.32, knelt, "in"), (0.74, knelt), (1.0, {}, "back")),
        lambda u: {"motion": {"turn": [("z", 3.5 * wave(u, 14) * max(0, 1 - u / 0.6))]}}))

    # Armoured: pulls itself into a boulder, rolls, and comes apart into itself again.
    tuck = model.own("Defence3")[0]
    model.clip("curl", 0.7, tuck)
    model.clip("uncurl", 0.8, lambda u: tuck(1.0 - u))
    middle = np.array([0.0, BALL[0], BALL[1]])

    def rolled(u):
        turned = quat_mat(axis_quat("x", 360.0 * u)) @ middle
        return {"motion": {"turn": [("x", 360.0 * u)], "shift": tuple(middle - turned)}}

    model.clip("roll", 0.65, lambda u: tuck(1.0), rolled, True, ground=True)
    # Up off the floor, both arms hauled high over its head, and both fists brought down on the
    # ground with its whole back behind them: it lands 0.88 s in, when the fists hit.
    body, arms = golem_slam(glb, model)
    model.clip("leap", 1.6, cycled(stand, 1), body, legs=arms)
    # Its stones go round it, and it turns under them.
    model.clip("storm", 3.0, model.own("Defence1")[0],
               lambda u: {"motion": {"turn": [("y", 720.0 * u * u * (3.0 - 2.0 * u))]}}, close=0.15)

    # Broken: bent over, heaving, quick with its hands.
    hunch = {"Torso": pose(x=20), "Head": pose(x=-18), "Shoulder.l": pose(x=-14, z=10), "Shoulder.r": pose(x=-14, z=-10)}
    model.clip("idle_broken", 1.1, cycled(stand, 1), lambda u: {
        "Torso": {"turn": [("x", 20 + 6 * wave(u))]}, "Head": {"turn": [("x", -18), ("y", 8 * wave(u, 1, 0.25))]},
        "Shoulder.l": {"turn": [("x", -14), ("z", 10 + 5 * wave(u))]},
        "Shoulder.r": {"turn": [("x", -14), ("z", -10 - 5 * wave(u))]}}, True)
    base, length = model.own("Walk")
    model.clip("walk_broken", length * 0.6, base, lambda u: {
        "Torso": {"turn": [("x", 24), ("y", 9 * wave(u))]}, "Head": {"turn": [("x", -20)]},
        "Shoulder.l": {"turn": [("x", -16 - 22 * wave(u)), ("z", 10)]},
        "Shoulder.r": {"turn": [("x", -16 + 22 * wave(u)), ("z", -10)]}}, True)
    # Right hook then left, the first landing at 0.9 s like the smash it takes the place of.
    cocked = {"motion": pose(x=-4, at=(0, 0, -0.25)), "Torso": pose(x=4, y=-48), "Head": pose(x=-8, y=26),
              "Shoulder.r": pose(x=44, z=-28), "Boulder.r": pose(x=-20), "Shoulder.l": pose(x=-30)}
    hooked = {"motion": pose(x=8, at=(0, -0.1, 0.5)), "Torso": pose(x=20, y=46), "Head": pose(x=-10, y=-20),
              "Shoulder.r": pose(x=-92, y=34), "Boulder.r": pose(x=-10), "Shoulder.l": pose(x=36, z=26),
              "Frontarm.l": pose(x=-20)}
    back = {"motion": pose(x=8, at=(0, -0.1, 0.7)), "Torso": pose(x=20, y=-42), "Head": pose(x=-10, y=18),
            "Shoulder.l": pose(x=-96, y=-32), "Frontarm.l": pose(x=-12), "Shoulder.r": pose(x=26, z=-24)}
    model.clip("swipe", 1.6, cycled(stand, 1), keys(
        (0.0, hunch), (0.4, cocked, "out"), (0.48, cocked), (0.57, hooked, "in"), (0.64, hooked),
        (0.76, back, "in"), (0.84, back), (1.0, hunch)))
    model.build(height=3.6)
    return model.glb


def cinder_spider(source):
    glb = Glb(source("spider._low_poly.glb"))
    face(glb, 180)
    model = Model(glb)
    take = "Take 001"
    model.clip("idle", 2.0, model.base(take, 0.0, 2.0), loop=True, close=0.1)
    model.clip("walk", 1.0, model.base(take, 8.0, 10.0), lambda u: {"motion": {"shift": (0, 0.05 * abs(wave(u, 2)), 0)}},
               True, 0.15)
    model.clip("attack", 0.8, model.base(take, 4.0, 4.9), lunge(0.4, 10, 0.15))
    model.clip("death", 1.2, model.base(take, 6.2, 7.6))
    still = model.base(take, 0.0, 2.0)
    front = ("left_leg_front_2", "right_leg_front_2")
    # Weaving: the body bobs tail-up while the front legs comb the thread out, one then the other.
    model.clip("weave", 1.0, still, lambda u: {
        "body_01": {"turn": [("x", 24 + 6 * wave(u, 2))], "shift": (0, 0.14 + 0.06 * wave(u, 2), 0)},
        front[0]: {"turn": [("x", -62 * max(wave(u, 2), 0)), ("y", -24 * max(wave(u, 2), 0))]},
        front[1]: {"turn": [("x", -62 * max(-wave(u, 2), 0)), ("y", 24 * max(-wave(u, 2), 0))]},
        "right_chap_05": {"turn": [("y", 18 * wave(u, 4))]}, "left_chap_06": {"turn": [("y", -18 * wave(u, 4))]}}, True)
    model.clip("attack", 0.8, still, keys(
        (0.0, {}),
        (0.34, {"body_01": pose(x=-24, at=(0, 0.14, -0.14)), front[0]: pose(x=-55, z=18), front[1]: pose(x=-55, z=-18),
                "right_chap_05": pose(y=-28), "left_chap_06": pose(y=28)}),
        (0.5, {"body_01": pose(x=13, at=(0, 0.16, 0.42)), front[0]: pose(x=-8), front[1]: pose(x=-8),
               "right_chap_05": pose(y=22), "left_chap_06": pose(y=-22)}, "in"),
        (0.68, {"body_01": pose(x=7, at=(0, 0, 0.24))}, "out"), (1.0, {})))
    model.build(span=2.2)
    return model.glb


# Where the wolf's paws stand, and how it bears its hocks, in the source's own units.
WOLF_FRONT = (0.135, 0.10, 0.42)
WOLF_HIND = (0.14, 0.105, -0.40)


def paws(front=(0, 0, 0), hind=(0, 0, 0), curl=(0.0, 0.0), hock=32.0, wide=0.0):
    """The four paws at one moment: how far the front and hind pairs have moved from standing, how
    far they curl back (degrees) and how flat the hocks lie."""
    return [np.array(front, float) + (wide, 0, 0), np.array(front, float) + (-wide, 0, 0),
            np.array(hind, float) + (wide, 0, 0), np.array(hind, float) + (-wide, 0, 0),
            (curl[0], curl[0], curl[1], curl[1]), (hock, hock)]


def wolf_legs(glb, model):
    legs = Legs(glb)
    fore = [[model.node("Bip01 %s %s" % (side, part)) for part in ("UpperArm", "Forearm", "Hand", "Finger0_")]
            for side in "LR"]
    hind = [[model.node("Bip01 %s %s" % (side, part)) for part in ("Thigh", "Calf", "HorseLink", "Foot", "Toe0_")]
            for side in "LR"]

    def down(degrees):
        a = np.radians(degrees)
        return np.array([0, -np.sin(a), np.cos(a)])

    def stand(targets):
        """targets(u) -> [front left, front right, hind left, hind right offsets, curls, hocks]."""
        def pose_legs(u, pose, place):
            left, right, back_left, back_right, curl, hock = targets(u)
            for i, offset in enumerate((left, right)):
                upper, lower, paw, toe = fore[i]
                side = 1.0 if i == 0 else -1.0
                spot = np.array(WOLF_FRONT) * (side, 1, 1) + offset
                legs.reach(pose, upper, lower, paw, place(spot), place(np.array([side * 0.15, 0.1, -1.0]), True))
                legs.aim(pose, paw, toe, place(down(36 + curl[i]), True))
            for i, offset in enumerate((back_left, back_right)):
                thigh, calf, link, foot, toe = hind[i]
                side = 1.0 if i == 0 else -1.0
                spot = np.array(WOLF_HIND) * (side, 1, 1) + offset
                a = np.radians(hock[i])
                long = np.linalg.norm(legs.at(pose, foot) - legs.at(pose, link))
                top = spot + long * np.array([0, np.cos(a), -np.sin(a)])
                legs.reach(pose, thigh, calf, link, place(top), place(np.array([side * 0.2, 0.1, 1.0]), True))
                legs.aim(pose, link, foot, place(spot) - legs.at(pose, link))
                legs.aim(pose, foot, toe, place(down(46 + curl[2 + i]), True))
        return pose_legs

    return stand


def ash_wolf(source):
    glb = Glb(source("toon_mutant_wolf.glb"))
    retexture(glb, 0, wolf)
    model = Model(glb)
    stand = wolf_legs(glb, model)
    neck, skull = "Bip01 Neck_010", "Bip01 Head_012"
    loin, mid, chest = "Bip01 Spine_06", "Bip01 Spine1_", "Bip01 Spine3"
    tails = ("Bip01 Tail_046", "Bip01 Tail1_047", "Bip01 Tail2_048", "Bip01 Tail3_049")
    still = stand(lambda u: paws())

    model.clip("idle", 2.4, model.base(), lambda u: {
        "motion": {"shift": (0.03 * wave(u), 0.03 * wave(u, 2), 0)},
        chest: {"turn": [("x", 3 * wave(u, 2, -0.1))]},
        neck: {"turn": [("x", 10 + 6 * wave(u))]},
        skull: {"turn": [("x", -8), ("y", 14 * wave(u, 1, 0.25))]},
        tails[0]: {"turn": [("y", 16 * wave(u, 2))]},
        tails[2]: {"turn": [("y", 18 * wave(u, 2, -0.15))]}}, True, legs=still)

    def gallop(half, lift, pitch, heave, lean):
        """A rotary gallop: hind left, hind right, a stretched leap, front right, front left, and
        a gathered one. half is how far a paw reaches either side of standing."""
        duty = 0.3

        def step(u, late):
            t = (u - late) % 1.0
            if t < duty:
                return half * (1 - 2 * t / duty), 0.0, 0.0
            t = (t - duty) / (1 - duty)
            eased = t * t * (3 - 2 * t)
            return half * (2 * eased - 1), lift * np.sin(np.pi * t), np.sin(np.pi * t)

        def targets(u):
            out, curl = [], []
            # Front left, front right, hind left, hind right.
            for late, ahead in ((0.55, 0.06), (0.45, 0.06), (0.0, 0.05), (0.1, 0.05)):
                z, y, bent = step(u, late)
                out.append(np.array([0, y, z + ahead]))
                curl.append(bent)
            return [*out, (70 * curl[0], 70 * curl[1], 40 * curl[2], 40 * curl[3]),
                    (30 + 30 * curl[2], 30 + 30 * curl[3])]

        def body(u):
            gathered = np.cos(TAU * (u - 0.88))
            nose = -pitch * np.cos(TAU * (u - 0.2))
            return {"motion": {"turn": [("x", lean + nose)],
                               "shift": (0, heave * np.cos(2 * TAU * (u - 0.38)) - 0.04, 0.05 * wave(u))},
                    # The back arches as the hind legs come under and lies flat as they throw.
                    loin: {"turn": [("x", -9 * gathered)]}, mid: {"turn": [("x", 16 * gathered)]},
                    chest: {"turn": [("x", 5 * gathered)]},
                    neck: {"turn": [("x", 14 - 8 * gathered - 0.7 * nose)]}, skull: {"turn": [("x", -18 - 0.3 * nose)]},
                    tails[0]: {"turn": [("x", -12 + 16 * np.cos(TAU * (u - 0.02)))]},
                    tails[1]: {"turn": [("x", 14 * np.cos(TAU * (u - 0.14)))]},
                    tails[2]: {"turn": [("x", 16 * np.cos(TAU * (u - 0.26)))]},
                    tails[3]: {"turn": [("x", 18 * np.cos(TAU * (u - 0.38)))]}}
        return body, stand(targets)

    body, feet = gallop(0.27, 0.19, 7.0, 0.05, 2.0)
    model.clip("walk", 0.5, model.base(), body, True, legs=feet)
    body, feet = gallop(0.34, 0.24, 11.0, 0.08, 6.0)
    model.clip("dash", 0.42, model.base(), body, True, legs=feet)
    model.clip("hit", 0.4, model.base(), flinch(), legs=still)
    model.clip("death", 1.4, model.base(), both(topple(0.25, 1.4), lambda u: {
        neck: {"turn": [("x", 30 * rise(u, 0.3, 0.8))]},
        tails[0]: {"turn": [("x", -20 * rise(u, 0.4, 0.9))]}}))

    def poses(*frames):
        """Keyframes of a whole-body move and its paws: (u, body pose, paws, ease)."""
        body = keys(*[(f[0], f[1], *f[3:]) for f in frames])

        def targets(u):
            i = 0
            while i < len(frames) - 2 and u > frames[i + 1][0]:
                i += 1
            a, b = frames[i], frames[i + 1]
            t = np.clip((u - a[0]) / max(b[0] - a[0], 1e-6), 0.0, 1.0)
            t = EASES[b[3] if len(b) > 3 else "smooth"](t)
            out = [a[2][k] + (b[2][k] - a[2][k]) * t for k in range(4)]
            curl = tuple(x + (y - x) * t for x, y in zip(a[2][4], b[2][4]))
            hock = tuple(x + (y - x) * t for x, y in zip(a[2][5], b[2][5]))
            return [*out, curl, hock]
        return body, stand(targets)

    home = paws()
    # Sat back on its haunches, chest high, nose to the sky.
    sat = {"motion": pose(x=-27, at=(0, -0.2, -0.02)), neck: pose(x=-30), skull: pose(x=-34), chest: pose(x=-8),
           tails[0]: pose(x=30), tails[1]: pose(x=16)}
    low = {"motion": pose(x=12, at=(0, -0.12, 0.03)), neck: pose(x=28), skull: pose(x=8), tails[0]: pose(x=-14)}
    sitting = paws(front=(0, 0, -0.02), hind=(0, 0, 0.14), hock=78.0, wide=0.02)
    body, feet = poses((0.0, {}, home), (0.14, low, home, "out"), (0.42, sat, sitting, "back"),
                       (0.52, {**sat, skull: pose(x=-40), neck: pose(x=-34)}, sitting),
                       (0.62, {**sat, skull: pose(x=-30, z=6)}, sitting), (0.72, {**sat, skull: pose(x=-42, z=-6)}, sitting),
                       (0.84, sat, sitting), (1.0, {}, home))
    model.clip("howl", 0.8, model.base(), body, legs=feet)

    # Flat to the ground, rump up, ears to the prey: the moment before it goes.
    coiled = {"motion": pose(x=12, at=(0, -0.19, -0.16)), loin: pose(x=-6), chest: pose(x=6), neck: pose(x=22),
              skull: pose(x=-30), tails[0]: pose(x=30), tails[2]: pose(x=14)}
    coil_paws = paws(front=(0, 0, 0.1), hind=(0, 0, 0.03), hock=52.0, wide=0.05)
    # Thrown: stretched from claw to tail, hind legs trailing.
    sprung = {"motion": pose(x=-22, at=(0, 0.34, 0.3)), loin: pose(x=8), chest: pose(x=-8), neck: pose(x=6),
              skull: pose(x=-10), tails[0]: pose(x=-8), tails[2]: pose(x=-16)}
    sprung_paws = paws(front=(0, 0.56, 0.62), hind=(0, 0.14, -0.14), curl=(-30.0, 40.0), hock=62.0, wide=0.04)
    # Down on the prey, forepaws first, jaws driving in.
    pinned = {"motion": pose(x=20, at=(0, -0.06, 0.48)), loin: pose(x=-10), mid: pose(x=8), neck: pose(x=10),
              skull: pose(x=28), tails[0]: pose(x=-36), tails[2]: pose(x=-22)}
    pin_paws = paws(front=(0, 0, 0.66), hind=(0, 0.2, 0.16), curl=(-10.0, 30.0), hock=46.0, wide=0.09)
    landed = paws(front=(0, 0, 0.6), hind=(0, 0, 0.34), hock=40.0, wide=0.07)
    body, feet = poses((0.0, {}, home), (0.34, coiled, coil_paws, "out"), (0.42, coiled, coil_paws),
                       (0.54, sprung, sprung_paws, "out"), (0.63, pinned, pin_paws, "in"),
                       (0.72, {**pinned, skull: pose(x=8, z=24), neck: pose(x=8, y=16)}, landed, "out"),
                       (0.8, {**pinned, skull: pose(x=8, z=-24), neck: pose(x=8, y=-16)}, landed),
                       (1.0, {}, home))
    model.clip("attack", 0.9, model.base(), body, legs=feet)

    body, feet = poses((0.0, {}, home), (0.55, coiled, coil_paws, "out"),
                       (0.78, {**coiled, "motion": pose(x=12, at=(0.035, -0.2, -0.17)), tails[0]: pose(x=30, y=22)},
                        coil_paws),
                       (1.0, {**coiled, "motion": pose(x=12, at=(-0.035, -0.2, -0.18)), tails[0]: pose(x=30, y=-22)},
                        coil_paws))
    model.clip("crouch", 0.45, model.base(), body, legs=feet)
    body, feet = poses((0.0, coiled, coil_paws), (0.34, sprung, sprung_paws, "out"),
                       (0.7, {**sprung, "motion": pose(x=4, at=(0, 0.3, 0.4))}, sprung_paws),
                       (1.0, pinned, pin_paws, "in"))
    model.clip("leap", 0.4, model.base(), body, legs=feet)

    # Caught out. It is knocked up off its forepaws and crashes down on its chest ("daze"), lies
    # sprawled with its head rolling ("reel"), then heaves up and shakes it off ("shake").
    slumped = {"motion": pose(x=8, z=13, at=(0, -0.23, -0.1)), chest: pose(z=-6), neck: pose(x=34), skull: pose(x=16),
               tails[0]: pose(x=26), tails[1]: pose(x=18)}
    sprawl = paws(front=(0, 0, 0.3), hind=(0, 0, 0.2), hock=74.0, wide=0.13)
    jolted = {"motion": pose(x=-26, at=(0, 0.26, -0.2)), neck: pose(x=-24), skull: pose(x=-34, z=14),
              tails[0]: pose(x=-24)}
    reared = paws(front=(0, 0.3, 0.14), hind=(0, 0, -0.04), curl=(50.0, 0.0), hock=48.0, wide=0.06)
    body, feet = poses((0.0, {}, home), (0.26, jolted, reared, "out"), (0.62, slumped, sprawl, "in"),
                       (0.78, {**slumped, "motion": pose(x=3, z=10, at=(0, -0.15, -0.1))}, sprawl, "out"),
                       (1.0, slumped, sprawl, "in"))
    model.clip("daze", 0.55, model.base(), body, legs=feet)

    def lolling(u):
        """Flat on its chest while the head goes slowly round, a forepaw twitching."""
        twitch = max(wave(u, 2), 0.0)
        left, right, back_left, back_right, curl, hock = sprawl
        return [left + (0, 0.07 * twitch, -0.05 * twitch), right, back_left, back_right,
                (45 * twitch, 0.0, curl[2], curl[3]), hock]

    model.clip("reel", 1.2, model.base(), lambda u: {
        "motion": {"turn": [("x", 8 + 2 * wave(u, 2)), ("z", 13 + 4 * wave(u))], "shift": (0.03 * wave(u), -0.23, -0.1)},
        chest: {"turn": [("z", -6 + 5 * wave(u, 1, -0.15))]},
        neck: {"turn": [("x", 30 + 12 * wave(u, 1, 0.25)), ("y", 26 * wave(u))]},
        skull: {"turn": [("x", 12 + 10 * wave(u, 1, 0.2)), ("y", 14 * wave(u, 1, -0.1)), ("z", 26 * wave(u, 1, -0.2))]},
        tails[0]: {"turn": [("x", 26), ("y", 10 * wave(u))]}, tails[1]: {"turn": [("x", 18)]}}, True,
        legs=stand(lolling))

    up = {"motion": pose(x=-3, at=(0, -0.04, -0.02)), neck: pose(x=14), skull: pose(x=6)}
    body, feet = poses((0.0, slumped, sprawl), (0.34, up, home, "back"), (1.0, {}, home))

    def shudder(u):
        """The whole wolf shaking its head clear, from the nose back to the tail."""
        much = np.clip((u - 0.3) / 0.1, 0, 1) * np.clip((0.92 - u) / 0.12, 0, 1)
        return {skull: {"turn": [("z", 40 * much * wave(u, 5))]}, neck: {"turn": [("y", 20 * much * wave(u, 5, -0.1))]},
                chest: {"turn": [("z", 14 * much * wave(u, 5, -0.22))]},
                loin: {"turn": [("z", 12 * much * wave(u, 5, -0.36))]},
                tails[0]: {"turn": [("y", 30 * much * wave(u, 5, -0.5))]}}

    model.clip("shake", 0.7, model.base(), both(body, shudder), legs=feet)

    # Back on its feet after a pounce. The leap ends well ahead of the unit; this brings the model
    # home over the same time wolf.gd slides the unit forward, so the paws stay where they landed.
    body, feet = poses((0.0, pinned, pin_paws),
                       (0.3, {"motion": pose(x=9, at=(0, -0.16, 0.34)), neck: pose(x=18), skull: pose(x=-6),
                              tails[0]: pose(x=-10)}, landed, "out"),
                       (0.66, {"motion": pose(x=-5, at=(0, 0.02, 0.14)), neck: pose(x=-6), tails[0]: pose(x=14)},
                        paws(front=(0, 0.05, 0.22), hind=(0, 0.06, 0.1)), "smooth"),
                       (1.0, {}, home))
    model.clip("recover", 0.5, model.base(), body, legs=feet)
    model.build(span=2.8)
    return model.glb


def spore_fiend(source):
    glb = Glb(source("spike_mushroom.glb"))
    mushroom_parts(glb)
    model = Model(glb)
    rest = model.base()
    model.clip("idle", 2.0, rest, lambda u: {
        "motion": {"grow": (1 - 0.02 * wave(u), 1 + 0.04 * wave(u), 1 - 0.02 * wave(u))},
        "spine2_01": {"turn": [("x", 3 * wave(u))]}, "spine4_03": {"turn": [("x", 6 * wave(u, 1, -0.2))]}}, True)
    for name, clip, loop, seconds in (("walk", "SpikeMushroom_rig_walk", True, 1.2),
                                      ("attack", "SpikeMushroom_rig_attack", False, 1.1),
                                      ("death", "SpikeMushroom_rig_die", False, 1.6)):
        base, _ = model.own(clip)
        model.clip(name, seconds, base, lunge(0.3, 8) if name == "attack" else None, loop)
    stem = ("spine2_01", "spine4_03")
    swell, spikes = "inflate_controller", "spike_out_controller_05"
    # Gulps, leans back swelling fit to burst, then snaps forward and lets the gob fly.
    gulped = {"motion": pose(x=-8, size=(1.18, 0.82, 1.18)), spikes: pose(size=1.25), stem[1]: pose(x=14)}
    full = {"motion": pose(x=-20, at=(0, 0.1, -0.22), size=(1.14, 1.12, 1.14)), swell: pose(size=1.75),
            spikes: pose(size=1.6), stem[0]: pose(x=-22), stem[1]: pose(x=-38)}
    spat = {"motion": pose(x=26, at=(0, -0.04, 0.34), size=(0.86, 0.9, 1.2)), swell: pose(size=0.7),
            spikes: pose(size=0.9), stem[0]: pose(x=24), stem[1]: pose(x=44)}
    model.clip("spit", 1.3, rest, keys(
        (0.0, {}), (0.2, gulped, "out"), (0.48, full), (0.55, {**full, "motion": pose(x=-24, at=(0, 0.14, -0.28),
                                                                                     size=(1.2, 1.16, 1.2))}),
        (0.62, spat, "in"), (0.78, {**spat, "motion": pose(x=8, size=(1.1, 0.88, 1.1))}, "out"), (1.0, {})))
    model.build(height=1.5)
    return join(model.glb)


def fire_slime(source):
    glb = Glb(source("slime_fire.glb"))
    box = Box(glb)
    bones = [("base", None, box.at(0.5, 0.0, 0.5)), ("body", "base", box.at(0.5, 0.15, 0.5)),
             ("tip", "body", box.at(0.5, 0.65, 0.5))]

    def weigh(p, parts, name):
        _, y, _ = box.frac(p)
        tip = smooth(0.6, 0.95, y)
        low = 1 - smooth(0.0, 0.25, y)
        return {"tip": tip, "base": low * (1 - tip), "body": (1 - tip) * (1 - low)}

    rig(glb, bones, weigh)
    model = Model(glb)
    rest = model.base()

    def squash(amount):
        return {"grow": (1 - amount * 0.5, 1 + amount, 1 - amount * 0.5)}

    model.clip("idle", 1.6, rest, lambda u: {"body": squash(0.07 * wave(u)),
                                             "tip": {"turn": [("z", 9 * wave(u, 1, 0.25)), ("x", 5 * wave(u, 2))]}}, True)

    def hop(u):
        # Crouch, spring, hang, splat: the squash leads the jump and the tip trails it.
        air = max(np.sin(np.pi * np.clip((u - 0.18) / 0.62, 0, 1)), 0)
        crouch = np.exp(-((u - 0.1) / 0.08) ** 2)
        splat = np.exp(-((u - 0.86) / 0.07) ** 2)
        stretch = np.exp(-((u - 0.28) / 0.1) ** 2)
        return {"motion": {"shift": (0, 0.6 * air, 0), "turn": [("x", 10 * wave(u, 1, -0.1))]},
                "body": squash(0.3 * stretch + 0.08 * air - 0.26 * crouch - 0.32 * splat),
                "tip": {"turn": [("x", -26 * wave(u, 1, -0.3))]}}

    model.clip("walk", 0.8, rest, hop, True)
    model.clip("attack", 1.0, rest, keys(
        (0.0, {}), (0.3, {"body": pose(size=(1.28, 0.62, 1.28)), "tip": pose(x=-20), "motion": pose(x=-8, at=(0, 0, -0.18))}),
        (0.45, {"body": pose(size=(0.82, 1.4, 0.82)), "motion": pose(x=20, at=(0, 0.55, 0.45))}, "out"),
        (0.55, {"body": pose(size=(1.42, 0.55, 1.42)), "tip": pose(x=30), "motion": pose(x=4, at=(0, 0, 0.9))}, "in"),
        (0.72, {"body": pose(size=(0.9, 1.15, 0.9)), "tip": pose(x=-16), "motion": pose(at=(0, 0.1, 0.55))}, "out"),
        (1.0, {}, "smooth")))
    # Jumping into a bigger one: a deep crouch and a long thin dive.
    model.clip("merge", 0.45, rest, keys(
        (0.0, {}), (0.3, {"body": pose(size=(1.35, 0.55, 1.35))}),
        (0.65, {"body": pose(size=(0.65, 1.55, 0.65)), "motion": pose(x=55, at=(0, 0.9, 0.2))}, "out"),
        (1.0, {"body": pose(size=(0.4, 0.5, 0.4)), "motion": pose(x=120, at=(0, 0.35, 0.5))}, "in")))
    # Swallowing one: three wobbles that die away.
    model.clip("gulp", 0.7, rest, keys(
        (0.0, {}), (0.14, {"body": pose(size=(1.4, 0.68, 1.4)), "tip": pose(z=25)}, "out"),
        (0.34, {"body": pose(size=(0.78, 1.34, 0.78)), "tip": pose(z=-22)}),
        (0.54, {"body": pose(size=(1.2, 0.84, 1.2)), "tip": pose(z=14)}),
        (0.74, {"body": pose(size=(0.92, 1.1, 0.92)), "tip": pose(z=-7)}), (1.0, {})))
    model.clip("death", 1.3, rest, keys(
        (0.0, {}), (0.18, {"body": pose(size=(0.8, 1.35, 0.8)), "tip": pose(x=-25)}, "out"),
        (0.45, {"body": pose(size=(1.5, 0.45, 1.5))}, "in"), (0.6, {"body": pose(size=(1.3, 0.62, 1.3))}, "out"),
        (1.0, {"motion": pose(size=(1.8, 0.08, 1.8))})))
    model.build(height=1.2)
    return model.glb


FLAME = {"flesh": [(0.0, "e0400a"), (0.45, "ff7e10"), (0.75, "ffae1e"), (1.0, "ffdc4c")], "socket": "3a0c04",
         "plate": [(0.2, "271a22"), (0.55, "4a3038"), (0.85, "70484a")],
         "fist": [(0.0, "1e1216"), (0.4, "44282c")], "rune": [(0.0, "f06a0a"), (1.0, "ffe45a")],
         "bone": [(0.3, "a87448"), (0.6, "e8c48c")]}
CRIMSON_FIRE = {"flesh": [(0.0, "5a0508"), (0.45, "9c100e"), (0.75, "d0260e"), (1.0, "f4581c")], "socket": "200204",
                "plate": [(0.2, "12090d"), (0.55, "2c1218"), (0.85, "4c1c20")],
                "fist": [(0.0, "100709"), (0.4, "2a0d10")], "rune": [(0.0, "c81408"), (1.0, "ff7a34")],
                "bone": [(0.3, "4a2420"), (0.6, "8a4a38")]}


def elemental(source, node_name, palette, caster, yaw):
    """One of the two elementals the source file holds side by side, each turned its own way. Both
    are repainted flat from the fire twin's picture, which has the same layout."""
    glb = Glb(source("fire_and_ice_elemental.glb"))
    face(glb, yaw)

    def mine(prefix):
        return [i for i, n in enumerate(glb.g["nodes"]) if "mesh" in n and n.get("name", "").startswith(prefix)]

    keep = mine(node_name)
    fire = glb.g["meshes"][glb.g["nodes"][mine("Skull001")[0]]["mesh"]]["primitives"][0]["material"]
    reference = glb.g["materials"][fire]["pbrMetallicRoughness"]["baseColorTexture"]
    picture = decode(glb.image(image_of(glb, reference)))
    # Softened, so that the grain and the hairline scratches of the original do not come through.
    picture = np.stack([blur(picture[..., k], 3) for k in range(4)], -1)
    box = Box(glb, keep)
    bones = [("body", None, box.at(0.5, 0.45, 0.5)), ("head", "body", box.at(0.5, 0.72, 0.55)),
             ("arm_L", "body", box.at(0.76, 0.74, 0.5)), ("arm_R", "body", box.at(0.24, 0.74, 0.5)),
             ("fore_L", "arm_L", box.at(0.85, 0.5, 0.5)), ("fore_R", "arm_R", box.at(0.15, 0.5, 0.5)),
             ("tail", "body", box.at(0.5, 0.32, 0.5)), ("tail2", "tail", box.at(0.5, 0.17, 0.5))]

    def weigh(p, parts, name):
        x, y, z = box.frac(p)
        # Small pieces (studs, chains) stay whole, placed by their middle.
        for part in np.unique(parts):
            mask = parts == part
            if mask.sum() < 250:
                x = np.where(mask, x[mask].mean(), x)
                y = np.where(mask, y[mask].mean(), y)
        # Low down the fists reach in close to the belly; they are the arm's all the same.
        low = 1 - smooth(0.52, 0.62, y)
        out = np.abs(x - 0.5)
        arm = smooth(0.22 - 0.12 * low, 0.3 - 0.165 * low, out) * (1 - smooth(0.74, 0.88, y))
        fore = arm * (1 - smooth(0.46, 0.55, y))
        head = smooth(0.72, 0.82, y) * (1 - smooth(0.14, 0.22, np.abs(x - 0.5)))
        tail = (1 - smooth(0.26, 0.38, y)) * (1 - arm)
        tip = tail * (1 - smooth(0.13, 0.22, y))
        upper = arm - fore
        return limbs("body", {"arm_L": upper * (x > 0.5), "arm_R": upper * (x <= 0.5),
                              "fore_L": fore * (x > 0.5), "fore_R": fore * (x <= 0.5),
                              "head": head, "tail": tail - tip, "tail2": tip})

    rig(glb, bones, weigh, keep)

    def zone_of(f):
        hue, sat, value = hsv(f.texel)
        if sat.mean() < 0.62 and value.mean() > 0.5:
            return "bone"
        if ((sat > 0.8) & (value > 0.82)).mean() >= 0.75 and not f.bone.startswith("fore"):
            return "flesh"
        return "fist" if f.bone.startswith("fore") and f.high < 0.42 else "plate"

    def brush(t):
        size = t.scale
        hue, sat, value = hsv(t.old)
        _, _, pick = cells(t.p, size * 0.17, 17)
        if t.zone == "flesh":
            c = grad(palette["flesh"], t.high + 0.16 * (noise(t.p, size * 0.16, 5) - 0.5))
            c = c * (0.94 + 0.12 * pick)[:, None]
            dark = np.clip((0.42 - value) / 0.12, 0, 1)
            c = mix(c, srgb(palette["socket"]), dark)
            return c, c * (0.5 * (1 - dark))[:, None]
        if t.zone == "bone":
            return grad(palette["bone"], t.high + 0.2 * (pick - 0.5)), None
        c = grad(palette[t.zone], t.high) * (0.88 + 0.24 * pick)[:, None]
        rune = np.clip((sat - 0.72) / 0.1, 0, 1) * np.clip((value - 0.6) / 0.18, 0, 1)
        hot = grad(palette["rune"], np.clip((value - 0.6) / 0.4, 0, 1))
        return mix(c, hot, rune), hot * (rune * 0.9)[:, None]

    hand_paint(glb, zone_of, brush, encode, picture=picture)
    model = Model(glb)
    rest = model.base()
    model.clip("idle", 2.4, rest, lambda u: {
        "motion": {"shift": (0, 0.1 * wave(u), 0), "turn": [("x", 2)]},
        "tail": {"turn": [("x", 8 + 9 * wave(u, 1, -0.2)), ("z", 7 * wave(u))]},
        "tail2": {"turn": [("x", 6 + 14 * wave(u, 1, -0.38)), ("z", 13 * wave(u, 1, -0.2))]},
        "arm_L": {"turn": [("x", 4), ("z", 5 + 1.5 * wave(u, 1, -0.1))]},
        "arm_R": {"turn": [("x", 4), ("z", -5 - 1.5 * wave(u, 1, -0.1))]},
        "fore_L": {"turn": [("x", -18)]}, "fore_R": {"turn": [("x", -18)]},
        "head": {"turn": [("x", 2 * wave(u, 1, 0.3))]}}, True)
    # It flies: tipped into the way it goes, the tail streaming behind, the fists carried low and
    # still.
    model.clip("walk", 1.2, rest, lambda u: {
        "motion": {"shift": (0, 0.06 * wave(u), 0), "turn": [("x", 17 + 1.5 * wave(u, 1, 0.25)), ("z", 2.5 * wave(u))]},
        "tail": {"turn": [("x", 30 + 6 * wave(u, 2)), ("z", 5 * wave(u, 1, -0.2))]},
        "tail2": {"turn": [("x", 34 + 11 * wave(u, 2, -0.18)), ("z", 9 * wave(u, 1, -0.4))]},
        "arm_L": {"turn": [("x", 24 + 2 * wave(u, 1, -0.15)), ("z", 9)]},
        "arm_R": {"turn": [("x", 24 + 2 * wave(u, 1, -0.15)), ("z", -9)]},
        "fore_L": {"turn": [("x", -30)]}, "fore_R": {"turn": [("x", -30)]},
        "head": {"turn": [("x", -14)]}}, True)
    if caster:
        # One hand swells with fire overhead and whips it forward, the other marking the target.
        drawn = {"motion": pose(x=-13, y=-24, at=(0, 0.26, -0.26)), "arm_R": pose(x=-148, z=-24),
                 "fore_R": pose(x=-55, size=1.4), "arm_L": pose(x=-62, z=14), "fore_L": pose(x=-18),
                 "head": pose(x=-6, y=18), "tail": pose(x=22), "tail2": pose(x=20)}
        thrown = {"motion": pose(x=25, y=22, at=(0, -0.06, 0.5), size=(1.06, 0.93, 1.06)), "arm_R": pose(x=-72, z=14),
                  "fore_R": pose(x=-4, size=1.25), "arm_L": pose(x=38, z=26), "head": pose(x=12, y=-12),
                  "tail": pose(x=-24), "tail2": pose(x=-30)}
        model.clip("attack", 1.2, rest, keys(
            (0.0, {}), (0.3, drawn, "out"), (0.43, {**drawn, "motion": pose(x=-17, y=-30, at=(0, 0.32, -0.32))}),
            (0.53, thrown, "in"), (0.69, {**thrown, "arm_R": pose(x=-30, z=24), "motion": pose(x=17, y=28, at=(0, 0, 0.4))}, "out"),
            (1.0, {})))
    else:
        # A great right hook: wound far back, then the whole body turns through it.
        wound = {"motion": pose(x=-9, y=-40, at=(0, 0.2, -0.24), size=(0.96, 1.05, 0.96)), "arm_R": pose(x=34, z=-78),
                 "fore_R": pose(x=-74, size=1.3), "arm_L": pose(x=-52, z=-8), "fore_L": pose(x=-46),
                 "head": pose(y=32), "tail": pose(x=10, z=-26), "tail2": pose(z=-30)}
        struck = {"motion": pose(x=24, y=44, at=(0, -0.14, 0.74), size=(1.1, 0.92, 1.1)), "arm_R": pose(x=-86, z=40),
                  "fore_R": pose(x=-6, size=1.45), "arm_L": pose(x=36, z=30), "head": pose(x=12, y=-28),
                  "tail": pose(x=-14, z=32), "tail2": pose(z=38)}
        model.clip("attack", 1.2, rest, keys(
            (0.0, {}), (0.3, wound, "out"),
            (0.43, {**wound, "motion": pose(x=-12, y=-50, at=(0, 0.26, -0.3), size=(0.95, 1.07, 0.95))}),
            (0.52, struck, "in"),
            (0.68, {**struck, "motion": pose(x=17, y=56, at=(0, -0.08, 0.62)), "arm_R": pose(x=-60, z=64)}, "out"),
            (1.0, {})))
    if caster:
        # Both arms swept wide and up, gathering three balls of fire out of the air.
        wide = {"motion": pose(x=-10, at=(0, 0.34, 0), size=1.06), "arm_L": pose(x=-112, z=24), "arm_R": pose(x=-112, z=-24),
                "fore_L": pose(x=-42, size=1.15), "fore_R": pose(x=-42, size=1.15), "head": pose(x=-18),
                "tail": pose(x=16), "tail2": pose(x=24)}
        model.clip("summon", 0.9, rest, keys(
            (0.0, {}), (0.18, {"motion": pose(x=10, at=(0, -0.08, 0), size=0.92), "arm_L": pose(x=-60, z=-16),
                               "arm_R": pose(x=-60, z=16), "fore_L": pose(x=-60), "fore_R": pose(x=-60)}, "out"),
            (0.55, wide, "back"), (0.78, {**wide, "motion": pose(x=-13, at=(0, 0.38, 0), size=1.08)}), (1.0, {})))
        # Its shot: the fire cocked beside the head with the other hand laying the line, held,
        # then snapped out to the full length of the arm.
        cocked = {"motion": pose(x=-9, y=-26, at=(0, 0.14, -0.14)), "arm_R": pose(x=-118, z=-34),
                  "fore_R": pose(x=-80, size=1.35), "arm_L": pose(x=-84, z=8), "fore_L": pose(x=-6),
                  "head": pose(y=22), "tail": pose(x=14), "tail2": pose(x=18)}
        model.clip("aim", 0.5, rest, keys(
            (0.0, {}), (0.6, cocked, "out"), (1.0, {**cocked, "motion": pose(x=-12, y=-32, at=(0, 0.18, -0.2))})))
        snapped = {"motion": pose(x=22, y=24, at=(0, -0.02, 0.34), size=(1.06, 0.95, 1.06)), "arm_R": pose(x=-88, z=10),
                   "fore_R": pose(x=-2, size=1.55), "arm_L": pose(x=30, z=22), "head": pose(x=6, y=-14),
                   "tail": pose(x=-22), "tail2": pose(x=-28)}
        model.clip("shoot", 0.4, rest, keys(
            (0.0, cocked), (0.28, snapped, "in"),
            (0.6, {**snapped, "motion": pose(x=17, y=28, at=(0, 0, 0.26))}, "out"), (1.0, {})))
        # A flick of the right hand that sends one of them off.
        model.clip("fling", 0.45, rest, keys(
            (0.0, {}), (0.3, {"motion": pose(y=-22, x=-8), "arm_R": pose(x=-132, z=-30), "fore_R": pose(x=-50, size=1.25)}, "out"),
            (0.56, {"motion": pose(y=18, x=13, at=(0, 0, 0.18)), "arm_R": pose(x=-62, z=8), "fore_R": pose(size=1.2),
                    "arm_L": pose(x=20, z=14)}, "in"), (1.0, {})))
    else:
        # Reared back with both fists drawn, then thrown forward like a spear, fists coming up
        # over its head as it arrives, then driven into the ground.
        reared = {"motion": pose(x=-18, at=(0, 0.34, -0.3), size=(0.94, 1.08, 0.94)), "arm_L": pose(x=34, z=52),
                  "arm_R": pose(x=34, z=-52), "fore_L": pose(x=-80, size=1.3), "fore_R": pose(x=-80, size=1.3),
                  "head": pose(x=14), "tail": pose(x=-18), "tail2": pose(x=-26)}
        model.clip("charge", 0.5, rest, keys((0.0, {}), (0.6, reared, "out"),
                                             (1.0, {**reared, "motion": pose(x=-22, at=(0, 0.38, -0.36), size=(0.92, 1.1, 0.92))})))
        lanced = {"motion": pose(x=44, at=(0, 0.3, 0.2), size=(0.92, 0.92, 1.18)), "arm_L": pose(x=-78, z=24),
                  "arm_R": pose(x=-78, z=-24), "fore_L": pose(x=-30, size=1.35), "fore_R": pose(x=-30, size=1.35),
                  "head": pose(x=-34), "tail": pose(x=46), "tail2": pose(x=52)}
        high = {"motion": pose(x=-12, at=(0, 0.55, 0.3)), "arm_L": pose(x=-168, z=14), "arm_R": pose(x=-168, z=-14),
                "fore_L": pose(x=-30, size=1.45), "fore_R": pose(x=-30, size=1.45), "tail": pose(x=30), "tail2": pose(x=30)}
        model.clip("rush", 0.38, rest, keys((0.0, reared), (0.3, lanced, "out"), (0.62, lanced), (1.0, high)))
        down = {"motion": pose(x=30, at=(0, -0.06, 0.5), size=(1.22, 0.8, 1.22)), "arm_L": pose(x=-94, z=14),
                "arm_R": pose(x=-94, z=-14), "fore_L": pose(x=-6, size=1.45), "fore_R": pose(x=-6, size=1.45),
                "head": pose(x=14), "tail": pose(x=-34), "tail2": pose(x=-30)}
        model.clip("slam", 0.75, rest, keys((0.0, high), (0.13, down, "in"),
                                            (0.55, {**down, "motion": pose(x=24, at=(0, 0, 0.46), size=(1.1, 0.9, 1.1))}, "out"),
                                            (1.0, {})))
    model.clip("death", 1.6, rest, lambda u: {
        "motion": {"shift": (0, -0.3 * rise(u, 0.2, 0.75), 0),
                   "grow": (1 - 0.3 * rise(u, 0.5, 1.0), 1 - 0.8 * rise(u, 0.35, 1.0), 1 - 0.3 * rise(u, 0.5, 1.0))},
        "arm_L": {"turn": [("z", 40 * rise(u, 0.1, 0.6))]}, "arm_R": {"turn": [("z", -40 * rise(u, 0.1, 0.6))]},
        "head": {"turn": [("x", 35 * rise(u, 0.1, 0.6))]}})
    drawn = {"motion": pose(x=-10, at=(0, 0.3, 0), size=(1.08, 1.08, 1.08)), "head": pose(x=-24), "tail": pose(x=18),
             "arm_L": pose(x=-18, z=38, at=(0.14, 0.12, 0)), "arm_R": pose(x=-18, z=-38, at=(-0.14, 0.12, 0))}
    model.clip("absorb", 1.0, rest, keys(
        (0.0, {}), (0.35, drawn, "out"),
        (0.62, {**drawn, "motion": pose(x=-14, at=(0, 0.36, 0), size=(1.16, 1.16, 1.16))}),
        (0.76, {"motion": pose(x=8, size=(0.9, 0.9, 0.9)), "arm_L": pose(x=-10, z=10), "arm_R": pose(x=-10, z=-10)}, "in"),
        (1.0, {}, "back")))
    raised = {"motion": pose(x=-9, y=-16, at=(0, 0.2, 0)), "arm_R": pose(x=-84, z=-10, at=(0, 0.7, -0.1)), "arm_L": pose(x=-24, z=24),
              "head": pose(x=-14, y=10)}
    model.clip("cast", 1.3, rest, keys(
        (0.0, {}), (0.3, raised, "out"),
        (0.6, {**raised, "motion": pose(x=-14, y=-22, at=(0, 0.3, -0.1))}),
        (0.72, {"motion": pose(x=18, y=14, at=(0, -0.05, 0.3)), "arm_R": pose(x=-48, z=14), "arm_L": pose(x=16, z=12),
                "head": pose(x=10)}, "in"),
        (1.0, {}, "smooth")))
    model.build(height=2.6, hover=0.3)
    return model.glb


MONSTERS = {
    "fire_golem": fire_golem,
    "slag_brute": slag_brute,
    "ember_wasp": ember_wasp,
    "cinder_beetle": cinder_beetle,
    "basalt_golem": basalt_golem,
    "magma_crab": magma_crab,
    "lava_elemental": lava_elemental,
    "cinder_spider": cinder_spider,
    "ash_wolf": ash_wolf,
    "ember_golem": ember_golem,
    "spore_fiend": spore_fiend,
    "fire_slime": fire_slime,
    "rock_dragon": rock_dragon,
    "forge_knight": forge_knight,
    "flame_elemental": lambda source: elemental(source, "Skull001", FLAME, True, 25.0),
    "crimson_elemental": lambda source: elemental(source, "Skull_", CRIMSON_FIRE, False, 205.0),
}


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    folder = sys.argv[1]
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[2:] or MONSTERS:
        glb = MONSTERS[name](lambda file: os.path.join(folder, file))
        path = os.path.join(OUT, name + ".glb")
        glb.save(path)
        print("%-18s %6.0f KB" % (name, os.path.getsize(path) / 1024))


if __name__ == "__main__":
    main()

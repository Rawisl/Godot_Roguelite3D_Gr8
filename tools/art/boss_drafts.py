"""Drafts of the Inferno's six bosses, to be approved in tools/inferno/boss_preview.tscn. Each is
one of the three boss models: the body stood up and proportioned its own way, its picture coloured
anew, and a few small parts fitted to it, then bound to a skeleton (boss_rig.py) and given its
basic clips (boss_anims.py). The dragon's second form is rock_dragon.glb as it is. With them, the
two fallen knights the standard-bearer calls up (hon_khien, hon_kiem).

Reads the models build_inferno_monsters.py wrote and writes to contents/assets/characters/inferno_bosses/.
Needs numpy and ffmpeg. Run from the project root:
    python tools/art/boss_drafts.py [name ...]
"""
import os
import sys

import numpy as np

import boss_anims
import boss_rig
import dragon
import dragon_anims
from boss_rig import short
from build_inferno_monsters import LAVA, Legs, Model, decode, encode, loose_parts, ramp, stretched, triangulate
from glb_tools import Glb, axis_quat, quat_mul
from handpaint import _edges, _layout, _pixels, _shade, atlas, cells, edge_lines, grad, mix, noise, srgb

MODELS = os.path.join(os.path.dirname(__file__), "..", "..", "contents", "assets", "characters", "inferno_monsters")
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "contents", "assets", "characters", "inferno_bosses")
UP = np.array([0.0, 1.0, 0.0])


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-12)


def vec(*v):
    return np.array(v, float)


# ---------------------------------------------------------------- the models as they are
class Rig:
    """A model's bones in the world, to stand it up another way: every change turns, grows or moves
    about a bone's own joint, in the world's axes, and carries along what hangs from it."""

    def __init__(self, g, worlds):
        self.worlds = worlds
        self.kids = {}
        for child, parent in g.parents().items():
            self.kids.setdefault(parent, []).append(child)
        self.names = {short(n.get("name", "")): i for i, n in enumerate(g.g["nodes"])}

    def _tree(self, i):
        return [i] + [j for k in self.kids.get(i, []) for j in self._tree(k)]

    def _apply(self, i, matrix):
        for j in self._tree(i):
            self.worlds[j] = matrix @ self.worlds[j]

    def _about(self, point, matrix):
        out = np.eye(4)
        out[:3, :3] = matrix
        out[:3, 3] = point - matrix @ point
        return out

    def at(self, bone):
        return self.worlds[self.names[bone]][:3, 3].copy()

    def spin(self, bone, axis, angle):
        x, y, z = unit(axis)
        c, n = np.cos(angle), np.sin(angle)
        cross = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
        matrix = c * np.eye(3) + n * cross + (1 - c) * np.outer((x, y, z), (x, y, z))
        self._apply(self.names[bone], self._about(self.at(bone), matrix))

    def turn(self, bone, axis, degrees):
        self.spin(bone, {"x": (1, 0, 0), "y": (0, 1, 0), "z": (0, 0, 1)}[axis], np.radians(degrees))

    def aim(self, bone, end, target):
        """Swings `bone` so that `end`, further down the limb, points at `target`."""
        here = self.at(bone)
        now, want = unit(self.at(end) - here), unit(np.asarray(target, float) - here)
        axis = np.cross(now, want)
        self.spin(bone, axis, np.arctan2(np.linalg.norm(axis), now @ want))

    def grow(self, bone, factor):
        self._apply(self.names[bone], self._about(self.at(bone), np.eye(3) * factor))

    def move(self, bone, by):
        shift = np.eye(4)
        shift[:3, 3] = by
        self._apply(self.names[bone], shift)

    def stretch(self, bone, along, across):
        """Makes one bone's own flesh longer and thicker; what hangs from it is carried, not grown."""
        i = self.names[bone]
        here = self.at(bone)
        way = unit(self.worlds[self.kids[i][0]][:3, 3] - here)
        matrix = np.eye(3) * across + np.outer(way, way) * (along - across)
        carried = [(k, matrix @ (self.worlds[k][:3, 3] - here) + here - self.worlds[k][:3, 3])
                   for k in self.kids[i]]
        self.worlds[i] = self._about(here, matrix) @ self.worlds[i]
        for k, by in carried:
            shift = np.eye(4)
            shift[:3, 3] = by
            self._apply(k, shift)


class Base:
    """One boss model baked in a pose: per face its corners, normals, picture places and the share
    of each corner that follows each named bone."""

    def __init__(self, name, clip=None, turns=None, shape=None):
        g = Glb(os.path.join(MODELS, name + ".glb"))
        clips = [a["name"] for a in g.g.get("animations", [])]
        pose = g.pose(g.channels(clips.index(clip)), 0.0) if clip else g.pose()
        for i, node in enumerate(g.g["nodes"]):
            for axis, degrees in (turns or {}).get(node.get("name"), []):
                t, q, s = pose[i]
                pose[i] = (t, quat_mul(axis_quat(axis, degrees), q), s)
        (ni, pi, points), = g.points(pose)
        worlds = g.worlds(pose)
        if shape:  # stood up another way, and skinned again by hand
            shape(Rig(g, worlds))
        node = g.g["nodes"][ni]
        primitive = g.g["meshes"][node["mesh"]]["primitives"][pi]
        attributes = primitive["attributes"]
        index = (g.acc(primitive["indices"])[:, 0].astype(int) if "indices" in primitive
                 else np.arange(len(points))).reshape(-1, 3)
        normals = g.floats(attributes["NORMAL"])
        self.bones = {}
        if "skin" in node:
            skin = g.g["skins"][node["skin"]]
            binds = g.floats(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
            turn = np.array([(worlds[j] @ binds[k])[:3, :3] for k, j in enumerate(skin["joints"])])
            joints = g.acc(attributes["JOINTS_0"]).astype(int)
            weights = g.floats(attributes["WEIGHTS_0"])
            normals = sum(np.einsum("nij,nj->ni", turn[joints[:, k]], normals) * weights[:, k:k + 1]
                          for k in range(4))
            if shape:
                raw = g.floats(attributes["POSITION"])
                raw = np.c_[raw, np.ones(len(raw))]
                matrices = np.array([worlds[j] @ binds[k] for k, j in enumerate(skin["joints"])])
                total = np.maximum(weights.sum(1, keepdims=True), 1e-9)
                points = sum(np.einsum("nij,nj->ni", matrices[joints[:, k]], raw) * weights[:, k:k + 1]
                             for k in range(4))[:, :3] / total
            for k, j in enumerate(skin["joints"]):
                share = (weights * (joints == k)).sum(1)
                self.bones[g.g["nodes"][j].get("name")] = share[index]
            self.joints = {g.g["nodes"][j].get("name"): worlds[j][:3, 3] for j in skin["joints"]}
        else:
            normals = normals @ np.linalg.inv(worlds[ni][:3, :3])
        normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)
        self.p = points[index]
        self.n = normals[index]
        self.uv = g.floats(attributes["TEXCOORD_0"])[index]

        if shape:  # a stretched face looks its own way
            self.flatten()

        material = g.g["materials"][primitive["material"]]

        def bytes_of(reference):
            return g.image(g.g["textures"][reference["index"]]["source"]) if reference else None

        self.colour = bytes_of(material["pbrMetallicRoughness"].get("baseColorTexture"))
        self.glow = bytes_of(material.get("emissiveTexture"))
        self.normal = bytes_of(material.get("normalTexture"))

    def keep(self, mask):
        for name in ("p", "n", "uv"):
            setattr(self, name, getattr(self, name)[mask])
        self.bones = {k: v[mask] for k, v in self.bones.items()}

    def flatten(self):
        """Lets every face look where it now does."""
        flat = np.cross(self.p[:, 1] - self.p[:, 0], self.p[:, 2] - self.p[:, 0])
        flat /= np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-12)
        flat *= np.where((flat * self.n.sum(1)).sum(1) < 0, -1.0, 1.0)[:, None]
        self.n = np.repeat(flat[:, None], 3, 1)

    def led_by(self, *words):
        """The faces whose strongest bone is named by one of the words."""
        names = list(self.bones)
        lead = np.stack([self.bones[n].mean(1) for n in names]).argmax(0)
        return np.array([any(w in short(names[i]) for w in words) for i in lead])

    def ground(self):
        by = vec(0, self.p[..., 1].min(), 0)
        self.p = self.p - by
        self.joints = {k: v - by for k, v in getattr(self, "joints", {}).items()}

    def pieces(self):
        """A label per face, the same for faces that hang together."""
        points = self.p.reshape(-1, 3)
        index = np.arange(len(points)).reshape(-1, 3)
        return loose_parts(points, index)[index[:, 0]]


# ---------------------------------------------------------------- shapes
def face(parts, a, b, c, zone, out=None, marks=(0, 0, 0)):
    parts.face(a, b, c, zone, out=out, marks=marks)


def quad(parts, a, b, c, d, zone, out=None, marks=(0, 0, 0, 0)):
    face(parts, a, b, c, zone, out, (marks[0], marks[1], marks[2]))
    face(parts, a, c, d, zone, out, (marks[0], marks[2], marks[3]))


def sweep(parts, path, radii, sides, zone, closed=False, flat=None, marks=None):
    """A tube along a path, its frame carried along it so that it never twists. `flat`, a way, and
    a number make it a ribbon: thinner by that factor along the way."""
    path = [np.array(p, float) for p in path]
    count = len(path)
    radii = np.broadcast_to(radii, count)
    marks = np.linspace(0, 1, count) if marks is None else marks
    rings, across = [], None
    for i in range(count):
        ahead = path[(i + 1) % count] if closed else path[min(i + 1, count - 1)]
        behind = path[(i - 1) % count] if closed else path[max(i - 1, 0)]
        along = unit(ahead - behind)
        if across is None:
            across = np.cross(along, UP if abs(along[1]) < 0.9 else vec(1, 0, 0))
        across = unit(across - along * (across @ along))
        other = np.cross(along, across)
        turns = np.arange(sides) / sides * np.pi * 2
        ring = radii[i] * (np.cos(turns)[:, None] * across + np.sin(turns)[:, None] * other)
        if flat is not None:
            way = unit(flat[0])
            ring = ring - way * (ring @ way)[:, None] * (1 - flat[1])
        rings.append(path[i] + ring)
    for i in range(count if closed else count - 1):
        j = (i + 1) % count
        middle = (path[i] + path[j]) / 2
        for k in range(sides):
            n = (k + 1) % sides
            quad(parts, rings[i][k], rings[i][n], rings[j][n], rings[j][k], zone, middle,
                 (marks[i], marks[i], marks[j], marks[j]))
    if not closed:
        for end, inward in ((0, 1), (count - 1, count - 2)):
            if radii[end] > 1e-6:
                for k in range(sides):
                    face(parts, path[end], rings[end][k], rings[end][(k + 1) % sides], zone, path[inward],
                         (marks[end],) * 3)


def frame(axis):
    axis = unit(axis)
    u = unit(np.cross(axis, vec(0, 0, 1) if abs(axis[2]) < 0.9 else vec(1, 0, 0)))
    return u, np.cross(axis, u), axis


def lathe(parts, profile, sides, centre, axis, zone):
    """A profile [(radius, height), ...] turned round an axis; its outside is to the right of the
    way the profile runs."""
    u, w, n = frame(axis)
    for (r0, h0), (r1, h1) in zip(profile, profile[1:]):
        for k in range(sides):
            turns = np.array([k, k + 1]) / sides * np.pi * 2
            ways = [np.cos(t) * u + np.sin(t) * w for t in turns]
            a, b = centre + ways[0] * r0 + n * h0, centre + ways[1] * r0 + n * h0
            c, d = centre + ways[1] * r1 + n * h1, centre + ways[0] * r1 + n * h1
            outward = unit(ways[0] + ways[1]) * (h1 - h0) - n * (r1 - r0)
            inside = (a + b + c + d) / 4 - unit(outward) * 0.5
            if r0 < 1e-6:
                face(parts, a, c, d, zone, inside)
            elif r1 < 1e-6:
                face(parts, a, b, d, zone, inside)
            else:
                quad(parts, a, b, c, d, zone, inside)


def ring(parts, centre, axis, radius, thick, zone, around=20, sides=6):
    u, w, _ = frame(axis)
    turns = np.arange(around) / around * np.pi * 2
    sweep(parts, [centre + (np.cos(t) * u + np.sin(t) * w) * radius for t in turns], thick, sides, zone, True)


def extrude(parts, outline, origin, u, v, thick, zone, marks=None):
    """A flat shape drawn in (u, v), given its thickness; marks, one per point of the outline."""
    u, v = unit(u), unit(v)
    n = unit(np.cross(u, v))
    points = [origin + u * x + v * y for x, y in outline]
    middle = np.mean(points, 0)
    marks = np.zeros(len(points)) if marks is None else np.asarray(marks, float)
    for picks in triangulate(outline):
        picks = list(picks)
        for side in (1, -1):
            face(parts, *(points[i] + n * thick * 0.5 * side for i in picks), zone, middle - n * side,
                 tuple(marks[picks]))
    for i in range(len(points)):
        j = (i + 1) % len(points)
        x0, y0 = outline[i]
        x1, y1 = outline[j]
        # Away from the shape, whichever way round the outline was drawn.
        clockwise = np.sign(sum((outline[(k + 1) % len(outline)][0] - outline[k][0])
                                * (outline[(k + 1) % len(outline)][1] + outline[k][1]) for k in range(len(outline))))
        outward = (-(y1 - y0) * u + (x1 - x0) * v) * clockwise
        quad(parts, points[i] - n * thick / 2, points[j] - n * thick / 2, points[j] + n * thick / 2,
             points[i] + n * thick / 2, zone, (points[i] + points[j]) / 2 - unit(outward),
             (marks[i], marks[j], marks[j], marks[i]))


def box(parts, centre, half, zone, u=(1, 0, 0), v=(0, 1, 0)):
    u, v = unit(u), unit(v)
    n = np.cross(u, v)
    corner = {(i, j, k): centre + u * half[0] * i + v * half[1] * j + n * half[2] * k
              for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)}
    for axis in range(3):
        for side in (-1, 1):
            keys = []
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                key = [a, b]
                key.insert(axis, side)
                keys.append(tuple(key))
            quad(parts, *(corner[k] for k in keys), zone, centre)


# ---------------------------------------------------------------- fitted to the body
def band(parts, centre, axis, half, thick, zone, reach=1.4, around=24, rivets=0, rivet_zone="steel",
         arc=(0.0, 2 * np.pi)):
    """A hoop lying on whatever it goes round, felt for from inside it; `arc` for only part of one."""
    u, w, a = frame(axis)
    whole = arc[1] - arc[0] > 6.2
    turns = np.linspace(arc[0], arc[1], around, endpoint=not whole)
    ways = [np.cos(t) * u + np.sin(t) * w for t in turns]
    radii = []
    for way in ways:
        found = []
        for h in (-half, 0.0, half):
            hit = parts.cast(centre + a * h, way)
            if hit is not None:
                d = np.linalg.norm((hit - centre) - a * ((hit - centre) @ a))
                if d < reach:
                    found.append(d)
        radii.append(np.mean(found) if found else np.nan)
    radii = np.array(radii)
    known = ~np.isnan(radii)
    radii = np.interp(np.arange(len(radii)), np.where(known)[0], radii[known])
    radii = np.maximum(radii, (np.roll(radii, 1) + radii + np.roll(radii, -1)) / 3)

    def at(i, out, up):
        i %= len(ways)
        return centre + ways[i] * (radii[i] + out) + a * up

    for i in range(len(ways) if whole else len(ways) - 1):
        core = (at(i, -0.05, 0) + at(i + 1, -0.05, 0)) / 2
        quad(parts, at(i, thick, -half), at(i + 1, thick, -half), at(i + 1, thick, half), at(i, thick, half), zone,
             core)
        for side in (1, -1):
            quad(parts, at(i, thick, half * side), at(i + 1, thick, half * side), at(i + 1, -0.04, half * side * 1.25),
                 at(i, -0.04, half * side * 1.25), zone, core)
    if rivets:
        for i in range(rivets // 2, len(ways), rivets):
            foot, top = at(i, thick - 0.01, 0), at(i, thick + half * 0.55, 0)
            s, t, _ = frame(ways[i])
            ring4 = [foot + (s * c + t * d) * half * 0.55 for c, d in ((1, 0), (0, 1), (-1, 0), (0, -1))]
            for k in range(4):
                face(parts, ring4[k], ring4[(k + 1) % 4], top, rivet_zone, foot - ways[i])


def punch(base, centre, u, v, n, outline, depth):
    """Cuts a hole of `outline` (in u, v round `centre`; convex, anticlockwise) out of the skin that
    looks along n, and returns the edge left round it, [(one end, the other), ...]."""
    frame_ = np.stack([u, v, n])
    edges = [(np.array(p), np.subtract(q, p), np.array((p[1] - q[1], q[0] - p[0])))
             for p, q in zip(outline, outline[1:] + outline[:1])]
    local = (base.p - centre) @ frame_.T
    names = list(base.bones)
    rows = np.concatenate([local, base.n, base.uv] + [base.bones[k][..., None] for k in names], -1)
    low, high = np.min(outline, 0), np.max(outline, 0)
    near = ((base.n.mean(1) @ n > 0.35) & (np.abs(local[..., 2]).max(1) < depth)
            & (local[..., 0].max(1) > low[0]) & (local[..., 0].min(1) < high[0])
            & (local[..., 1].max(1) > low[1]) & (local[..., 1].min(1) < high[1]))
    kept, rim = [], []
    for f in range(len(rows)):
        if not near[f]:
            kept.append(rows[f])
            continue
        rest = rows[f]
        for start, _, inward in edges:
            distance = (rest[:, :2] - start) @ inward
            piece = dragon._cut(rest, -distance)
            kept += [piece[[0, k, k + 1]] for k in range(1, len(piece) - 1)
                     if np.linalg.norm(np.cross(piece[k, :3] - piece[0, :3], piece[k + 1, :3] - piece[0, :3])) > 1e-5]
            rest = dragon._cut(rest, distance)
            if len(rest) < 3:
                break
        for k in range(len(rest)):
            a, b = rest[k], rest[(k + 1) % len(rest)]
            for start, _, inward in edges:
                size = np.linalg.norm(inward)
                if (max(abs((a[:2] - start) @ inward), abs((b[:2] - start) @ inward)) / size < 1e-6
                        and np.linalg.norm(a[:3] - b[:3]) > 1e-4):
                    rim.append((a[:3] @ frame_ + centre, b[:3] @ frame_ + centre))
    rows = np.array(kept)
    base.p = rows[..., :3] @ frame_ + centre
    base.n, base.uv = rows[..., 3:6], rows[..., 6:8]
    base.bones = {k: rows[..., 8 + i] for i, k in enumerate(names)}
    return rim


def repaint(base, rule, size=1024):
    """Colours a body's own picture anew. rule(t) sees, for every pixel in use, where it is on the
    body (t.p, t.n), its face (t.face), what it was (t.was) and how it glowed (t.lit)."""
    which, weight = atlas(base.uv, size)
    used = which >= 0
    t = type("T", (), {})()
    t.face = which[used]
    t.p = np.einsum("nk,nkj->nj", weight[used], base.p[t.face])
    t.n = np.einsum("nk,nkj->nj", weight[used], base.n[t.face])
    t.n /= np.maximum(np.linalg.norm(t.n, axis=1, keepdims=True), 1e-12)
    t.was = resized(decode(base.colour), size, size)[used][:, :3]
    t.lit = resized(decode(base.glow), size, size)[used][:, :3] if base.glow else np.zeros_like(t.was)
    pictures = []
    for values in rule(t):
        sheet = np.zeros((size, size, 4))
        sheet[used, :3] = np.clip(values, 0, 1)
        bleed(sheet, used.copy())
        pictures.append(sheet)
    base.colour = encode(pictures[0], True)
    base.glow = encode(pictures[1], False)


def lit_from_above(t, floor, top):
    """Darker towards the ground and under things, as if painted with the light in mind."""
    high = np.clip((t.p[:, 1] - floor) / (top - floor), 0, 1)
    return ((0.68 + 0.42 * high) * (0.94 + 0.12 * t.n[:, 1]))[:, None]


# ---------------------------------------------------------------- brushes
def stone(stops, seed=11, seam=0.0):
    """Rock in broad tones, each facet a little its own; `seam` lets fire show in its cracks."""
    def brush(t):
        tone = np.clip(0.2 + 0.55 * noise(t.p, 0.55, seed) + 0.35 * noise(t.p, 0.14, seed + 1) - 0.1
                       + 0.18 * t.n[:, 1], 0, 1)
        colour = grad(stops, tone)
        if not seam:
            return colour, None
        gap, _, _ = cells(t.p, 0.42, seed + 2)
        hot = np.clip((seam - gap) / (seam * 0.5), 0, 1) * np.clip((noise(t.p, 0.6, seed + 3) - 0.35) * 4, 0, 1)
        fire = grad(LAVA, np.clip(hot, 0, 1))
        return mix(colour, fire, hot), fire * hot[:, None]
    return brush


def metal(stops, rust="6a2a12", seed=23):
    def brush(t):
        tone = np.clip(0.3 + 0.4 * noise(t.p, 0.4, seed) + 0.2 * noise(t.p, 0.07, seed + 1) - 0.1
                       + 0.3 * t.n[:, 1], 0, 1)
        colour = grad(stops, tone)
        return mix(colour, srgb(rust), np.clip((noise(t.p, 0.28, seed + 2) - 0.62) * 3, 0, 1) * 0.6), None
    return brush


def molten(t):
    seam, _, pick = cells(t.p, 0.22, 41)
    fire = grad([(0.0, "fff2b0"), (0.35, "ffb21e"), (0.7, "f5600a"), (1.0, "a51e04")],
                np.clip(0.55 - seam + 0.3 * pick + 0.3 * noise(t.p, 0.25, 43), 0, 1))
    crust = np.clip((noise(t.p, 0.3, 47) - 0.6) * 4, 0, 1) * np.clip(seam * 4, 0, 1)
    colour = mix(fire, srgb("3a0e06"), crust)
    return colour, colour * (1 - 0.85 * crust)[:, None]


def blade_brush(t):
    """Black from the grip, then red, orange and white at the point, where it has not been quenched."""
    heat = np.clip(t.mark + (noise(t.p, 0.18, 53) - 0.5) * 0.16, 0, 1)
    colour = grad([(0.0, "151114"), (0.3, "2e1f20"), (0.5, "7d1d0b"), (0.7, "e65a0a"), (0.86, "ffb327"),
                   (1.0, "fff3bd")], heat)
    colour = mix(colour, srgb("120c0c"), np.clip((noise(t.p, 0.09, 59) - 0.68) * 4, 0, 1) * np.clip(1.1 - heat, 0, 1))
    return colour, colour * np.clip((heat - 0.42) / 0.3, 0, 1)[:, None]


def cloth(stops, seed=61):
    def brush(t):
        tone = np.clip(0.25 + 0.5 * noise(t.p, 0.4, seed) + 0.25 * noise(t.p, 0.08, seed + 1) + 0.1 * t.high, 0, 1)
        return grad(stops, tone), None
    return brush


LEATHER = [(0.0, "1d0e07"), (0.4, "43230f"), (0.75, "6d4120"), (1.0, "9a6a3a")]
IRON = [(0.0, "100d10"), (0.45, "2f282c"), (0.75, "564a4e"), (1.0, "8d7a78")]
BRONZE = [(0.0, "1c0d07"), (0.4, "4a2814"), (0.75, "8a5426"), (1.0, "d0994e")]
WOOD = [(0.0, "150b07"), (0.5, "38200f"), (1.0, "6b4526")]
BONE = [(0.0, "5a3a28"), (0.5, "b8946c"), (1.0, "f4e2bc")]
STEEL = [(0.0, "2a2529"), (0.4, "5d555c"), (0.75, "918690"), (1.0, "d2c6c4")]
PALE_WOOD = [(0.0, "3a2412"), (0.5, "7a5230"), (1.0, "c09464")]
RED = [(0.0, "4a0a08"), (0.5, "a01c12"), (1.0, "e25a30")]
ASH_STONE = [(0.0, "241a18"), (0.4, "5e4a43"), (0.72, "a08678"), (1.0, "e2cab4")]
SOOT_STONE = [(0.0, "120b09"), (0.4, "33221b"), (0.72, "5c4033"), (1.0, "9a7660")]
BASALT_STONE = [(0.0, "111014"), (0.4, "2b2930"), (0.72, "4d4a55"), (1.0, "928c96")]
CRUST_STONE = [(0.0, "151112"), (0.4, "3a3032"), (0.72, "6a595a"), (1.0, "b09a94")]


def column_brush(t):
    """Basalt, still red where it grows out of the back."""
    colour, _ = stone(BASALT_STONE, 17)(t)
    hot = np.clip((3.3 - t.p[:, 1]) / 0.6 + (noise(t.p, 0.13, 37) - 0.5) * 1.6, 0, 1)
    fire = grad([(0.0, "4a0c04"), (0.6, "b83006"), (1.0, "ff8a1e")], hot)
    return mix(colour, fire, hot), fire * np.clip(hot * 1.4 - 0.2, 0, 1)[:, None]


def lava_only(t):
    colour = grad([(0.0, "f5600a"), (1.0, "ffd35a")], noise(t.p, 0.12, 67))
    return colour, colour


def wound(t):
    colour = grad([(0.0, "a82208"), (1.0, "ff9a1e")], noise(t.p, 0.06, 71))
    return colour, colour * 0.8


def glow_wall(t):
    """The inside of a furnace: black at its lip, burning deep down."""
    heat = np.clip(t.mark * 1.15 - 0.15 + (noise(t.p, 0.16, 91) - 0.5) * 0.35, 0, 1)
    colour = grad([(0.0, "140604"), (0.35, "501004"), (0.65, "c43a06"), (1.0, "ffb22a")], heat)
    return colour, colour * np.clip(heat * 1.5 - 0.3, 0, 1)[:, None]


def woven(stops, hem="ff8a1e", seed=73):
    """Heavy cloth, charred and burning along its torn edge (mark 1)."""
    def brush(t):
        tone = np.clip(0.3 + 0.45 * noise(t.p, 0.45, seed) + 0.18 * noise(t.p, 0.09, seed + 6)
                       + 0.22 * np.sin(t.p[:, 0] * 9.0 + noise(t.p, 0.5, seed + 1) * 3) * 0.6, 0, 1)
        colour = grad(stops, tone)
        edge = t.mark + (noise(t.p, 0.1, seed + 10) - 0.5) * 0.14
        colour = mix(colour, srgb("0e0505"), np.clip((edge - 0.74) / 0.16, 0, 1))
        ember = np.clip((edge - 0.93) / 0.07, 0, 1)
        fire = grad([(0.0, "8a1c04"), (1.0, hem)], ember)
        return mix(colour, fire, ember), fire * ember[:, None]
    return brush


BRUSHES = {
    "iron": metal(IRON), "bronze": metal(BRONZE, "3f5a48"), "wood": cloth(WOOD), "leather": cloth(LEATHER),
    "steel": metal(STEEL, "7a3a1a"), "chain": metal(STEEL, "5a2a14", 29), "shaft": cloth(PALE_WOOD),
    "fletch": cloth(RED), "column": column_brush, "bone": cloth(BONE), "molten": molten, "blade": blade_brush, "lava": lava_only, "wound": wound,
    "ash": stone(ASH_STONE, 11, 0.07), "soot": stone(SOOT_STONE, 13, 0.07), "basalt": stone(BASALT_STONE, 17, 0.07),
    "crust": stone(CRUST_STONE, 19, 0.05),
    "crust_hot": stone(CRUST_STONE, 19, 0.14),
}


def paint(faces, brushes, size=1024, scale=4.0):
    """Lays the added faces in a new picture and colours them: (colour, glow, places in it)."""
    triangles = np.array([f[0] for f in faces])
    zones = np.array([f[1] for f in faces])
    marked = np.array([f[3] for f in faces])
    openness = _shade(triangles, scale)
    edges = _edges(triangles, scale)
    flat = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
    flat /= np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-12)
    order = sorted(range(len(triangles)), key=lambda f: (zones[f], -triangles[f, :, 1].mean()))
    corners = _layout(triangles, order, size)
    which, weight, x, y = _pixels(corners, size)
    points = np.einsum("nk,nkj->nj", weight, triangles[which])
    floor, top = points[:, 1].min(), points[:, 1].max()
    high = (points[:, 1] - floor) / max(top - floor, 1e-9)
    openness = (openness[which] * weight).sum(1)
    ridge, crease = edge_lines(edges, which, points, scale * 0.006)
    mark = np.einsum("nk,nk->n", weight, marked[which])
    colour = np.zeros((len(which), 3))
    glow = np.zeros((len(which), 3))
    for zone in np.unique(zones):
        mine = np.where(zones[which] == zone)[0]
        t = type("T", (), {})()
        t.p, t.n, t.high, t.mark = points[mine], flat[which][mine], high[mine], mark[mine]
        base, shine = brushes[str(zone)](t)
        colour[mine] = base
        if shine is not None:
            glow[mine] = shine
    dull = glow.max(1) < 0.25
    finish = (0.55 + 0.45 * openness) * (0.86 + 0.22 * high) * (0.93 + 0.1 * np.clip(flat[which][:, 1], -1, 1))
    colour[dull] *= finish[dull, None]
    light = np.clip(colour * 1.35 + np.array([0.11, 0.07, 0.04]), 0, 1)
    colour[dull] = mix(colour, light, ridge ** 1.3 * 0.7)[dull]
    colour[dull] *= (1 - 0.3 * crease[dull])[:, None]

    pictures = []
    for values in (colour, glow):
        sheet = np.zeros((size, size, 4))
        filled = np.zeros((size, size), bool)
        sheet[y, x, :3] = values
        filled[y, x] = True
        bleed(sheet, filled)
        pictures.append(sheet)
    pictures[1] = pictures[1].reshape(size // 2, 2, size // 2, 2, 4).mean((1, 3))
    return pictures[0], pictures[1], corners / size


def bleed(sheet, filled):
    """Spreads the used pixels outwards so that smaller mip levels do not pick up black."""
    for _ in range(6):
        for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
            moved = np.roll(sheet, step, axis)
            grow = ~filled & np.roll(filled, step, axis)
            sheet[grow] = moved[grow]
            filled |= grow
    sheet[..., 3] = 1.0


def resized(picture, h, w):
    rows = (np.arange(h) * picture.shape[0] // h)
    columns = (np.arange(w) * picture.shape[1] // w)
    return picture[rows][:, columns]


def restone(base, stops):
    """The brute's rock in another stone, its burning seams left as they were."""
    colour = decode(base.colour)
    glow = resized(decode(base.glow), *colour.shape[:2])
    hot = np.clip(glow[..., :3].max(-1) * 3, 0, 1)[..., None]
    other = ramp(stops, stretched(colour[..., :3]))
    colour[..., :3] = other + (colour[..., :3] - other) * hot
    base.colour = encode(colour, False)


def write(name, base, faces, rig, brushes=None, units=None, sealed=True):
    """units: for the dragon, takes points from metres to what its skeleton is in; sealed: its
    wings held shut, with only the clips of the ground."""
    brushes = dict(BRUSHES, **(brushes or {}))
    colour, glow, uv = paint(faces, brushes)
    positions = base.p
    if units:
        positions = units(base.p)
        rig.bones = [(n, parent, units(at)) for n, parent, at in rig.bones]
    glb = Glb.empty()
    glb.g["samplers"] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497},
                         {"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}]
    glb.g["images"], glb.g["textures"] = [], []

    def texture(label, data, sampler):
        glb.g["images"].append({"name": label})
        glb.images[len(glb.g["images"]) - 1] = data
        glb.g["textures"].append({"source": len(glb.g["images"]) - 1, "sampler": sampler})
        return {"index": len(glb.g["textures"]) - 1}

    def material(label, colour_data, glow_data, sampler, normal_data=None):
        entry = {"name": label, "doubleSided": True,
                 "pbrMetallicRoughness": {"baseColorTexture": texture(label, colour_data, sampler),
                                          "metallicFactor": 0.0, "roughnessFactor": 1.0}}
        if glow_data:
            entry["emissiveFactor"] = [1.0, 1.0, 1.0]
            entry["emissiveTexture"] = texture(label + "_glow", glow_data, sampler)
        if normal_data:
            entry["normalTexture"] = texture(label + "_normal", normal_data, sampler)
        glb.g.setdefault("materials", []).append(entry)

    material("base", base.colour, base.glow, 0, base.normal)
    material("parts", encode(colour, True), encode(glow, False), 1)

    triangles = np.array([f[0] for f in faces])
    flat = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
    flat /= np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-12)

    def primitive(index, p, n, t):
        return {"material": index, "attributes": {
            "POSITION": glb.add(p.reshape(-1, 3), 5126, "VEC3", True),
            "NORMAL": glb.add(n.reshape(-1, 3), 5126, "VEC3"),
            "TEXCOORD_0": glb.add(t.reshape(-1, 2), 5126, "VEC2")}}

    if units:
        triangles = units(triangles)
    glb.g["meshes"] = [{"primitives": [primitive(0, positions, base.n, base.uv),
                                       primitive(1, triangles, np.repeat(flat[:, None], 3, 1), uv)]}]
    glb.g["nodes"] = [{"name": name, "mesh": 0}]
    glb.g["scenes"] = [{"nodes": [0]}]
    rig.bind(glb, glb.g["meshes"][0]["primitives"])
    if units:  # a form of the dragon, moved by its own clips
        model = Model(glb)
        dragon_anims.animate(model, Legs(glb), sealed=sealed)
        dragon_anims.boss_moves(model, Legs(glb), sealed=sealed)
        model.build(scale=DRAGON_SCALE, centre=DRAGON_CENTRE)
    else:
        glb = boss_anims.animate(name, glb, rig)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".glb")
    glb.save(path)
    print("%-12s %6.0f KB  %d + %d triangles" % (name, os.path.getsize(path) / 1024, len(base.p), len(triangles)))


# ---------------------------------------------------------------- the three slag brutes
# One rock giant, three builds: a round kiln, a knuckle-walker and a living volcano.
FIRE = [(0.0, "b32204"), (0.5, "f5600a"), (1.0, "ffd35a")]
KILN = [(0.0, "1c0806"), (0.35, "4e1c10"), (0.68, "96451f"), (1.0, "dd985a")]
ASH = [(0.0, "121117"), (0.35, "35323d"), (0.68, "6f6a77"), (1.0, "bcb5c0")]
NIGHT = [(0.0, "07070b"), (0.4, "1c1b25"), (0.72, "3d3848"), (1.0, "827889")]
BLACK_IRON = [(0.0, "0b090b"), (0.4, "231d21"), (0.72, "4a3e42"), (1.0, "9c8a86")]


# The cloth painted over the giant's shoulder, as corners on its picture (in 1024ths).
RAG = [(74, 82), (344, 76), (350, 142), (322, 192), (232, 240), (84, 244), (68, 168)]
CLEAN_STONE = (556, 338, 276, 58)  # a stretch of the same picture with nothing drawn on it


def unrag(base):
    """Paints the shoulder cloth out: on the back it reads as three gouges taken out of the rock."""
    colour, glow = decode(base.colour).copy(), decode(base.glow).copy()
    for picture in (colour[..., :3], glow[..., :3]):
        high, wide = picture.shape[:2]
        x, y = np.meshgrid((np.arange(wide) + 0.5) * 1024 / wide, (np.arange(high) + 0.5) * 1024 / high)
        inside, edge = np.zeros((high, wide), bool), np.full((high, wide), 1e9)
        for (x0, y0), (x1, y1) in zip(RAG, RAG[1:] + RAG[:1]):
            crosses = (y0 > y) != (y1 > y)
            inside ^= crosses & (x < x0 + (y - y0) * (x1 - x0) / np.where(y1 == y0, 1, y1 - y0))
            run = np.array([x1 - x0, y1 - y0], float)
            along = np.clip(((x - x0) * run[0] + (y - y0) * run[1]) / (run @ run), 0, 1)
            edge = np.minimum(edge, np.hypot(x - x0 - along * run[0], y - y0 - along * run[1]))
        soft = np.where(inside, np.clip(edge / 12, 0, 1), 0)[..., None]
        if picture.base is colour:
            left, top, w, h = (int(v * wide / 1024) for v in CLEAN_STONE)
            gx, gy = np.meshgrid(np.arange(wide), np.arange(high))
            mirrored = lambda v, n: np.where((v // n) % 2, n - 1 - v % n, v % n)
            fill = colour[top + mirrored(gy, h), left + mirrored(gx, w), :3]
        else:
            fill = np.zeros_like(picture)
        picture[:] = picture * (1 - soft) + fill * soft
    base.colour, base.glow = encode(colour, True), encode(glow, False)


def brute(shape):
    base = Base("slag_brute", "idle-loop", shape=shape)
    # The rags it came with: two flaps on bones of their own. The face at the top of the shoulder one
    # stays, as it is also all that closes the back there.
    plain = Base("slag_brute", "idle-loop")
    flap = (plain.bones["Bip001 Xtra01_056"] + plain.bones["Bip001 Xtra02_058"]).mean(1) >= 0.5
    base.keep(~(flap & (plain.p.mean(1)[:, 1] < 2.65)))
    unrag(base)
    base.ground()
    return base


def joint(base, name):
    return next(at for bone, at in base.joints.items() if short(bone) == name)


def rock(t, stops, tall, heat=1.6):
    """The giant's painted rock in another stone, its burning seams kept: (colour, glow)."""
    colour = grad(stops, stretched(t.was)) * lit_from_above(t, 0.0, tall)
    lit = t.lit.max(1)
    seam = np.clip(lit * 4, 0, 1)[:, None]
    fire = grad(FIRE, np.clip(lit * heat, 0, 1))
    return colour * (1 - seam) + fire * seam, fire * seam


def stud(parts, foot, out, wide, high, zone):
    s, t, _ = frame(out)
    corners = [foot + (s * c + t * d) * wide for c, d in ((1, 0), (0, 1), (-1, 0), (0, -1))]
    for k in range(4):
        face(parts, corners[k], corners[(k + 1) % 4], foot + unit(out) * high, zone, foot - unit(out))


def vac_lua():
    """Wave 5: a walking kiln. Short, round-bellied, bound in iron, the furnace open in its belly."""
    def shape(r):
        r.stretch("Spine", 1.0, 1.42)
        r.stretch("Spine1", 1.0, 1.34)
        for side, out in (("L", 1), ("R", -1)):
            r.move(side + " Thigh", (out * 0.14, 0, 0))
            r.stretch(side + " Thigh", 0.62, 1.32)
            r.stretch(side + " Calf", 0.62, 1.36)
            r.grow(side + " Foot", 1.18)
        r.grow("R UpperArm", 0.8)
        r.grow("L UpperArm", 1.16)
        r.turn("L UpperArm", "z", 10)
        r.turn("R UpperArm", "z", -8)
        r.move("Neck", (0, -0.14, 0.08))
        r.grow("Head", 1.18)

    base = brute(shape)
    low, high = joint(base, "Spine"), joint(base, "Spine2")
    middle = vec(low[0], low[1] + (high[1] - low[1]) * 0.38, low[2])
    front = dragon.Parts(base.p[base.led_by("Spine", "Pelvis")]).cast(middle + vec(0, 0, 5), (0, 0, -1))
    mouth = vec(middle[0], middle[1], front[2])
    arch = [(-0.34, -0.27), (0.34, -0.27), (0.39, 0.0), (0.28, 0.21), (0.0, 0.31), (-0.28, 0.21), (-0.39, 0.0)]
    rim = punch(base, mouth, vec(1, 0, 0), vec(0, 1, 0), vec(0, 0, 1), arch, 0.4)
    parts = dragon.Parts(base.p)
    hinge = mouth + vec(0, 0.31, 0.03)
    rig = boss_rig.brute(base, [("grate", "spine", hinge)])
    rig.gather(mouth, 0.48, 0.82, "spine")  # the skin round the furnace keeps its shape

    # The furnace behind the hole.
    deep = 0.36
    floor = mouth - vec(0, 0, deep)

    def inward(p):
        return floor + (p - mouth) * vec(0.72, 0.72, 0)

    for a, b in rim:
        beyond = mouth + ((a + b) / 2 - mouth) * vec(2.6, 2.6, 0) - vec(0, 0, deep / 2)
        quad(parts, a, b, inward(b), inward(a), "kiln", beyond, (0, 0, 1, 1))
        face(parts, floor, inward(a), inward(b), "molten", floor - vec(0, 0, 1))
    edge = sorted((p for pair in rim for p in pair), key=lambda p: np.arctan2(p[1] - mouth[1], p[0] - mouth[0]))
    loop = [edge[0]]
    for p in edge[1:]:
        if np.linalg.norm(p - loop[-1]) > 0.07:
            loop.append(p)
    sweep(parts, [p + vec(0, 0, 0.02) for p in loop], 0.075, 6, "iron", True)
    for k in range(0, len(loop), max(1, len(loop) // 7)):
        stud(parts, loop[k] + vec(0, 0, 0.08), (0, 0, 1), 0.05, 0.06, "steel")
    rig.take(parts, "spine")
    # The bars are one door, hung from the top of the arch.
    for x, top in ((-0.18, 0.24), (0.0, 0.31), (0.18, 0.24)):
        sweep(parts, [mouth + vec(x, -0.28, -0.05), mouth + vec(x, top, -0.05)], 0.033, 6, "iron")
    for y, half in ((-0.2, 0.33), (0.2, 0.27)):
        sweep(parts, [mouth + vec(-half, y, -0.04), mouth + vec(half, y, -0.04)], 0.03, 6, "iron")
    rig.take(parts, "grate")

    tall = base.p[..., 1].max()

    def rule(t):
        colour, glow = rock(t, KILN, tall)
        near = np.hypot(t.p[:, 0] - mouth[0], (t.p[:, 1] - mouth[1]) * 1.2)
        soot = np.clip((0.95 - near) / 0.4, 0, 1) * (t.p[:, 2] > mouth[2] - 0.5)
        warm = np.clip((0.66 - near) / 0.18, 0, 1) * (t.p[:, 2] > mouth[2] - 0.5)
        colour = colour * (1 - 0.6 * soot)[:, None]
        ember = grad(FIRE, warm * 0.6)
        colour = mix(colour, ember, warm * 0.45)
        return colour, glow + ember * (warm * 0.3)[:, None]

    repaint(base, rule)
    write("vac_lua", base, parts.faces, rig, {"kiln": glow_wall})


def thiet_quyen():
    """Wave 15: bent double on two fists that have gone to forged iron, their knuckles still hot."""
    def shape(r):
        r.turn("Spine", "x", 40)
        r.turn("Neck", "x", -28)
        r.turn("Head", "x", -12)
        r.grow("Spine2", 1.1)
        for side, out in (("L", 1), ("R", -1)):
            r.move(side + " Clavicle", (out * 0.16, 0, 0))
            r.turn(side + " Thigh", "x", -38)
            r.turn(side + " Calf", "x", 56)
            r.turn(side + " Foot", "x", -18)
            r.stretch(side + " Thigh", 0.86, 1.1)
        r.grow("L Forearm", 1.72)
        r.grow("R Forearm", 1.1)
        ground = min(r.at("L Toe0")[1], r.at("R Toe0")[1])
        for side, out in (("L", 1), ("R", -1)):
            shoulder = r.at(side + " UpperArm")
            r.aim(side + " UpperArm", side + " Hand",
                  vec(shoulder[0] + out * 0.34, ground + (0.38 if side == "L" else 1.14), shoulder[2] + 0.8))

    base = brute(shape)
    iron = base.led_by("Forearm", "Hand", "Finger")
    knuckles = []
    for side in ("L", "R"):
        arm = base.p[base.led_by(side + " Forearm", side + " Hand", side + " Finger")].reshape(-1, 3)
        end = arm[arm[:, 1] < np.percentile(arm[:, 1], 14)]
        knuckles.append(end.mean(0) + vec(0, 0.02, end[:, 2].max() - end[:, 2].mean() - 0.12))
    for side in ("L", "R"):
        arm = base.p[base.led_by(side + " Forearm", side + " Hand", side + " Finger")]
        print(side, "fist lowest %.2f" % arm[..., 1].min(), end="; ")
    print("feet lowest %.2f" % base.p[base.led_by("Foot", "Toe")][..., 1].min())
    parts = dragon.Parts(base.p)
    # The talons it grabs with, in a ring about the end of the right fist and kept inside it.
    elbow, wrist = joint(base, "R Forearm"), joint(base, "R Hand")
    down = unit(wrist - elbow)
    ways = boss_anims.talon_ways(down)
    roots = [wrist + down * 0.16 + way * 0.22 for way in ways]
    talons = []
    for i, foot in enumerate(roots):
        talons += [("talon%d" % i, "hand_R", foot), ("talontip%d" % i, "talon%d" % i, foot + down * 0.62)]
    rig = boss_rig.brute(base, talons)
    rig.tucked = {"talon%d" % i: boss_anims.TUCKED for i in range(len(roots))}
    for side, knuckle in zip(("L", "R"), knuckles):
        elbow, wrist = joint(base, side + " Forearm"), joint(base, side + " Hand")
        along = wrist - elbow
        # The wrist's iron cuff, and the line at the elbow where the two have been fused.
        band(parts, elbow + along * 0.72, along, 0.085, 0.05, "steel", reach=1.1, around=24, rivets=4,
             rivet_zone="bronze")
        band(parts, elbow + along * 0.1, along, 0.035, 0.015, "molten", reach=1.0, around=18)
        rig.take(parts, "fore_" + side)
        for dx in (-0.22, 0.0, 0.22):
            start = knuckle + vec(dx, 0.14, 4)
            hit = parts.cast(start, (0, 0, -1))
            if hit is not None and hit[2] > knuckle[2] - 0.6:
                stud(parts, hit - vec(0, 0, 0.03), (0, -0.1, 1), 0.1, 0.17, "hot")
        rig.take(parts, "hand_" + side)
    for i, (foot, way) in enumerate(zip(roots, ways)):
        tip = foot + down * 0.62
        parts.tube([foot + down * h + way * lean for h, lean in ((-0.05, 0), (0.2, 0.03), (0.48, 0.03), (0.68, 0))],
                   (0.13, 0.18, 0.155, 0.11), 5, "talon")
        rig.take(parts, "talon%d" % i)
        parts.tube([tip + down * h + way * lean for h, lean in ((-0.08, 0), (0.1, 0.02), (0.36, -0.03), (0.64, -0.13))],
                   (0.105, 0.14, 0.09, 0), 5, "talon_tip")
        rig.take(parts, "talontip%d" % i)

    tall = base.p[..., 1].max()

    def rule(t):
        colour, glow = rock(t, ASH, tall, 1.5)
        mine = iron[t.face]
        facing = t.n @ unit(vec(0.3, 0.8, 0.5))
        sheen = np.clip(0.3 + 0.42 * facing + 0.16 * (stretched(t.was) - 0.5)
                        + 0.16 * (noise(t.p, 0.45, 85) - 0.5), 0, 1)
        metal_ = grad(BLACK_IRON, sheen)
        near = np.min([np.linalg.norm(t.p - k, axis=1) for k in knuckles], axis=0)
        heat = np.clip(1.12 - near / 0.66 + (noise(t.p, 0.13, 87) - 0.5) * 0.3, 0, 1)
        fire = grad([(0.0, "2a0a04"), (0.4, "8a1e06"), (0.66, "ee5c08"), (0.86, "ffb22e"), (1.0, "fff0b8")], heat)
        burn = np.clip(heat * 2.2 - 0.55, 0, 1)[:, None]
        lit = np.clip(t.lit.max(1) * 4, 0, 1)[:, None]
        metal_ = metal_ * (1 - lit) + grad(FIRE, t.lit.max(1) * 1.2) * lit
        metal_ = metal_ * (1 - burn) + fire * burn
        metal_glow = np.maximum(fire * np.clip(heat * 2.0 - 0.8, 0, 1)[:, None], grad(FIRE, t.lit.max(1)) * lit * 0.7)
        colour[mine], glow[mine] = metal_[mine], metal_glow[mine]
        return colour, glow

    repaint(base, rule)

    def hot(t):
        colour = grad([(0.0, "f5600a"), (1.0, "ffdc7a")], noise(t.p, 0.1, 89))
        return colour, colour * 0.9

    def forged(heat):
        def brush(t):
            sheen = np.clip(0.42 + 0.3 * t.n[:, 1] + 0.3 * (noise(t.p, 0.2, 91) - 0.5), 0, 1)
            fire = grad([(0.0, "8a1e06"), (0.5, "ee5c08"), (1.0, "ffe08a")], heat(t))
            much = np.clip(heat(t) * 1.6, 0, 1)[:, None]
            return grad(BLACK_IRON, sheen) * (1 - much) + fire * much, fire * much * 0.9
        return brush

    write("thiet_quyen", base, parts.faces, rig, {
        "hot": hot, "talon": forged(lambda t: np.clip(0.3 - t.mark * 0.5, 0, 1)),
        "talon_tip": forged(lambda t: np.clip(t.mark * 1.3 - 0.35, 0, 1))})


def hoa_son():
    """Wave 10: the mountain that woke. A volcano stands on its back, its crater tipped to the front so
    the fire in it is seen over the giant's head, and what boils over runs down both sides of that head."""
    def shape(r):
        r.grow("Pelvis", 1.14)  # the biggest of the three
        r.grow("Spine2", 1.14)
        r.turn("Spine", "x", 12)
        r.turn("Neck", "x", -10)
        r.turn("Head", "x", -4)
        for side, out in (("L", 1), ("R", -1)):
            r.stretch(side + " Thigh", 1.14, 1.3)
            r.stretch(side + " Calf", 1.08, 1.28)
            r.grow(side + " Foot", 1.2)
        r.turn("L UpperArm", "z", 14)
        r.turn("R UpperArm", "z", -8)
        r.grow("L UpperArm", 1.12)
        r.grow("L Forearm", 1.36)

    base = brute(shape)
    torso = dragon.Parts(base.p[base.led_by("Spine", "Clavicle", "Neck", "UpperArm")])
    body = dragon.Parts(base.p)
    chest, head = joint(base, "Spine2"), joint(base, "Head")
    centre = vec(chest[0] - 0.08, 0.0, -0.1)
    sides, levels, top = 18, (0.0, 0.2, 0.44, 0.72, 1.0), 4.8
    rng = np.random.default_rng(7)
    turns = np.arange(sides) / sides * np.pi * 2
    ways = [vec(np.sin(t), 0, np.cos(t)) for t in turns]
    jag = rng.uniform(-0.1, 0.13, sides)
    jag[0], jag[1], jag[-1] = -0.3, -0.1, -0.12  # the notch it boils over through, at the front

    # The cone: wide at the foot and drawn in hollow flanks to the rim, ridged and gullied down its sides.
    rings = [[] for _ in levels]
    for i, way in enumerate(ways):
        deep = 0.76 if way[2] > 0 else 0.76  # it may stand forward, but not hang out behind
        foot = centre + way * vec(1.5, 0, deep)
        hit = torso.cast(foot + vec(0, 9, 0), (0, -1, 0))
        low = hit[1] - 0.24 if hit is not None else 3.55
        high = top - 0.26 * np.cos(turns[i]) + jag[i]
        for k, t in enumerate(levels):
            mouth = vec(0.55, 0, 0.45)
            reach = mouth + (vec(1.5, 0, deep) - mouth) * (1 - t) ** 1.25
            ridge = (0.15 if i % 2 == 0 else -0.08) * (1 - 0.75 * t) + rng.uniform(-0.05, 0.05)
            at = centre + way * reach * (1 + ridge) + vec(0, 0, 0.1 * t)
            knock = rng.uniform(-0.11, 0.11, 3) * (1.0 if 0 < k < len(levels) - 1 else 0.0)
            rings[k].append(vec(at[0], low + (high - low) * t, at[2]) + knock)
    parts = dragon.Parts(base.p)
    # The mountain sits on the chest; its upper part has a bone of its own, to heave with.
    rig = boss_rig.brute(base, [("crater", "chest", vec(centre[0], 3.55, centre[2]))])

    def rising(corners, marks):
        up = boss_rig.smooth(0.1, 0.65, marks)
        return {"chest": 1 - up, "crater": up}

    for k in range(len(levels) - 1):
        low, high = rings[k], rings[k + 1]
        marks = (levels[k], levels[k], levels[k + 1], levels[k + 1])
        for i in range(sides):
            j = (i + 1) % sides
            core = vec(centre[0], (low[i][1] + high[i][1]) / 2, centre[2])
            if (i + k) % 2:
                face(parts, low[i], low[j], high[i], "crag", core, (marks[0], marks[1], marks[3]))
                face(parts, low[j], high[j], high[i], "crag", core, (marks[1], marks[2], marks[3]))
            else:
                quad(parts, low[i], low[j], high[j], high[i], "crag", core, marks)
    rig.take(parts, rising, lead=True)

    under = []
    for p, way in zip(rings[0], ways):
        hit = body.cast((p[0], p[1] - 0.6, -6.0), (0, 0, 1)) if way[2] < 0.1 else None
        if hit is None:
            under.append(p - vec(0, 0.02, 0))
        else:
            drop = rng.uniform(0.35, 0.95)
            under.append(vec(p[0], p[1] - drop, max(p[2], hit[2] + 0.04)))
    for i in range(sides):
        j = (i + 1) % sides
        core = vec(centre[0], rings[0][i][1] - 0.3, centre[2])
        quad(parts, under[i], under[j], rings[0][j], rings[0][i], "crag", core)
    rig.take(parts, "chest", lead=True)

    # The crater: a lip, the wall going down inside it, and what stands there.
    lip = rings[-1]
    axis = vec(centre[0], top - 0.3, centre[2] + 0.07)
    inner = [axis + (p - axis) * vec(0.76, 1, 0.76) - vec(0, 0.05, 0) for p in lip]
    pool = [vec(axis[0] + (p[0] - axis[0]) * 0.55, axis[1] - 0.14, axis[2] + (p[2] - axis[2]) * 0.55) for p in lip]
    for i in range(sides):
        j = (i + 1) % sides
        quad(parts, lip[i], lip[j], inner[j], inner[i], "crag", axis - UP * 2, (1, 1, 1, 1))
        out = axis + ways[i] * 1.6 - UP * 0.7
        quad(parts, inner[i], inner[j], pool[j], pool[i], "kiln", out, (0.2, 0.2, 1, 1))
        face(parts, axis - vec(0, 0.1, 0), pool[i], pool[j], "molten", axis - UP * 2)
    rig.take(parts, "crater", lead=True)

    def on_top(x, z):
        hit = body.cast((x, 9, z), (0, -1, 0))
        return None if hit is None else hit + vec(0, 0.05, 0)

    def on_front(x, y):
        hit = body.cast((x, y, 6), (0, 0, -1))
        return None if hit is None else hit + vec(0, 0, 0.05)

    def flow(path, wide, way):
        path = [p for p in path if p is not None]
        radii = np.interp(np.linspace(0, 1, len(path)), [0, 0.3, 0.75, 1], [wide * 0.7, wide, wide * 0.75, 0.015])
        sweep(parts, path, radii, 6, "molten", flat=(way, 0.42))

    # Out through the notch, down the front of the cone, and parting at the head.
    stream = [inner[0] + vec(0, 0.03, 0)] + [rings[k][0] + vec(0, 0.02, 0.07) for k in (4, 3, 2, 1)]
    sweep(parts, stream, [0.09, 0.14, 0.12, 0.11, 0.1], 7, "molten", flat=(vec(0, 0.35, 1), 0.42))
    for side in (1, -1):
        flow([stream[-1], on_top(head[0] + side * 0.5, 0.3), on_top(head[0] + side * 0.66, 0.56),
              on_front(head[0] + side * 0.74, 3.25), on_front(head[0] + side * 0.7, 2.85)], 0.1, vec(0, 0.6, 1))
    # Two more over the sides, onto the shoulders.
    for i, wide in ((5, 0.095), (12, 0.085)):
        way = ways[i]
        path = [inner[i]] + [rings[k][i] + way * 0.06 for k in (4, 3, 2, 1)]
        foot = rings[0][i]
        for reach in (0.22, 0.48):
            path.append(on_top(foot[0] + way[0] * reach, foot[2] + way[2] * reach))
        flow(path, wide, way + UP * 0.4)

    # And down the back.
    for i, wide in ((8, 0.085), (10, 0.065)):
        way = ways[i]
        path = [inner[i]] + [rings[k][i] + way * 0.06 for k in (4, 3, 2, 1, 0)] + [under[i] + way * 0.05]
        hit = body.cast((under[i][0], under[i][1] - 0.35, -6.0), (0, 0, 1))
        path.append(None if hit is None else hit - vec(0, 0, 0.05))
        flow(path, wide, way + UP * 0.4)
    # What runs beside the head goes with the mountain and the chest, not with the head or the arms.
    rig.take(parts, without=["head", "neck"] + [b + s for b in ("upper_", "fore_", "hand_") for s in "LR"])

    tall = base.p[..., 1].max()

    def rule(t):
        colour, glow = rock(t, NIGHT, tall, 2.4)
        near = np.clip(1.0 - (np.linalg.norm(t.p - (centre + vec(0, top - 0.9, 0)), axis=1) - 1.0) / 1.0, 0, 1)
        lit = np.clip(t.lit.max(1) * 4, 0, 1)[:, None]
        hotter = grad(FIRE, np.clip(t.lit.max(1) * 2.4 + near * 0.6, 0, 1)) * lit
        return np.maximum(colour, hotter), np.maximum(glow, hotter)

    repaint(base, rule)

    def crag_brush(t):
        """Cinder: darker and warmer than the giant, cracked with fire higher up, red hot at the lip."""
        _, _, pick = cells(t.p, 0.3, 37)
        tone = np.clip(0.44 + 0.25 * (noise(t.p, 0.08, 29) - 0.5) + 0.55 * (noise(t.p, 0.34, 31) - 0.5)
                       + 0.3 * (pick - 0.5)
                       + 0.24 * t.n[:, 1] + 0.1 * t.n[:, 2], 0, 1)
        colour = mix(grad(NIGHT, tone), grad(CINDER, tone), np.clip(t.mark * 2.4 - 0.25, 0, 1))
        gap, _, _ = cells(t.p, 0.56, 33)
        crack = np.clip((0.038 - gap) / 0.022, 0, 1) * np.clip(t.mark * 3.0 - 1.7, 0, 1)
        rim = np.clip((t.mark - 0.9 + (noise(t.p, 0.13, 35) - 0.5) * 0.16) / 0.09, 0, 1)
        heat = np.maximum(crack * 0.7, rim * 0.95)
        fire = grad(FIRE, np.clip(0.1 + rim * 0.55 + crack * 0.35, 0, 1))
        return mix(colour, fire, heat), fire * (heat * 0.9)[:, None]

    write("hoa_son", base, parts.faces, rig, {"kiln": glow_wall, "crag": crag_brush})


CINDER = [(0.0, "0b0707"), (0.4, "261a19"), (0.72, "4c3936"), (1.0, "93766a")]


# ---------------------------------------------------------------- the two knights
# The middle of the fist on its right, which the player sees on the left.
FIST = vec(-0.93, 0.78, 0.18)


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def suit(base):
    """The knight's loose pieces by what they are: {name: faces}."""
    piece = base.pieces()
    out = {"body": piece == max(np.unique(piece), key=lambda l: (piece == l).sum()),
           "horns": np.zeros(len(piece), bool), "left": None, "right": None}
    for label in np.unique(piece):
        mine = piece == label
        points = base.p[mine].reshape(-1, 3)
        centre = (points.min(0) + points.max(0)) / 2
        if mine.sum() > 300 and not out["body"][mine][0]:
            out["left" if centre[0] > 0 else "right"] = mine
        elif points[:, 1].min() > 2.2 and abs(centre[0]) > 0.3:
            out["horns"] |= mine
        elif abs(centre[0]) < 0.1 and centre[1] > 1.9:
            out["head"] = mine
    return out


def resize(base, mine, factor, lift=0.0):
    middle = base.p[mine].reshape(-1, 3).mean(0)
    base.p[mine] = middle + (base.p[mine] - middle) * factor + (0.0, lift, 0.0)


def recoat(base, parts_of, plate, trim, cloth, horn, tall):
    """The knight's own painting in other colours: plate, its bright edges, its cloth, its horns."""
    def rule(t):
        r, g, b = t.was[:, 0], t.was[:, 1], t.was[:, 2]
        high, low = t.was.max(1), t.was.min(1)
        sat = (high - low) / np.maximum(high, 1e-6)
        tone = t.was @ np.array([0.35, 0.55, 0.1])
        red = (g < r * 0.34) & (r > 0.1) & (b < r * 0.4)
        bright = (sat > 0.66) & (high > 0.55) & ~red
        pale = parts_of["horns"][t.face] | ((sat < 0.42) & (high > 0.72))
        shade = lit_from_above(t, -0.4, tall)
        colour = grad(plate, np.clip((tone - 0.07) / 0.55, 0, 1)) * shade
        colour[red] = (grad(cloth, np.clip(high / 0.55, 0, 1)) * shade)[red]
        colour[pale] = grad(horn, np.clip((tone - 0.25) / 0.65, 0, 1))[pale]
        edge = grad(trim, np.clip((tone - 0.2) / 0.55, 0, 1))
        colour[bright] = edge[bright]
        lit = np.clip(t.lit.max(1) * 3, 0, 1)[:, None]
        glow = grad(trim, np.clip(t.lit.max(1) * 1.4, 0, 1)) * lit
        glow[bright] = np.maximum(glow[bright], edge[bright] * 0.45)
        return colour, glow

    repaint(base, rule)


def boots(parts, rig, base, body, zone, edge, height=0.38):
    """Sabatons for the suit, which came without feet: an arched shoe round the end of each leg, the
    toe turned a little out, two bright lames across the instep."""
    points = base.p[body].reshape(-1, 3)
    arch = [(-1.0, 0.0), (-1.03, 0.44), (-0.68, 0.88), (0.0, 1.04), (0.68, 0.88), (1.03, 0.44), (1.0, 0.0)]
    # (how far forward, width, height) of each slice from heel to toe
    slices = [(-0.27, 0.6, 0.48), (-0.21, 0.94, 0.86), (0.02, 1.1, 1.0), (0.21, 1.04, 0.78), (0.37, 0.86, 0.55),
              (0.5, 0.5, 0.36)]
    for side in (1, -1):
        leg = points[(points[:, 0] * side > 0.05) & (np.abs(points[:, 0]) < 0.9)]
        sole = leg[leg[:, 1] < 0.08]
        middle = (sole.min(0) + sole.max(0)) / 2 * vec(1, 0, 1)
        half = (sole.max(0) - sole.min(0))[0] / 2 + 0.075
        ahead = unit((side * 0.17, 0, 1))
        across = unit(np.cross(UP, ahead))
        rings = [[middle + ahead * z + across * (a * w * half) + UP * (b * h * height) for a, b in arch]
                 for z, w, h in slices]
        for back, front in zip(rings, rings[1:]):
            core = (back[0] + back[-1] + front[0] + front[-1]) / 4 + UP * 0.08
            for i in range(len(arch) - 1):
                quad(parts, back[i], back[i + 1], front[i + 1], front[i], zone, core)
            quad(parts, back[0], front[0], front[-1], back[-1], zone, core)
        for ring_, tip in ((rings[0], middle - ahead * 0.3 + UP * height * 0.2),
                           (rings[-1], middle + ahead * 0.6 + UP * height * 0.1)):
            core = middle + UP * 0.1
            for i in range(len(arch)):
                face(parts, ring_[i], ring_[(i + 1) % len(arch)], tip, zone, core)
        for k in (2, 3, 4):
            sweep(parts, [p + UP * 0.006 for p in rings[k]], 0.016, 5, edge)
        rig.take(parts, "foot_L" if side > 0 else "foot_R")


def along_line(line, u):
    k = min(int(u * (len(line) - 1)), len(line) - 2)
    f = u * (len(line) - 1) - k
    return line[k] + (line[k + 1] - line[k]) * f


def on_back(solid, x, y, gap=0.06, otherwise=-0.5):
    hit = solid.cast((x, y, -6.0), (0, 0, 1))
    return vec(x, y, (hit[2] if hit is not None else otherwise) - gap)


def drape(parts, solid, top, bottom, hems, rows, zone, folds, depth, gap=0.07):
    """Cloth hung from `top` to `bottom` (lists of points) behind `solid`: it lies on the back where it
    meets it, falls straight once clear, and opens into folds lower down. Marks run from 0 at the top
    to 1 at the torn hem; hems are each column's share of the length."""
    columns = len(hems) - 1
    grid = []
    for j in range(columns + 1):
        u = j / columns
        a, b = along_line(top, u), along_line(bottom, u)
        column = [a]
        for i in range(1, rows + 1):
            v = i / rows
            p = a + (b - a) * v * hems[j]
            p = p - vec(0, 0, 1) * depth * (0.15 + v) * (0.5 + 0.5 * np.cos(u * np.pi * 2 * folds))
            hit = solid.cast((p[0], p[1], -6.0), (0, 0, 1))
            if hit is not None:
                p[2] = min(p[2], hit[2] - gap)
            p[2] = min(p[2], column[-1][2] + 0.035)
            column.append(p)
        grid.append(column)
    for i in range(1, rows + 1):  # no single column poked out by a spike
        z = np.array([c[i][2] for c in grid])
        for j in range(1, columns):
            grid[j][i][2] = min(z[j], (z[j - 1] + z[j] + z[j + 1]) / 3)
    for j in range(columns):
        for i in range(rows):
            corners = [grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1]]
            quad(parts, *corners, zone, corners[0] + vec(0, 0, 1), (i / rows, i / rows, (i + 1) / rows, (i + 1) / rows))


def collar(parts, top, zone):
    """The cloth rolled over where it hangs from."""
    path = [along_line(top, u) for u in np.linspace(0, 1, 13)]
    sweep(parts, path, 0.058, 7, zone, marks=np.zeros(len(path)))


def brooch(parts, at, out, radius):
    lathe(parts, [(radius, -0.04), (radius, 0.035), (radius * 0.7, 0.072), (radius * 0.46, 0.056)], 12, at, unit(out),
          "edge")
    lathe(parts, [(radius * 0.48, 0.05), (radius * 0.3, 0.096), (0.0, 0.118)], 8, at, unit(out), "gem")


def strap(parts, solid, x, width, route, zone, trim, lift=0.04):
    """A flat band laid over the shoulder. route: ("back", y), ("top", z) and ("front", y) stations,
    each felt for on the body. Returns the last one's middle."""
    stations = []
    for kind, value in route:
        found = []
        for dx in (-width / 2, 0.0, width / 2):
            if kind == "top":
                hit = solid.cast((x + dx, 9.0, value), (0, -1, 0))
                found += [] if hit is None else [hit[1]]
            else:
                way = 1 if kind == "back" else -1
                hit = solid.cast((x + dx, value, -6.0 * way), (0, 0, way))
                found += [] if hit is None else [hit[2]]
        if not found:
            continue
        if kind == "top":
            stations.append(vec(x, sorted(found)[(len(found) - 1) // 2] + lift, value))
        else:
            stations.append(vec(x, value, min(found) - lift if kind == "back" else max(found) + lift))
    half = vec(width / 2, 0, 0)
    for a, b in zip(stations, stations[1:]):
        quad(parts, a - half, a + half, b + half, b - half, zone, vec(x * 0.6, 2.0, 0.0))
    for side in (-1, 1):
        sweep(parts, [p + half * side + unit(p - vec(x * 0.6, 2.0, 0.0)) * 0.008 for p in stations], 0.015, 5, trim)
    return stations[-1]


def chain(parts, solid, a, b, sag, links, zone):
    for k in range(links):
        u = (k + 0.5) / links
        p = a + (b - a) * u - UP * sag * np.sin(np.pi * u)
        hit = solid.cast((p[0], p[1], 6.0), (0, 0, -1))
        if hit is not None:
            p[2] = max(p[2], hit[2] + 0.04)
        ring(parts, p, vec(0, 0, 1) if k % 2 else vec(0.2, 1, 0.4), 0.052, 0.016, zone, 10, 4)


def gem(t):
    colour = grad([(0.0, "c22c03"), (0.6, "ff7a14"), (1.0, "ffe08a")], noise(t.p, 0.06, 71))
    return colour, colour * 0.85


NIGHT_STEEL = [(0.0, "0a0b12"), (0.35, "20242f"), (0.68, "49506a"), (1.0, "aab1c6")]
EMBER_EDGE = [(0.0, "4a0a03"), (0.45, "c42e08"), (0.8, "f8761a"), (1.0, "ffc85a")]
CRIMSON = [(0.0, "240205"), (0.45, "6e0a10"), (0.8, "b81c18"), (1.0, "ea5030")]
PALE_STEEL = [(0.0, "3a3c48"), (0.5, "8c92a4"), (1.0, "eef0f8")]
OLD_BRONZE = [(0.0, "150e05"), (0.35, "432d0f"), (0.68, "8c6622"), (1.0, "e6c470")]
GOLD_EDGE = [(0.0, "4a2004"), (0.45, "b4641a"), (0.8, "f0b044"), (1.0, "ffe6a0")]
SOOT_CLOTH = [(0.0, "0b0809"), (0.45, "1f1718"), (0.8, "3b2c29"), (1.0, "5e4840")]
IVORY = [(0.0, "4a3218"), (0.5, "bfa06c"), (1.0, "fff0c8")]


def dimmed(stops, by=0.55):
    return [(at, "%02x%02x%02x" % tuple(int(int(c[k:k + 2], 16) * by) for k in (0, 2, 4))) for at, c in stops]


def xich_kiem():
    """Wave 20: the swordsman. Tall and narrow-waisted, one great pauldron, a flame for a crest, a
    half cloak off one shoulder and a sabre, still red from the forge, carried low and ready."""
    base = Base("forge_knight")
    wear = suit(base)
    boss_rig.knight_shares(base, wear)
    # The arm stays where it was modelled: the hand is welded to the thigh, and moving it tears both.
    resize(base, wear["right"], 0.74, 0.02)
    resize(base, wear["left"], 1.12, 0.07)
    # The horns go; its crest is fire.
    keep = ~wear["horns"]
    base.keep(keep)
    wear = {k: v[keep] for k, v in wear.items()}

    def lanky(p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        wide = np.interp(y, [0.0, 0.6, 1.25, 1.9, 2.4, 3.2], [0.92, 0.86, 0.74, 0.9, 0.94, 0.94])
        nx = np.sign(x) * (np.minimum(np.abs(x), 0.6) * wide + np.maximum(np.abs(x) - 0.6, 0) * 0.94)
        ny = np.where(y < 1.2, y * 1.52, y + 1.2 * 0.52)
        return np.stack([nx, ny, z + np.maximum(ny - 2.3, 0) * 0.1], -1)

    base.p = lanky(base.p)
    base.flatten()
    fist = lanky(FIST)
    tall = base.p[..., 1].max()
    recoat(base, {"horns": np.zeros(len(base.p), bool)}, NIGHT_STEEL, EMBER_EDGE, CRIMSON, PALE_STEEL, tall)
    parts = dragon.Parts(base.p)
    # The half cloak's line, needed early for the bones that swing it.
    solid = dragon.Parts(base.p)
    top = [on_back(solid, x, y) for x, y in ((0.08, 2.72), (0.34, 2.56), (0.6, 2.54), (0.86, 2.66))]
    bottom = [vec(-0.02, 0.75, -1.12), vec(0.8, 0.55, -1.42), vec(1.62, 0.82, -1.1)]
    hung = along_line(top, 0.5)
    rig = boss_rig.knight(base, lanky, [("cape1", "chest", hung),
                                        ("cape2", "cape1", (hung + along_line(bottom, 0.5)) / 2)])
    boots(parts, rig, base, wear["body"], "boot", "edge", 0.42)

    # The crest: three tongues of flame swept back off the helm, fanned so it has width head on.
    helm = base.p[wear["head"]].reshape(-1, 3)
    crown = vec(0.0, helm[:, 1].max() - 0.12, helm[:, 2].mean() + 0.22)
    for x, long, thick in ((0.0, 1.0, 0.13), (-0.2, 0.68, 0.085), (0.2, 0.68, 0.085)):
        path = [crown + vec(x * a, b * long, -c * long)
                for a, b, c in ((0.5, 0.0, 0.0), (0.9, 0.34, 0.2), (1.3, 0.48, 0.55), (1.7, 0.46, 0.9),
                                (2.0, 0.66, 1.22))]
        sweep(parts, path, [thick * 0.7, thick, thick * 0.72, thick * 0.42, 0.0], 7, "crest",
              flat=(vec(1, 0, 0), 0.6))
    rig.take(parts, "head")

    # The half cloak: pinned behind the great pauldron, strapped over the shoulder to a clasp in front.
    drape(parts, solid, top, bottom, [0.86, 1.0, 0.82, 0.96, 0.74, 0.92, 1.0, 0.84, 0.95, 0.8, 0.97], 13, "cape",
          2.5, 0.13)
    rig.take(parts, boss_rig.cape)
    collar(parts, top, "cape")
    for end in (top[0], top[-1]):
        brooch(parts, end - vec(0, 0, 0.05), (0, 0.2, -1), 0.1)
    end = strap(parts, solid, 0.36, 0.14,
                [("back", 2.6), ("top", -0.4), ("top", -0.24), ("top", -0.08), ("top", 0.08), ("top", 0.24),
                 ("front", 2.72), ("front", 2.52)], "cape", "edge")
    brooch(parts, end, (0, 0.1, 1), 0.12)
    rig.take(parts, "chest")

    # The sabre.
    way = unit((-0.5, 0.4, 0.77))  # low and forward, the point well clear of the body
    across = unit(np.cross(way, vec(0, 0, 1)))  # upward: the edge is under, the point sweeps up
    sweep(parts, [fist - way * 0.34, fist + way * 0.24], 0.07, 8, "grip")
    for along in (-0.26, -0.1, 0.06):
        ring(parts, fist + way * along, way, 0.075, 0.015, "edge", 10, 4)
    ring(parts, fist - way * 0.43, unit(np.cross(way, across)), 0.09, 0.033, "edge", 12, 6)
    hilt = fist + way * 0.3
    sweep(parts, [hilt - across * 0.3 - way * 0.06, hilt - across * 0.12 + way * 0.02, hilt + across * 0.12 + way * 0.02,
                  hilt + across * 0.3 + way * 0.14], [0.03, 0.065, 0.065, 0.025], 6, "edge")
    length = 2.15
    outline = [(0.0, 0.1), (0.3, 0.12), (0.58, 0.15), (0.8, 0.23), (1.0, 0.42), (0.95, 0.12), (0.82, -0.05),
               (0.6, -0.13), (0.3, -0.13), (0.0, -0.11)]
    extrude(parts, [(x * length, y_) for x, y_ in outline], hilt + way * 0.04, way, across, 0.06, "blade",
            [x * 0.92 + 0.08 for x, _ in outline])
    rig.take(parts, "hand_R")

    def crest_brush(t):
        heat = np.clip(t.mark + (noise(t.p, 0.11, 97) - 0.5) * 0.22, 0, 1)
        colour = grad([(0.0, "3a0306"), (0.4, "a0100e"), (0.7, "f04a0a"), (1.0, "ffc24a")], heat)
        return colour, colour * np.clip((heat - 0.45) / 0.4, 0, 1)[:, None]

    write("xich_kiem", base, parts.faces, rig,
          {"plate": metal(NIGHT_STEEL, "5a1c10", 41), "edge": metal(EMBER_EDGE, "7a2408", 43),
           "boot": metal(dimmed(NIGHT_STEEL), "3a120a", 42),
           "cape": woven(CRIMSON), "crest": crest_brush, "grip": cloth(LEATHER), "gem": gem})


def tan_ky():
    """Wave 25: the standard-bearer. Old bronze in a long war skirt and a cloak to the ground, the
    tattered standard planted at its side."""
    base = Base("forge_knight")
    wear = suit(base)
    boss_rig.knight_shares(base, wear)
    for side, mine in (("left", wear["left"]), ("right", wear["right"])):
        resize(base, mine, 1.04, 0.02)
    # The skirt covers its thighs; their guards would only poke through.
    piece = base.pieces()
    keep = ~np.isin(piece, [l for l in np.unique(piece) if (piece == l).sum() == 90])
    base.keep(keep)
    wear = {k: v[keep] for k, v in wear.items()}

    def upright(p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        return np.stack([x, np.where(y < 1.2, y * 1.15, y + 1.2 * 0.15), z], -1)

    base.p = upright(base.p)
    base.flatten()
    # The helmet is on a bone of its own, to be torn off: there is only fire in the armour.
    base.bones["helm"] = base.bones.pop("head")
    fist = upright(FIST * vec(-1, 1, 1))  # the other hand from the swordsman's
    tall = base.p[..., 1].max()
    recoat(base, wear, OLD_BRONZE, GOLD_EDGE, SOOT_CLOTH, IVORY, tall)
    parts = dragon.Parts(base.p)
    # The standard leans out from the hand that holds it; the cloak hangs from the shoulders.
    lean = 0.2

    def pole(y):
        return vec(fist[0] + (y - fist[1]) * lean, y, fist[2] + 0.08)

    flag_wide, flag_long = 0.92, 1.56
    bar = pole(4.3) + vec(0, 0, 0.08)
    hung = vec(0.0, 2.12, -0.45)
    waist, hem, gape = 1.38, 0.2, np.radians(33)
    rig = boss_rig.knight(base, upright, [
        ("cape1", "chest", hung), ("cape2", "cape1", vec(0.0, 1.1, -1.0)), ("skirt", "hips", vec(0, waist, -0.03)),
        ("standard", "root", pole(fist[1])), ("banner1", "standard", bar),
        ("banner2", "banner1", bar - vec(0, flag_long * 0.42, 0)),
        ("helm", "head", upright(vec(0, 2.32, 0.05)))])
    boots(parts, rig, base, wear["body"], "boot", "edge", 0.34)

    # The war skirt: waist to ankle, open down the front over the tabard.
    def skirt(theta, t, out=0.0):
        flare = t ** 0.8
        fold = 1 + 0.07 * np.sin(theta * 9) * t
        return vec(np.sin(theta) * ((0.54 + 0.36 * flare) * fold + out), waist + (hem - waist) * t,
                   np.cos(theta) * ((0.46 + 0.34 * flare) * fold + out) - 0.03)

    before = len(parts.faces)
    round_it = np.linspace(gape, 2 * np.pi - gape, 33)
    downs = np.linspace(0, 1, 7)
    for a, b in zip(round_it, round_it[1:]):
        for s, t in zip(downs, downs[1:]):
            core = vec(0, waist + (hem - waist) * (s + t) / 2, -0.03)
            quad(parts, skirt(a, s), skirt(b, s), skirt(b, t), skirt(a, t), "skirt", core,
                 (s * 0.5, s * 0.5, t * 0.5, t * 0.5))
    sweep(parts, [skirt(a, 1.0, 0.01) for a in round_it], 0.03, 6, "edge")
    for edge in (gape, 2 * np.pi - gape):
        sweep(parts, [skirt(edge, t, 0.01) for t in downs], 0.028, 6, "edge")
    sweep(parts, [skirt(a, 0.02, 0.025) for a in round_it], 0.05, 6, "edge")
    # Pointed plates hung from the belt over it, two a side.
    for middle, wide, long in ((52, 15, 0.66), (96, 17, 0.56)):
        for side in (1, -1):
            a = np.radians(middle) * side
            half = np.radians(wide)
            rows = []
            for t, w in ((0.0, 1.0), (long * 0.4, 1.04), (long * 0.75, 0.82)):
                rows.append([skirt(a + half * w * f, t, 0.055) for f in (-1, 0, 1)])
            point = skirt(a, long, 0.06)
            core = vec(0, waist - 0.3, -0.03)
            for upper, lower in zip(rows, rows[1:]):
                for i in range(2):
                    quad(parts, upper[i], upper[i + 1], lower[i + 1], lower[i], "plate", core)
            for i in range(2):
                face(parts, rows[-1][i], rows[-1][i + 1], point, "plate", core)
            sweep(parts, [r[0] for r in rows] + [point] + [r[2] for r in rows[::-1]], 0.02, 5, "edge")
    skirt_faces = np.array([f[0] for f in parts.faces[before:]])

    def skirted(corners, marks):
        """The skirt hangs from the hips; lower down, each side goes some way with its leg."""
        x, y = corners[..., 0], corners[..., 1]
        legged = 0.7 * boss_rig.smooth(0.15, 0.85, (waist - y) / (waist - hem)) * boss_rig.smooth(0.02, 0.4, np.abs(x))
        return {"skirt": 1 - legged, "thigh_L": legged * (x > 0), "thigh_R": legged * (x <= 0)}

    rig.take(parts, skirted)

    # The cloak: pinned behind each shoulder, falling to the floor, clear of the skirt.
    solid = dragon.Parts(np.concatenate([base.p, skirt_faces]))
    top = [on_back(solid, x, y) for x, y in ((-0.8, 2.24), (-0.4, 2.14), (0.0, 2.1), (0.4, 2.14), (0.8, 2.24))]
    bottom = [vec(-1.36, 0.1, -0.98), vec(-0.78, 0.07, -1.32), vec(0.0, 0.06, -1.42), vec(0.78, 0.07, -1.32),
              vec(1.36, 0.1, -0.98)]
    drape(parts, solid, top, bottom, [0.95, 0.87, 1.0, 0.9, 0.98, 0.84, 1.0, 0.89, 0.97, 0.83, 1.0, 0.91, 0.96], 13,
          "cape", 4, 0.13)
    rig.take(parts, boss_rig.cape)
    collar(parts, top, "cape")
    for end in (top[0], top[-1]):
        brooch(parts, end - vec(0, 0, 0.05), (0, 0.2, -1), 0.11)
    # Over both shoulders to two clasps on the breast, a chain slung between them.
    body = dragon.Parts(base.p[~wear["horns"]])
    ends = []
    for side in (1, -1):
        end = strap(parts, body, side * 0.38, 0.13,
                    [("back", 2.2), ("top", -0.4), ("top", -0.24), ("top", -0.08), ("top", 0.08), ("top", 0.24),
                     ("front", 2.36), ("front", 2.16)], "skirt", "edge")
        brooch(parts, end, (0, 0.1, 1), 0.105)
        ends.append(end + vec(0, -0.02, 0.07))
    chain(parts, body, ends[0], ends[1], 0.15, 10, "edge")
    rig.take(parts, "chest")

    # The standard, its butt on the ground.
    mast = unit(pole(1.0) - pole(0.0))
    sweep(parts, [pole(0.0), pole(4.62)], 0.058, 8, "grip")
    sweep(parts, [pole(0.0), pole(0.26)], [0.02, 0.085], 8, "edge")
    for y in (fist[1] - 0.34, fist[1] + 0.36, 4.3):
        ring(parts, pole(y), mast, 0.07, 0.028, "edge", 10, 5)
    extrude(parts, [(0.0, 0.05), (0.14, 0.15), (0.6, 0.0), (0.14, -0.15), (0.0, -0.05)], pole(4.6), mast,
            np.cross(vec(0, 0, 1), mast), 0.05, "edge")
    sweep(parts, [bar - vec(flag_wide / 2 + 0.11, 0, 0), bar + vec(flag_wide / 2 + 0.11, 0, 0)], 0.04, 8, "grip")
    for side in (1, -1):
        ring(parts, bar + vec(side * (flag_wide / 2 + 0.11), 0, 0), vec(1, 0, 0), 0.042, 0.028, "edge", 10, 5)
    rig.take(parts, "standard")
    columns, rows = 10, 12
    hems = [0.99, 1.0, 0.9, 0.86, 0.76, 0.68, 0.73, 0.86, 0.88, 1.0, 0.95]  # a torn swallow tail
    origin = bar + vec(flag_wide / 2, -0.05, 0.02)

    def hang(i, j):
        u, v = j / columns, i / rows
        drop = v * flag_long * hems[j]
        return origin + vec(-u * flag_wide, -drop, 0.04 + 0.045 * np.sin(u * 7.0 + v * 2.6) * (0.3 + v))

    holes = {(7, 2, 0), (7, 2, 1), (8, 2, 0), (4, 8, 1), (9, 6, 0)}
    for i in range(rows):
        for j in range(columns):
            corners = [hang(i, j), hang(i, j + 1), hang(i + 1, j + 1), hang(i + 1, j)]
            low = (i + 1) / rows
            for half, (picks, marks) in enumerate((((0, 1, 2), (i / rows, i / rows, low)),
                                                   ((0, 2, 3), (i / rows, low, low)))):
                if (i, j, half) not in holes:
                    face(parts, *(corners[k] for k in picks), "banner", corners[0] - vec(0, 0, 1), marks)

    def flying(corners, marks):
        lower = boss_rig.smooth(0.3, 0.7, marks)
        return {"banner1": 1 - lower, "banner2": lower}

    rig.take(parts, flying)

    def banner(t):
        colour, _ = woven(CRIMSON, seed=67)(t)
        u = (origin[0] - t.p[:, 0]) / flag_wide
        v = (origin[1] - t.p[:, 1]) / flag_long
        tone = noise(t.p, 0.09, 79)
        # A gold border down the sides and under the bar, and in the middle the flame of its master,
        # cut by a darker heart.
        border = (np.abs(u - 0.5) > 0.39) | (np.abs(v - 0.08) < 0.024)
        x, y = (u - 0.5) * flag_wide, (v - 0.4) * flag_long  # y runs down

        def tongue(cx, top_, foot, half, lean_):
            down = np.clip((y - top_) / (foot - top_), 0, 1)
            centre = cx + lean_ * np.sin(down * np.pi * 1.5) * (1 - down)
            width = half * np.sin(np.clip(down * 0.86, 0, 1) * np.pi) ** 0.8 * down ** 0.35
            return (y > top_) & (y < foot) & (np.abs(x - centre) < width)

        flame = (tongue(0.01, -0.36, 0.28, 0.19, 0.09) | tongue(-0.13, -0.14, 0.28, 0.09, -0.05)
                 | tongue(0.14, -0.1, 0.28, 0.08, 0.05))
        emblem = flame & ~tongue(0.0, -0.04, 0.23, 0.08, -0.04)
        gold = grad(GOLD_EDGE, np.clip(0.35 + tone * 0.6, 0, 1))
        burnt = t.mark > 0.8
        colour = mix(colour, gold, ((emblem | border) & ~burnt).astype(float))
        fire = np.clip((t.mark - 0.92) / 0.08, 0, 1)
        return colour, colour * (fire + 0.08)[:, None]

    write("tan_ky", base, parts.faces, rig,
          {"plate": metal(OLD_BRONZE, "2c3a2a", 47), "edge": metal(GOLD_EDGE, "7a3a0c", 49),
           "boot": metal(dimmed(OLD_BRONZE), "1c2418", 48), "cape": woven(SOOT_CLOTH),
           "skirt": woven(SOOT_CLOTH, seed=91), "grip": cloth(LEATHER), "banner": banner, "gem": gem})


ASHEN = [(0.0, "1c1614"), (0.35, "5a4c46"), (0.68, "a08d80"), (1.0, "eaddcc")]


def soldier(name, shielded):
    """One of the standard-bearer's fallen knights, called back out of the ash: the same suit gone
    pale, embers in its seams. One carries a round shield and a short sword, the other a long one."""
    base = Base("forge_knight")
    wear = suit(base)
    boss_rig.knight_shares(base, wear)
    for side in ("left", "right"):
        resize(base, wear[side], 0.86, 0.02)
    keep = ~wear["horns"]
    base.keep(keep)
    wear = {k: v[keep] for k, v in wear.items()}
    base.flatten()
    recoat(base, {"horns": np.zeros(len(base.p), bool)}, ASHEN, EMBER_EDGE, SOOT_CLOTH, IVORY, base.p[..., 1].max())
    parts = dragon.Parts(base.p)
    rig = boss_rig.knight(base, lambda p: p)
    boots(parts, rig, base, wear["body"], "boot", "edge", 0.34)

    way = unit((-0.5, 0.4, 0.77))  # as the swordsman holds his
    across = unit(np.cross(way, vec(0, 0, 1)))
    long, wide = (1.35, 0.1) if shielded else (2.05, 0.15)
    sweep(parts, [FIST - way * 0.3, FIST + way * 0.22], 0.06, 7, "grip")
    ring(parts, FIST - way * 0.36, unit(np.cross(way, across)), 0.07, 0.03, "edge", 10, 5)
    hilt = FIST + way * 0.26
    sweep(parts, [hilt - across * 0.3, hilt + across * 0.3], 0.045, 6, "edge")
    # Snapped off short of its point: a sword that was buried with its owner.
    outline = [(0.0, wide), (0.7, wide), (0.92, wide * 0.9), (1.0, wide * 0.2), (0.94, -wide * 0.3), (0.97, -wide * 0.9),
               (0.6, -wide), (0.0, -wide)]
    extrude(parts, [(x * long, y) for x, y in outline], hilt + way * 0.03, way, across, 0.055, "blade",
            [x * 0.92 + 0.08 for x, _ in outline])
    rig.take(parts, "hand_R")
    if shielded:
        middle = FIST * vec(-1, 1, 1) + vec(0.3, 0.02, 0)
        lathe(parts, [(0.0, -0.05), (0.7, -0.05), (0.74, 0.0), (0.7, 0.05), (0.3, 0.13)], 18, middle, vec(1, 0, 0), "plate")
        lathe(parts, [(0.3, 0.12), (0.24, 0.2), (0.08, 0.3), (0.0, 0.42)], 12, middle, vec(1, 0, 0), "edge")
        ring(parts, middle + vec(0.03, 0, 0), vec(1, 0, 0), 0.72, 0.045, "edge", 20, 6)
        sweep(parts, [middle - vec(0.32, 0.1, 0), middle - vec(0.04, 0.1, 0)], 0.05, 6, "grip")
        rig.take(parts, "hand_L")
    write(name, base, parts.faces, rig,
          {"plate": metal(ASHEN, "5a1c10", 53), "edge": metal(EMBER_EDGE, "7a2408", 55),
           "boot": metal(dimmed(ASHEN), "3a120a", 57), "grip": cloth(LEATHER)})


# ---------------------------------------------------------------- the dragon's first form
def cooled(base, size=1024):
    """The dragon's skin gone black and hard, fire only in its cracks and eyes."""
    old = decode(base.colour)
    which, weight = atlas(base.uv, size)
    used = which >= 0
    p = np.einsum("nk,nkj->nj", weight[used], base.p[which[used]])
    was = resized(old, size, size)[used][:, :3]
    tone = stretched(was)
    head = (base.bones["head"] + base.bones["jaw"])[which[used]].mean(1) > 0.5
    wing = sum(share for b, share in base.bones.items() if b.startswith("wing"))[which[used]].mean(1) > 0.5
    colour = grad(CRUST_STONE, np.clip(np.minimum(tone, 0.34) * 0.6 + 0.35 * noise(p, 0.5, 89) + 0.18, 0, 1))
    gap, _, pick = cells(p, 0.46, 97)
    colour *= (0.74 + 0.55 * pick)[:, None]
    colour *= (1 - 0.45 * np.clip((0.1 - gap) / 0.06, 0, 1))[:, None]
    hot = np.clip((0.055 - gap) / 0.035, 0, 1) * np.clip((noise(p, 0.7, 101) - 0.4) * 4, 0, 1) * np.where(wing, 0.12, 1.0)
    fire = grad([(0.0, "7a1404"), (0.6, "d83a08"), (1.0, "ff8a1e")], hot)
    colour = mix(colour, fire, hot)
    glow = fire * hot[:, None]
    glow = np.maximum(glow, resized(decode(base.glow), size, size)[used][:, :3] * 0.3)
    deep = head & (was.max(1) < 0.14)  # the eye sockets stay black
    colour[deep] *= 0.22
    glow[deep] = 0.0
    ball = which[used] >= len(base.p) - dragon.EYEBALL
    colour[ball] = was[ball]
    glow[ball] = resized(decode(base.glow), size, size)[used][ball, :3]
    pictures = []
    for values in (colour, glow):
        sheet = np.zeros((size, size, 4))
        sheet[used, :3] = values
        bleed(sheet, used.copy())
        pictures.append(sheet)
    base.colour = encode(pictures[0], True)
    base.glow = encode(pictures[1], False)
    base.normal = None


def heated(base, size=1024):
    """Half way from the red dragon to the cooled one (cooled()): the hide burns to the same crust,
    cell by cell of the same cracks, from the tail, legs and back inwards, the seams white hot; the
    breast still burns clear and the wings' edges are scorched."""
    old = decode(base.colour)
    which, weight = atlas(base.uv, size)
    used = which >= 0
    face, w = which[used], weight[used]
    p = np.einsum("nk,nkj->nj", w, base.p[face])
    n = np.einsum("nk,nkj->nj", w, base.n[face])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    was = resized(old, size, size)[used][:, :3]
    shine = resized(decode(base.glow), size, size)[used][:, :3]

    def bone(*names):
        return sum((np.einsum("nk,nk->n", w, base.bones[b][face]) for b in names if b in base.bones),
                   np.zeros(len(face)))

    def both(*names):
        return bone(*(b + s for b in names for s in ("_L", "_R")))

    wing = sum(np.einsum("nk,nk->n", w, share[face]) for b, share in base.bones.items() if b.startswith("wing"))
    # How far the crust has come over each place, 0 to 1.
    cover = sum(bone("tail%d" % i) * (0.42 + 0.08 * i) for i in range(1, 7))
    cover += both("arm", "thigh") * 0.34 + both("forearm", "shin") * 0.55 + both("hand", "hock", "foot") * 0.85
    fore = np.clip((n[:, 2] - 0.15) / 0.45, 0, 1)  # the breast and the throat's plates stay clear
    cover += bone("root", "hips", "spine", "chest") * np.clip(0.42 + 0.45 * n[:, 1], 0, 1) * (1 - fore)
    cover += bone("neck1", "neck2") * np.clip(0.42 + 0.45 * n[:, 1], 0, 1) * (1 - fore)
    cover += bone("head", "jaw") * 0.34

    tone = stretched(was)
    gap, _, pick = cells(p, 0.46, 97)  # the third phase's own cracks
    stone = grad(CRUST_STONE, np.clip(np.minimum(tone, 0.34) * 0.6 + 0.35 * noise(p, 0.5, 89) + 0.18, 0, 1))
    stone *= (0.74 + 0.55 * pick)[:, None]
    stone *= (1 - 0.45 * np.clip((0.1 - gap) / 0.06, 0, 1))[:, None]
    char = np.clip((cover - pick) / 0.08 + 0.5, 0, 1) * (wing < 0.5)
    colour = mix(was * 0.92, mix(was * 0.45, stone, 0.82), char)

    # The membranes scorch from their bright outer parts.
    light = was @ (0.3, 0.6, 0.1)
    burnt = np.clip((0.8 * np.clip((light - 0.22) / 0.3, 0, 1) - pick) / 0.08 + 0.5, 0, 1) * (wing >= 0.5)
    colour = mix(colour, stone * 0.55, burnt)

    seam = np.clip((0.062 - gap) / 0.04, 0, 1)
    patchy = noise(p, 0.7, 101)
    hot = seam * np.maximum(char, burnt) * np.clip((patchy - 0.22) * 3, 0, 1)
    # Cracks opening ahead of the crust.
    ahead = np.clip((0.055 - gap) / 0.035, 0, 1) * np.clip((patchy - 0.4) * 4, 0, 1)
    hot = np.maximum(hot, ahead * np.clip((cover - 0.12) / 0.3, 0, 1) * (wing < 0.5))
    fire = grad([(0.0, "7a1404"), (0.55, "d83a08"), (1.0, "ff9420")], hot)
    colour = mix(colour, fire, hot)
    glow = np.maximum(shine * np.where(np.maximum(char, burnt) > 0.5, 0.2, 1.15)[:, None], fire * hot[:, None])

    eyes = (face >= len(base.p) - dragon.EYEBALL) | ((bone("head", "jaw") > 0.5) & (was.max(1) < 0.14))
    colour[eyes], glow[eyes] = was[eyes], shine[eyes]
    pictures = []
    for values in (colour, glow):
        sheet = np.zeros((size, size, 4))
        sheet[used, :3] = values
        bleed(sheet, used.copy())
        pictures.append(sheet)
    base.colour = encode(pictures[0], True)
    base.glow = encode(pictures[1], False)
    base.normal = None


def viem_long_p2():
    """Wave 30, second phase: raging on the wing, its hide half burnt to the third phase's crust,
    the first slabs of it rising along its back. All of the first phase's clips."""
    base = Base("rock_dragon")
    heated(base)
    rig = boss_rig.wyrm(base)
    parts = dragon.Parts(base.p)
    wings = [i for i, name in enumerate(rig.names) if name.startswith("wing")]
    body = dragon.Parts(base.p[rig.skin[..., wings].sum(-1).mean(1) < 0.3])
    hips, spine, chest = rig.at("hips"), rig.at("spine"), rig.at("chest")
    for at, size in ((chest, 0.27), (spine, 0.3), (hips, 0.2)):
        for x in (-0.14, 0.14):
            hit = body.cast((at[0] + x, 6, at[2] + x * 0.6), (0, -1, 0))
            if hit is not None:
                parts.blade(hit, (x, 1, -0.2), (0, 0, 1), size * 0.8, size * 0.56, size * 0.24, "crust_hot", sink=0.06)
    rig.take(parts)
    write("viem_long_p2", base, parts.faces, rig, units=to_dragon, sealed=False)


def ballista_bolt(parts, hit, way, through=False):
    """One of the dwarves' last bolts, stuck where it struck; `through` a wing, it shows its head
    on the far side."""
    way = unit(way)
    deep = 0.45 if through else 0.12
    sweep(parts, [hit - way * deep, hit + way * 1.05], 0.056, 7, "shaft")
    sweep(parts, [hit + way * 0.04, hit + way * 0.15], 0.07, 7, "iron")
    if through:
        sweep(parts, [hit - way * deep, hit - way * (deep + 0.3)], [0.12, 0.0], 4, "steel")
    ring(parts, hit + way * 0.015, way, 0.09, 0.045, "wound", 10, 5)
    s, t, _ = frame(way)
    for side in (s, -s * 0.5 + t * 0.87, -s * 0.5 - t * 0.87):
        extrude(parts, [(0.0, 0.0), (-0.32, 0.0), (-0.39, 0.19), (-0.11, 0.17)], hit + way * 1.05, way, side,
                0.02, "fletch")


# As build_inferno_monsters.py's rock_dragon: metres to the model, and where it is centred.
DRAGON_SCALE = 4.1 / 316.0
DRAGON_CENTRE = np.array((0.0, 0.0, 36.0))


def to_dragon(points):
    """Metres of the finished model to the units its skeleton and clips are in."""
    return np.asarray(points, float) / DRAGON_SCALE + DRAGON_CENTRE


def sealed_stance():
    """How each bone has moved, in metres, from the dragon's rest to the first form's stance."""
    g = Glb(os.path.join(MODELS, "rock_dragon.glb"))
    g.use_trs()
    for node in g.g["nodes"]:
        if node.get("name") == "Fit":  # work in the units the clips are written in
            node["scale"], node["translation"] = [1.0] * 3, [0.0] * 3
    puppet = dragon_anims.Puppet(g, Legs(g))
    rest, seen = g.worlds(g.pose()), g.worlds(puppet(dragon_anims.idle("shut")(0.0)))
    to_model = np.diag([1 / DRAGON_SCALE] * 3 + [1.0])
    to_model[:3, 3] = DRAGON_CENTRE
    back = np.linalg.inv(to_model)
    return {node.get("name"): back @ seen[i] @ np.linalg.inv(rest[i]) @ to_model
            for i, node in enumerate(g.g["nodes"]) if "name" in node}


def blended(shares, moves):
    """Each corner's own move: shares (... x bones) of the bones' matrices."""
    return np.einsum("...b,bij->...ij", shares, moves)


def moved(points, matrices):
    return np.einsum("...ij,...j->...i", matrices[..., :3, :3], points) + matrices[..., :3, 3]


def viem_long():
    """Wave 30, third phase (shot down): crusted over and its wings held shut, the dwarves' last
    bolts here and there in it."""
    base = Base("rock_dragon")
    cooled(base)
    rig = boss_rig.wyrm(base)
    moves = sealed_stance()
    moves = np.array([moves.get(name, np.eye(4)) for name in rig.names])
    # Everything is fitted to the dragon as it is seen, then taken back to its rest to be bound.
    seen = moved(base.p, blended(rig.skin, moves))
    rig.leads = [(seen, rig.skin)]
    parts = dragon.Parts(seen)
    wings = [i for i, name in enumerate(rig.names) if name.startswith("wing")]
    body = dragon.Parts(seen[rig.skin[..., wings].sum(-1).mean(1) < 0.3])

    def joint(name):
        return moved(rig.at(name), moves[rig.names.index(name)])

    # Far apart: breast, shoulder, haunch and through a wing. Each is aimed at a point and stops at
    # the first skin on the way there.
    shoulder, elbow, wrist = (joint(n) for n in ("wingarm_L", "wingfore_L", "wingfin1_L"))
    through_wing = (shoulder + elbow + wrist) / 3
    for aim, way, through in ((joint("chest") + (0.18, -0.15, 0.25), (0.4, 0.2, 1.0), False),
                              (joint("arm_R") + (0.0, 0.0, -0.1), (-1.0, 0.45, 0.35), False),
                              (joint("thigh_L") + (0.0, -0.05, 0.0), (1.0, 0.55, -0.35), False),
                              (through_wing, (1.0, 0.35, -0.15), True)):
        hit = parts.cast(np.array(aim) + unit(way) * 6, -unit(way))
        if hit is None:
            raise SystemExit("a bolt aimed at %s meets nothing" % (aim,))
        print("bolt at", hit.round(2))
        ballista_bolt(parts, hit, way, through)
        rig.take(parts, rig.names[int(rig.near(hit[None])[0].argmax())])  # stuck fast in what it struck
    # Slabs of cooled rock heaped along the shut wings' bones, and over its back.
    for side in ("L", "R"):
        shoulder, elbow, wrist = (joint(n % side) for n in ("wingarm_%s", "wingfore_%s", "wingfin1_%s"))
        out = 1.0 if side == "L" else -1.0
        for bone, a, b, spots in (("wingarm_", shoulder, elbow, ((0.45, 0.42), (0.85, 0.5))),
                                  ("wingfore_", elbow, wrist, ((0.3, 0.46), (0.6, 0.38), (0.9, 0.3)))):
            for t, size in spots:
                parts.blade(a + (b - a) * t, unit((out * 0.7, 0.65, 0.1)), (0, -0.4, 1), size, size * 0.7,
                            size * 0.26, "crust", sink=0.1)
            rig.take(parts, bone + side)
    hips, spine, chest = joint("hips"), joint("spine"), joint("chest")
    for at, size in ((chest, 0.42), ((chest + spine) / 2, 0.46), (spine, 0.4), ((spine + hips) / 2, 0.34),
                     (hips, 0.3)):
        for x in (-0.14, 0.14):
            hit = body.cast((at[0] + x, 6, at[2] + x * 0.6), (0, -1, 0))
            if hit is not None:
                parts.blade(hit, (x, 1, -0.2), (0, 0, 1), size * 0.8, size * 0.56, size * 0.24, "crust", sink=0.08)
    rig.take(parts)

    shares = np.concatenate(rig.added)
    back = np.linalg.inv(blended(shares, moves))
    faces = [(moved(face[0], back[i]),) + tuple(face[1:]) for i, face in enumerate(parts.faces)]

    def units(points):
        return to_dragon(points)

    write("viem_long", base, faces, rig, units=units)


BOSSES = {"vac_lua": vac_lua, "xich_kiem": xich_kiem, "thiet_quyen": thiet_quyen, "tan_ky": tan_ky,
          "hon_khien": lambda: soldier("hon_khien", True), "hon_kiem": lambda: soldier("hon_kiem", False),
          "hoa_son": hoa_son, "viem_long_p2": viem_long_p2, "viem_long": viem_long}


if __name__ == "__main__":
    for name in sys.argv[1:] or BOSSES:
        BOSSES[name]()

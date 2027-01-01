"""Builds the cave map's own monsters: the ice bat, the ice spider, the three frost slimes, the snow troll
and the stone golem of the three golem bosses. All are made here from plain shapes, so the files can be
shared with the project.

Run:  blender -b --factory-startup -P tools/art/build_cave_monsters.py -- [names] [--shots folder]
Without names it builds them all into contents/assets/characters/cave_monsters. --shots also draws each one,
at rest and through its clips.

Points are given in Godot's space: +X the model's left, +Y up, +Z ahead. The code that plays them asks for the
names of the bones and clips used here (levels/cave/enemies: cave_monster_model, troll_clips, golem_clips,
spider_death), so keep both when changing a shape.
"""
import math
import os
import random
import sys

import bpy
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "../../contents/assets/characters/cave_monsters"))
FPS = 30
TAU = math.pi * 2
# Godot's axes to Blender's.
TO_BLENDER = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
CELL = 8  # pixels a colour is wide in the palette
TALL = 64


def V(*p):
    return Vector(p)


def mix(a, b, t):
    return a + (b - a) * t


def clamp(x, low=0.0, high=1.0):
    return max(low, min(high, x))


def wave(t, length, shift=0.0):
    return math.sin(TAU * (t / length - shift))


def keys(t, *frames):
    """The value at t between (time, value) frames, easing in and out of each. Values are numbers or tuples."""
    if t <= frames[0][0]:
        return frames[0][1]
    for (t0, a), (t1, b) in zip(frames, frames[1:]):
        if t <= t1:
            u = (t - t0) / (t1 - t0)
            u = u * u * (3 - 2 * u)
            return tuple(mix(x, y, u) for x, y in zip(a, b)) if isinstance(a, tuple) else mix(a, b, u)
    return frames[-1][1]


# ---------------------------------------------------------------- shapes
class Model:
    """A mesh in the making. Each colour is a ramp, a column of the palette from dark (0) to light (1)."""

    def __init__(self, name, ramps, glowing=(), seed=5):
        self.name = name
        self.ramps = ramps
        self.columns = list(ramps)
        self.glowing = glowing
        self.rng = random.Random(seed)
        self.bones = []
        self.at, self.shares, self.faces, self.uvs, self.soft = [], [], [], [], []
        self.clips = {}

    def bone(self, name, parent, head, tail):
        self.bones.append((name, parent, Vector(head), Vector(tail)))

    def head(self, name):
        return next(b[2] for b in self.bones if b[0] == name)

    def add(self, points, faces, shares, colour, soft=False):
        """colour(corner, face normal, face middle) -> (ramp, 0..1). shares: a bone, or a dict per point."""
        base = len(self.at)
        points = [Vector(p) for p in points]
        self.at += points
        self.shares += [{shares: 1.0}] * len(points) if isinstance(shares, str) else list(shares)
        for face in faces:
            corners = [points[i] for i in face]
            normal = (corners[1] - corners[0]).cross(corners[-1] - corners[0])
            normal = normal.normalized() if normal.length > 1e-12 else V(0, 1, 0)
            middle = sum(corners, V(0, 0, 0)) / len(corners)
            self.faces.append([base + i for i in face])
            self.soft.append(soft)
            row = []
            for corner in corners:
                ramp, v = colour(corner, normal, middle)
                row.append(((self.columns.index(ramp) + 0.5) / len(self.columns), 0.02 + 0.96 * clamp(v)))
            self.uvs.append(row)

    # --- hard pieces, each on one bone ---
    def spike(self, bone, base, tip, radius, ramp, low=0.1, high=1.0, sides=4, flat=1.0, across=None):
        """A cone, darker at the root. flat thins it along `across`."""
        base, tip = Vector(base), Vector(tip)
        way = (tip - base).normalized()
        side = Vector(across) if across else (V(0, 0, 1) if abs(way.z) < 0.8 else V(1, 0, 0))
        side = (side - way * side.dot(way)).normalized()
        other = way.cross(side)
        ring = [base + (side * math.cos(TAU * i / sides) * flat + other * math.sin(TAU * i / sides)) * radius
                for i in range(sides)]
        points = ring + [tip, base - way * radius * 0.35]
        faces = [(i, (i + 1) % sides, sides) for i in range(sides)]
        faces += [((i + 1) % sides, i, sides + 1) for i in range(sides)]
        self.add(points, faces, bone,
                 lambda p, n, m: (ramp, mix(low, high, clamp((p - base).dot(way) / (tip - base).length))))

    def crystal(self, bone, base, way, length, radius, ramp="ice", sides=5, low=0.15):
        """A gem: a waist a third of the way up, a pointed top cut a little off centre."""
        base, way = Vector(base), Vector(way).normalized()
        side = way.cross(V(0.31, 0.2, 0.93)).normalized()
        other = way.cross(side)
        turn = self.rng.random() * TAU
        rings = []
        for along, wide in ((-0.12, 0.7), (0.34, 1.0), (0.66, 0.74)):
            rings.append([base + way * length * along + (side * math.cos(turn + TAU * i / sides)
                          + other * math.sin(turn + TAU * i / sides)) * radius * wide for i in range(sides)])
        tip = base + way * length + side * radius * 0.2
        points = rings[0] + rings[1] + rings[2] + [tip]
        faces = []
        for r in range(2):
            for i in range(sides):
                j = (i + 1) % sides
                faces.append((r * sides + i, r * sides + j, (r + 1) * sides + j, (r + 1) * sides + i))
        faces += [(2 * sides + i, 2 * sides + (i + 1) % sides, 3 * sides) for i in range(sides)]
        shade = {}

        def colour(p, n, m):
            key = tuple(round(x, 4) for x in m)
            if key not in shade:
                shade[key] = self.rng.uniform(-0.14, 0.14)
            return ramp, mix(low, 0.95, clamp((p - base).dot(way) / length)) + shade[key]
        self.add(points, faces, bone, colour)

    def rock(self, bone, centre, size, ramp="rock", along=None, up=None, count=16, rough=0.13, light=0.5, spread=0.3):
        """A cut boulder: the hull of points thrown about an ellipsoid. along: where its own Y points."""
        centre = Vector(centre)
        y = Vector(along).normalized() if along else V(0, 1, 0)
        z = Vector(up) if up else V(0, 0, 1)
        z = (z - y * z.dot(y))
        z = z.normalized() if z.length > 1e-3 else V(1, 0, 0)
        x = y.cross(z)
        points = []
        golden = math.pi * (3 - math.sqrt(5))
        turn = self.rng.random() * TAU
        for i in range(count):
            h = 1 - 2 * (i + 0.5) / count
            r = math.sqrt(1 - h * h)
            a = golden * i + turn
            # Pushed out towards a box, so it reads as cut stone and not as a ball.
            d = V(r * math.cos(a), h, r * math.sin(a))
            d *= (1 / max(abs(d.x), abs(d.y), abs(d.z))) ** 0.5
            d *= self.rng.uniform(1 - rough, 1 + rough)
            points.append(centre + x * d.x * size[0] + y * d.y * size[1] + z * d.z * size[2])
        self.hull(bone, points, ramp, light, spread)

    def block(self, bone, centre, size, ramp="rock", turn=(0, 0, 0), taper=(1.0, 1.0), cut=0.62, rough=0.07, light=0.45, spread=0.3):
        """A slab with its corners knocked off. taper: how wide its top is against its foot, along x and z."""
        turn = Euler([math.radians(a) for a in turn]).to_matrix()
        points = []
        for x in (-1, 1):
            for y in (-1, 1):
                for z in (-1, 1):
                    wide = [mix(1.0, k, (y + 1) / 2) for k in taper]
                    c = cut + self.rng.uniform(-0.12, 0.12)
                    for corner in ((1, c, c), (c, 1, c), (c, c, 1)):
                        d = [a * b * self.rng.uniform(1 - rough, 1 + rough) for a, b in zip((x, y, z), corner)]
                        points.append(Vector(centre) + turn @ V(d[0] * size[0] * wide[0], d[1] * size[1], d[2] * size[2] * wide[1]))
        self.hull(bone, points, ramp, light, spread)

    def hull(self, bone, points, ramp, light=0.5, spread=0.3):
        bm = bmesh.new()
        for p in points:
            bm.verts.new(p)
        out = bmesh.ops.convex_hull(bm, input=bm.verts[:])
        loose = [v for v in bm.verts if not v.link_faces]
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(9), verts=bm.verts[:], edges=bm.edges[:])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.verts.index_update()
        shade = {}

        def colour(p, n, m):
            key = tuple(round(x, 4) for x in m)
            if key not in shade:
                shade[key] = self.rng.uniform(-0.12, 0.12)
            return ramp, light + spread * n.y + 0.08 * n.z + shade[key]
        self.add([v.co.copy() for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces], bone, colour)
        bm.free()

    def eye(self, bone, at, size, tilt, facing, ramp="eye", socket="dark"):
        """A slanted diamond of light in a dark rim."""
        at, facing = Vector(at), Vector(facing).normalized()
        side = V(0, 1, 0).cross(facing).normalized()
        up = facing.cross(side)
        c, s = math.cos(math.radians(tilt)), math.sin(math.radians(tilt))
        a, b = side * c + up * s, up * c - side * s
        for grow, out, colour in ((1.38, 0.0, socket), (1.0, 0.02, ramp)):
            w, h = size[0] * grow, size[1] * grow
            ring = [at + a * w * x + b * h * y for x, y in ((1, 0), (0.45, 0.8), (-0.45, 0.75), (-1, 0), (-0.4, -0.85), (0.45, -0.8))]
            points = [p - facing * 0.02 for p in ring] + [at + facing * (0.012 + out + size[1] * 0.25)]
            self.add(points, [(i, (i + 1) % 6, 6) for i in range(6)], bone, lambda p, n, m, k=colour: (k, 0.7))

    def sheet(self, points, faces, shares, colour):
        self.add(points, faces, shares, colour, soft=False)


class Flesh:
    """Balls and rods melted into one skin. A corner follows the bones of the shapes it lies nearest to."""

    def __init__(self, model):
        self.model = model
        self.balls = []  # bone, centre, radii, turn

    def ball(self, bone, at, size, turn=(0, 0, 0)):
        size = (size,) * 3 if isinstance(size, (int, float)) else size
        self.balls.append((bone, Vector(at), Vector(size), Euler([math.radians(a) for a in turn]).to_matrix()))

    def rod(self, bone, a, b, ra, rb):
        a, b = Vector(a), Vector(b)
        steps = max(2, int((b - a).length / (min(ra, rb) * 0.5)))
        for i in range(steps + 1):
            self.ball(bone, a.lerp(b, i / steps), mix(ra, rb, i / steps))

    def away(self, points):
        """Distance of each point to each bone's shapes."""
        names = sorted({b[0] for b in self.balls})
        out = np.full((len(points), len(names)), 1e9)
        for bone, at, size, turn in self.balls:
            local = (points - np.array(at)) @ np.array(turn) / np.array(size)
            far = (np.linalg.norm(local, axis=1) - 1) * min(size)
            k = names.index(bone)
            out[:, k] = np.minimum(out[:, k], far)
        return names, out

    def melt(self, tris, voxel, blend, colour, smooth=4, wrinkle=None):
        bm = bmesh.new()
        for _, at, size, turn in self.balls:
            m = Matrix.Translation(at) @ turn.to_4x4() @ Matrix.Diagonal((*size, 1.0))
            bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0, matrix=m)
        mesh = bpy.data.meshes.new("flesh")
        bm.to_mesh(mesh)
        bm.free()
        ob = bpy.data.objects.new("flesh", mesh)
        bpy.context.collection.objects.link(ob)
        m = ob.modifiers.new("r", "REMESH")
        m.mode, m.voxel_size = "VOXEL", voxel
        m = ob.modifiers.new("s", "SMOOTH")
        m.factor, m.iterations = 0.5, smooth
        bake(ob)
        if wrinkle:
            for v in ob.data.vertices:
                v.co += v.normal * wrinkle(v.co)
        m = ob.modifiers.new("d", "DECIMATE")
        m.ratio = min(1.0, tris / max(1, len(ob.data.polygons) * 2))
        bake(ob)
        points = np.array([v.co[:] for v in ob.data.vertices])
        names, far = self.away(points)
        near = np.exp(-(far - far.min(1, keepdims=True)) / blend)
        near[near < 0.06] = 0
        shares = [{names[k]: float(w) for k, w in enumerate(row) if w > 0} for row in near]
        self.model.add(points.tolist(), [list(p.vertices) for p in ob.data.polygons], shares, colour, soft=True)
        bpy.data.objects.remove(ob)


def bake(ob):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(ob.evaluated_get(depsgraph))
    ob.modifiers.clear()
    ob.data = mesh


# ---------------------------------------------------------------- out of Blender
def srgb(code):
    return [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]


def picture(model, glow):
    """The palette, or what of it gives light."""
    wide = CELL * len(model.columns)
    pixels = np.zeros((TALL, wide, 4), np.float32)
    pixels[..., 3] = 1
    at = np.linspace(0, 1, TALL)
    for i, name in enumerate(model.columns):
        if glow and name not in model.glowing:
            continue
        stops = model.ramps[name]
        colours = np.array([srgb(c) for c in stops])
        column = np.stack([np.interp(at, np.linspace(0, 1, len(stops)), colours[:, k]) for k in range(3)], 1)
        if not glow and name in model.glowing:
            column = column * 0.3  # the light comes on top of this, and would wash out to white
        pixels[:, i * CELL:(i + 1) * CELL, :3] = column[:, None]
    image = bpy.data.images.new("glow" if glow else "palette", wide, TALL)
    image.pixels.foreach_set(pixels.ravel())
    image.pack()
    return image


def assemble(model):
    mesh = bpy.data.meshes.new(model.name)
    mesh.from_pydata([TO_BLENDER @ p for p in model.at], [], model.faces)
    layer = mesh.uv_layers.new(name="UVMap")
    corner = 0
    for face, row in zip(model.faces, model.uvs):
        for uv in row:
            layer.data[corner].uv = uv
            corner += 1
    mesh.polygons.foreach_set("use_smooth", model.soft)
    mesh.set_sharp_from_angle(angle=math.radians(38))
    # set_sharp_from_angle also smooths every face.
    mesh.polygons.foreach_set("use_smooth", model.soft)
    ob = bpy.data.objects.new(model.name, mesh)
    bpy.context.collection.objects.link(ob)

    material = bpy.data.materials.new(model.name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Roughness"].default_value = 1.0
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = picture(model, False)
    links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    if model.glowing:
        light = nodes.new("ShaderNodeTexImage")
        light.image = picture(model, True)
        links.new(light.outputs["Color"], shader.inputs["Emission Color"])
        shader.inputs["Emission Strength"].default_value = 1.0
    mesh.materials.append(material)

    armature = bpy.data.armatures.new("Skeleton")
    rig = bpy.data.objects.new("Rig", armature)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head, tail in model.bones:
        bone = armature.edit_bones.new(name)
        bone.head, bone.tail = TO_BLENDER @ head, TO_BLENDER @ tail
        if parent:
            bone.parent = armature.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    for name, *_ in model.bones:
        ob.vertex_groups.new(name=name)
    for i, shares in enumerate(model.shares):
        total = sum(shares.values())
        for name, share in sorted(shares.items(), key=lambda s: -s[1])[:4]:
            ob.vertex_groups[name].add([i], share / total, "REPLACE")
    ob.parent = rig
    ob.modifiers.new("rig", "ARMATURE").object = rig
    return ob, rig


def animate(model, rig):
    """Keys every clip on every frame. A clip gives, for a time, bone -> {turn, move, scale} about the model's axes."""
    rig.animation_data_create()
    rests = {b.name: b.matrix_local.to_3x3() for b in rig.data.bones}
    for name, (length, pose) in model.clips.items():
        action = bpy.data.actions.new(name)
        rig.animation_data.action = action
        for frame in range(round(length * FPS) + 1):
            posed = pose(frame / FPS)
            for bone in rig.pose.bones:
                how = posed.get(bone.name, {})
                rest = rests[bone.name]
                x, y, z = [math.radians(a) for a in how.get("turn", (0, 0, 0))]
                # Godot's order: about Z, then X, then Y.
                turn = Matrix.Rotation(y, 3, "Y") @ Matrix.Rotation(x, 3, "X") @ Matrix.Rotation(z, 3, "Z")
                if "about" in how:
                    axis, angle = how["about"]
                    turn = turn @ Matrix.Rotation(math.radians(angle), 3, Vector(axis))
                turn = TO_BLENDER @ turn @ TO_BLENDER.transposed()
                bone.rotation_mode = "QUATERNION"
                bone.rotation_quaternion = (rest.transposed() @ turn @ rest).to_quaternion()
                bone.location = rest.transposed() @ (TO_BLENDER @ Vector(how.get("move", (0, 0, 0))))
                bone.scale = how.get("scale", (1, 1, 1))
                for path in ("rotation_quaternion", "location", "scale"):
                    bone.keyframe_insert(path, frame=frame)
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        strip = track.strips.new(name, 0, action)
        strip.name = name
        if hasattr(strip, "action_slot") and strip.action_slot is None:
            strip.action_slot = action.slots[0]
        track.mute = True
        rig.animation_data.action = None
    for bone in rig.pose.bones:
        bone.matrix_basis = Matrix()


def export(model, ob, rig):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, model.name + ".glb")
    for track in rig.animation_data.nla_tracks if rig.animation_data else []:
        track.mute = False
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", export_yup=True, export_apply=False, export_animations=bool(model.clips),
        export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_optimize_animation_size=True,
        export_skins=True, export_def_bones=False, export_rest_position_armature=True, export_tangents=False)
    ob.data.calc_loop_triangles()
    tall = max(p.y for p in model.at) - min(p.y for p in model.at)
    print("BUILT %s: %d triangles, %d bones, %.2f tall, %d KB, clips %s" % (
        model.name, len(ob.data.loop_triangles), len(model.bones), tall, os.path.getsize(path) // 1024,
        " ".join("%s=%.2f" % (n, c[0]) for n, c in model.clips.items())))


# ---------------------------------------------------------------- the ice bat
def ice_bat():
    m = Model("Ice_Bat", {
        "hide": ["0d1a3a", "1d3a6b", "3f78a8", "8fd0e6"],
        "fur": ["4f86ad", "a9d6ea", "f4fcff"],
        "wing": ["123055", "1f6a94", "46bcd6", "b8f3f7"],
        "ice": ["2b86b8", "74d3ee", "f2ffff"],
        "dark": ["070c1c", "131d38"],
        "eye": ["ff5208", "ff8a18", "ffb83c"],
        "bone": ["b9d3df", "ffffff"],
    }, glowing=("eye",), seed=3)
    m.bone("Root", None, (0, 0, 0), (0, 0.15, 0))
    m.bone("Body", "Root", (0, 0.3, 0), (0, 0.45, 0))
    m.bone("Head", "Body", (0, 0.42, 0.05), (0, 0.6, 0.05))
    for s, side in ((1, ".L"), (-1, ".R")):
        m.bone("Ear" + side, "Head", (s * 0.1, 0.58, 0.02), (s * 0.18, 0.74, 0.0))
        m.bone("WingA" + side, "Body", (s * 0.13, 0.4, -0.03), (s * 0.5, 0.56, -0.05))
        m.bone("WingB" + side, "WingA" + side, (s * 0.5, 0.56, -0.05), (s * 0.9, 0.5, -0.05))
        m.bone("Foot" + side, "Body", (s * 0.07, 0.17, 0.02), (s * 0.07, 0.03, 0.03))
    f = Flesh(m)
    f.ball("Body", (0, 0.31, 0), (0.165, 0.18, 0.15))
    f.ball("Head", (0, 0.49, 0.06), (0.185, 0.155, 0.165))
    f.ball("Head", (0, 0.445, 0.19), (0.085, 0.06, 0.06))
    for s, side in ((1, ".L"), (-1, ".R")):
        f.ball("Head", (s * 0.09, 0.45, 0.14), (0.075, 0.07, 0.07))
        f.ball("Body", (s * 0.1, 0.38, -0.02), (0.08, 0.08, 0.08))
        f.rod("Foot" + side, (s * 0.07, 0.18, 0.02), (s * 0.075, 0.07, 0.03), 0.04, 0.026)
    f.melt(620, 0.014, 0.03, lambda p, n, c: ("hide", 0.12 + 0.95 * p.y + 0.18 * n.y))
    # The ruff: two rows of white tufts round the neck, longest in front.
    for row, (y, r, long) in enumerate(((0.40, 0.155, 0.13), (0.345, 0.16, 0.12))):
        for i in range(11):
            a = TAU * (i + 0.5 * row) / 11
            d = V(math.sin(a), 0, math.cos(a))
            base = V(0, y, 0.02) + d * r * (1.0 if d.z > 0 else 0.92)
            size = long * (1.25 if d.z > 0.4 else 0.85)
            m.spike("Body", base, base + d * size * 0.55 + V(0, -size, 0), 0.042, "fur", 0.1, 1.0, flat=0.55, across=d)
    # Face: a heavy brow of ice, eyes under it, fangs, a dark nose.
    for s, side in ((1, ".L"), (-1, ".R")):
        m.eye("Head", (s * 0.085, 0.52, 0.205), (0.052, 0.03), s * 24, (s * 0.35, 0.05, 1))
        m.hull("Head", [V(s * x, y, z) for x, y, z in ((0.01, 0.535, 0.225), (0.02, 0.575, 0.2), (0.17, 0.625, 0.13),
                (0.19, 0.6, 0.125), (0.02, 0.56, 0.25), (0.15, 0.585, 0.185), (0.16, 0.62, 0.17))], "ice", 0.55, 0.3)
        m.spike("Head", (s * 0.045, 0.415, 0.222), (s * 0.04, 0.325, 0.235), 0.02, "bone", 0.4, 1.0)
        # Ears: a hide shell with a pale hollow, and a sliver of ice behind.
        root, tip = V(s * 0.1, 0.57, 0.02), V(s * 0.2, 0.8, -0.02)
        m.spike("Ear" + side, root, tip, 0.075, "hide", 0.35, 0.95, sides=5, flat=0.45, across=(0, 0, 1))
        m.spike("Ear" + side, root + V(s * 0.006, 0.01, 0.03), tip + V(s * -0.02, -0.06, 0.012), 0.045, "wing", 0.55, 1.0,
                sides=4, flat=0.3, across=(0, 0, 1))
        m.crystal("Ear" + side, root + V(s * 0.05, 0.02, -0.03), (s * 0.75, 0.7, -0.2), 0.13, 0.028, sides=4)
        for k in (-1, 0, 1):
            toe = V(s * 0.075, 0.06, 0.035)
            m.spike("Foot" + side, toe, toe + V(k * 0.035, -0.06, 0.045 - abs(k) * 0.012), 0.016, "bone", 0.3, 1.0)
    m.hull("Head", [V(x, y, z) for x, y, z in ((-0.03, 0.475, 0.235), (0.03, 0.475, 0.235), (0, 0.445, 0.255), (0, 0.48, 0.262),
            (0, 0.45, 0.22))], "dark", 0.8)
    # Wings: an arm to the wrist, three fingers of ice from there, skin hung between them.
    for s, side in ((1, ".L"), (-1, ".R")):
        a, b = "WingA" + side, "WingB" + side
        shoulder, wrist = V(s * 0.12, 0.4, -0.03), V(s * 0.5, 0.575, -0.05)
        tips = [V(s * 1.0, 0.43, -0.07), V(s * 0.83, 0.14, -0.06), V(s * 0.5, 0.06, -0.05)]
        m.spike(a, shoulder, wrist + (wrist - shoulder) * 0.12, 0.042, "hide", 0.6, 0.95, sides=5)
        for k, tip in enumerate(tips):
            m.spike(b if k < 2 else a, wrist, tip, 0.021, "ice", 0.2, 0.9)
        m.crystal(b, wrist + V(0, 0.01, 0.0), (s * 0.15, 1, 0.1), 0.17, 0.036, sides=5)
        flank = [V(s * 0.12, 0.2, -0.05)]
        edge = [tips[0], tips[0].lerp(tips[1], 0.5).lerp(wrist, 0.24), tips[1], tips[1].lerp(tips[2], 0.5).lerp(wrist, 0.24),
                tips[2], tips[2].lerp(flank[0], 0.5) + V(0, 0.1, 0), flank[0]]
        points = [wrist + V(0, 0, -0.004)] + edge + [shoulder]
        shares = [{a: 0.5, b: 0.5}, {b: 1}, {b: 1}, {b: 1}, {b: 0.6, a: 0.4}, {a: 1}, {a: 0.6, "Body": 0.4}, {"Body": 1}, {"Body": 0.6, a: 0.4}]
        faces = [(0, i, i + 1) for i in range(1, len(points) - 1)]
        if s < 0:
            faces = [face[::-1] for face in faces]

        def skin(p, n, c, wrist=wrist):
            return "wing", 0.95 - 1.35 * min((p - wrist).length, 0.62)
        m.sheet(points, faces, shares, skin)

    def flap(t, length, wide, up=8.0, lag=0.16, bob=0.03, lean=0.0):
        beat, late = wave(t, length), wave(t, length, lag)
        pose = {"Body": {"turn": (lean, 0, 0), "move": (0, -bob * wave(t, length, 0.12), 0)}, "Head": {"turn": (-lean * 0.8 + 3 * late, 0, 0)}}
        for s, side in ((1, ".L"), (-1, ".R")):
            pose["WingA" + side] = {"turn": (0, 0, s * (up + wide * beat))}
            pose["WingB" + side] = {"turn": (0, 0, s * (wide * 0.75 * late - 6))}
            pose["Ear" + side] = {"turn": (4 * late, 0, s * 3 * late)}
            pose["Foot" + side] = {"turn": (18 + 8 * late, 0, 0)}
        return pose

    def joined(pose, more):
        out = {k: dict(v) for k, v in pose.items()}
        for bone, how in more.items():
            own = out.setdefault(bone, {})
            for key in how:
                own[key] = tuple(x + y for x, y in zip(own.get(key, (0, 0, 0)), how[key]))
        return out

    def attack(t):
        lunge = keys(t, (0, 0.0), (0.26, -0.7), (0.45, 1.0), (0.6, 0.85), (0.9, 0.0))
        shut = keys(t, (0, 0.0), (0.26, 0.2), (0.45, 1.0), (0.62, 0.8), (0.9, 0.0))
        more = {"Body": {"turn": (28 * lunge, 0, 0), "move": (0, -0.05 * lunge, 0.2 * lunge)}, "Head": {"turn": (-14 * lunge, 0, 0)}}
        for s, side in ((1, ".L"), (-1, ".R")):
            more["WingA" + side] = {"turn": (0, -s * 55 * shut, s * (30 * (1 - shut) * (1 if lunge < 0 else 0)))}
            more["WingB" + side] = {"turn": (0, -s * 40 * shut, 0)}
            more["Foot" + side] = {"turn": (-50 * max(lunge, 0), 0, 0)}
        return joined(flap(t, 0.45, 22), more)

    def scream(t):
        draw = keys(t, (0, 0.0), (0.5, 1.0), (0.72, 0.0), (1.8, 0.0))
        cry = keys(t, (0, 0.0), (0.5, 0.0), (0.72, 1.0), (1.4, 1.0), (1.8, 0.0))
        shake = cry * 3.5 * math.sin(TAU * t * 14)
        more = {"Body": {"turn": (14 * draw - 24 * cry, 0, 0), "move": (0, -0.05 * draw + 0.05 * cry, 0)},
                "Head": {"turn": (22 * draw - 16 * cry, shake, 0)}}
        for s, side in ((1, ".L"), (-1, ".R")):
            more["WingA" + side] = {"turn": (0, -s * 70 * draw + s * 14 * cry, s * (22 * cry + shake))}
            more["WingB" + side] = {"turn": (0, -s * 55 * draw, s * 12 * cry)}
            more["Ear" + side] = {"turn": (-20 * draw, 0, s * 12 * cry)}
        return joined(flap(t, 0.6, 14 * (1 - cry) + 5), more)

    def hit(t):
        jolt = keys(t, (0, 0.0), (0.09, 1.0), (0.4, 0.0))
        return joined(flap(t, 0.4, 20), {"Body": {"turn": (-32 * jolt, 0, 14 * jolt), "move": (0, 0, -0.12 * jolt)},
                "Head": {"turn": (22 * jolt, 18 * jolt, 0)}})

    def death(t):
        fold = keys(t, (0, 0.0), (0.5, 1.0), (1.2, 1.0))
        fall = keys(t, (0, 0.0), (0.12, -0.05), (0.62, 1.0), (1.2, 1.0))
        pose = {"Body": {"turn": (-78 * fall, 25 * fall, 0), "move": (0, -0.19 * fall, 0)}, "Head": {"turn": (-20 * fall, 20 * fall, 0)}}
        for s, side in ((1, ".L"), (-1, ".R")):
            pose["WingA" + side] = {"turn": (0, -s * 30 * fold, s * (30 - 45 * fold))}
            pose["WingB" + side] = {"turn": (0, -s * 95 * fold, -s * 20 * fold)}
            pose["Foot" + side] = {"turn": (50 * fold, 0, 0)}
        return pose

    m.clips = {
        "Idle": (1.0, lambda t: flap(t, 1.0, 20, lag=0.13)),
        "Hover": (0.6, lambda t: flap(t, 0.6, 32)),
        "Fly": (0.4, lambda t: flap(t, 0.4, 42, bob=0.035, lean=20)),
        "Attack_01": (0.9, attack), "Echo_Scream": (1.8, scream), "Hit": (0.4, hit), "Death": (1.2, death),
    }
    return m


# ---------------------------------------------------------------- the ice spider
def ice_spider():
    m = Model("Ice_Spider", {
        "hide": ["0c1430", "1b2c5c", "31549a", "6fa6d8"],
        "shell": ["17427a", "2f8fc4", "7fe0f0", "eaffff"],
        "leg": ["0b1229", "1a2a57", "3a62a0"],
        "ice": ["2b86b8", "7ad8f0", "f6ffff"],
        "eye": ["ff5208", "ff8a18", "ffb83c"],
        "dark": ["05080f", "0e1730"],
        "fur": ["86b9d8", "dcf3fb", "ffffff"],
    }, glowing=("eye",), seed=11)
    m.bone("Root", None, (0, 0, 0), (0, 0.2, 0))
    m.bone("Body", "Root", (0, 0.4, 0.08), (0, 0.6, 0.08))
    m.bone("Abdomen", "Body", (0, 0.43, -0.12), (0, 0.5, -0.5))
    m.bone("Head", "Body", (0, 0.39, 0.28), (0, 0.39, 0.45))
    for s, side in ((1, ".L"), (-1, ".R")):
        m.bone("Fang" + side, "Head", (s * 0.07, 0.35, 0.46), (s * 0.05, 0.18, 0.52))
    f = Flesh(m)
    f.ball("Body", (0, 0.41, 0.12), (0.2, 0.14, 0.23))
    f.ball("Head", (0, 0.4, 0.35), (0.165, 0.13, 0.15))
    f.ball("Abdomen", (0, 0.5, -0.38), (0.29, 0.25, 0.33))
    f.ball("Abdomen", (0, 0.47, -0.68), (0.13, 0.12, 0.12))
    legs = []
    for s, side in ((1, ".L"), (-1, ".R")):
        for i, (z, yaw, long) in enumerate(((0.27, 38, 1.0), (0.17, 74, 0.94), (0.07, 106, 0.96), (-0.02, 140, 1.08))):
            out = V(s * math.sin(math.radians(yaw)), 0, math.cos(math.radians(yaw)))
            hip = V(s * 0.13, 0.41, z) + out * 0.03
            knee = V(s * 0.13, 0, z) + out * 0.42 * long + V(0, 0.72, 0)
            foot = V(s * 0.13, 0, z) + out * 0.84 * long
            leg, shin = "Leg%d%s" % (i + 1, side), "Tibia%d%s" % (i + 1, side)
            m.bone(leg, "Body", hip, knee)
            m.bone(shin, leg, knee, foot)
            legs.append((leg, shin, s, i, out, hip, knee, foot))
            f.ball("Body", hip, 0.062)

    def hide(p, n, c):
        if p.z < -0.14 and c.z < -0.12:
            return "shell", 0.15 + 0.95 * (p.y - 0.25) + 0.12 * n.y
        return "hide", 0.1 + 1.0 * (p.y - 0.24) + 0.25 * n.y
    f.melt(640, 0.018, 0.035, hide)
    for leg, shin, s, i, out, hip, knee, foot in legs:
        side = out.cross(V(0, 1, 0))
        m.spike(leg, hip - (knee - hip) * 0.05, knee + (knee - hip) * 0.1, 0.066, "leg", 0.15, 1.0, sides=5, flat=0.8, across=side)
        # The thick end of a spike is at its root, so the thigh gets a second one the other way.
        m.spike(leg, knee, hip.lerp(knee, 0.15), 0.066, "leg", 0.95, 0.35, sides=5, flat=0.8, across=side)
        m.spike(shin, knee + (knee - foot) * 0.03, foot, 0.058, "leg", 1.0, 0.0, sides=5, flat=0.7, across=side)
        m.spike(shin, knee.lerp(foot, 0.52), foot + V(0, 0.0, 0), 0.046, "ice", 0.1, 1.0, sides=4, flat=0.8, across=side)
        # A cuff of frost and shards at the knee.
        m.crystal(leg, knee + V(0, 0.0, 0), out * 0.35 + V(0, 1, 0), 0.2, 0.046, sides=5)
        m.crystal(leg, hip.lerp(knee, 0.75), out * -0.1 + V(0, 1, 0) + side * 0.35, 0.13, 0.034, sides=4)
        ring = knee.lerp(foot, 0.13)
        m.rock(shin, ring, (0.07, 0.035, 0.066), "fur", along=(foot - knee), count=11, light=0.65)
    # The back: a crown of ice round a big stone.
    for x, z, lean, long, thick in ((0, -0.36, 0.0, 0.3, 0.085), (0.13, -0.3, 0.45, 0.22, 0.06), (-0.13, -0.3, -0.45, 0.22, 0.06),
            (0.15, -0.5, 0.6, 0.2, 0.055), (-0.15, -0.5, -0.6, 0.2, 0.055), (0, -0.6, 0.0, 0.2, 0.055), (0.22, -0.4, 1.1, 0.14, 0.045),
            (-0.22, -0.4, -1.1, 0.14, 0.045)):
        top = 0.5 + 0.25 * math.sqrt(max(0.05, 1 - (x / 0.29) ** 2 - ((z + 0.38) / 0.33) ** 2))
        m.crystal("Abdomen", (x, top - 0.03, z), (lean, 1, (z + 0.36) * 1.6 - 0.12), long, thick)
    # Tufts of rime where the body meets the abdomen, and spinnerets.
    for i in range(9):
        a = math.radians(-100 + 25 * i)
        d = V(math.sin(a), math.cos(a), 0)
        base = V(d.x * 0.17, 0.43 + d.y * 0.115, -0.09)
        m.spike("Body", base, base + d * 0.075 + V(0, 0, -0.13), 0.04, "fur", 0.0, 1.0, flat=0.55, across=d)
    for s in (1, -1):
        m.spike("Abdomen", (s * 0.045, 0.45, -0.75), (s * 0.07, 0.42, -0.88), 0.035, "hide", 0.6, 0.1)
    # Eight eyes and the fangs.
    for x, y, z, size in ((0.06, 0.44, 0.478, 0.042), (0.128, 0.445, 0.43, 0.029), (0.04, 0.5, 0.443, 0.022), (0.1, 0.505, 0.4, 0.019)):
        for s in (1, -1):
            m.eye("Head", (s * x, y, z), (size, size * 0.95), 0, (s * x * 4, 0.35 + (y - 0.44) * 6, 1))
    for s, side in ((1, ".L"), (-1, ".R")):
        m.rock("Fang" + side, (s * 0.07, 0.34, 0.475), (0.05, 0.06, 0.05), "hide", count=12, light=0.75)
        m.spike("Fang" + side, (s * 0.07, 0.32, 0.49), (s * 0.035, 0.17, 0.53), 0.036, "ice", 0.05, 1.0, sides=5)

    lift_axis = {leg: tuple(out.cross(V(0, 1, 0))) for leg, _, _, _, out, *_ in legs}

    def stand(t, breath=1.0):
        up = breath * 0.014 * wave(t, 2.0)
        pose = {"Body": {"move": (0, up, 0)}, "Abdomen": {"turn": (3 * breath * wave(t, 2.0, 0.15), 0, 0)}}
        for leg, shin, *_ in legs:
            # The feet stay where they are while the body breathes.
            pose[leg] = {"about": (lift_axis[leg], -up * 95)}
            pose[shin] = {"about": (lift_axis[leg], up * 40)}
        for s, side in ((1, ".L"), (-1, ".R")):
            pose["Fang" + side] = {"turn": (7 * wave(t, 1.0, 0.1 * s), 0, 0)}
        return pose

    def pace(t, length, stride, high):
        pose = {"Body": {"move": (0, 0.016 * wave(t, length / 2), 0), "turn": (0, 3 * wave(t, length), 2.5 * wave(t, length, 0.1))},
                "Abdomen": {"turn": (3 * wave(t, length / 2, 0.2), -6 * wave(t, length, 0.1), 0)}}
        for leg, shin, s, i, out, *_ in legs:
            p = (t / length + (0.5 if (i + (s > 0)) % 2 else 0.0) + i * 0.04) % 1.0
            if p < 0.55:  # down, going back
                swing, lift = 1 - 2 * p / 0.55, 0.0
            else:
                u = (p - 0.55) / 0.45
                swing, lift = -math.cos(math.pi * u), math.sin(math.pi * u)
            pose[leg] = {"turn": (0, -s * stride * swing, 0), "about": (lift_axis[leg], high * lift)}
            pose[shin] = {"about": (lift_axis[leg], -high * 0.7 * lift)}
        return pose

    def reared(pose, back, ahead, raised, spread=0.0, fangs=0.0):
        """Tips the body and lifts the two front pairs of legs; the back pairs give way so they stay on the floor."""
        body = pose.setdefault("Body", {})
        body["turn"] = tuple(x + y for x, y in zip(body.get("turn", (0, 0, 0)), (-back, 0, 0)))
        body["move"] = tuple(x + y for x, y in zip(body.get("move", (0, 0, 0)), ahead))
        for leg, shin, s, i, *_ in legs:
            if i == 0:
                pose[leg] = {"turn": (0, s * spread, 0), "about": (lift_axis[leg], raised)}
                pose[shin] = {"about": (lift_axis[leg], raised * 0.55)}
            else:
                axis = Vector(lift_axis[leg])
                pose[leg] = {"turn": (back * 0.9, 0, 0), "about": (tuple(axis), -ahead[1] * 80)}
        for s, side in ((1, ".L"), (-1, ".R")):
            pose["Fang" + side] = {"turn": (-fangs, s * fangs * 0.5, 0)}
        return pose

    def attack(t):
        back = keys(t, (0, 0.0), (0.26, 20.0), (0.45, -13.0), (0.6, -10.0), (0.95, 0.0))
        z = keys(t, (0, 0.0), (0.26, -0.14), (0.45, 0.26), (0.6, 0.2), (0.95, 0.0))
        raised = keys(t, (0, 0.0), (0.26, 48.0), (0.45, -16.0), (0.6, -12.0), (0.95, 0.0))
        fangs = keys(t, (0, 0.0), (0.3, 42.0), (0.46, -22.0), (0.95, 0.0))
        return reared(stand(t, 0.0), back, (0, 0.02 * raised / 48, z), raised, 6, fangs)

    def spit(t):
        back = keys(t, (0, 0.0), (0.7, -14.0), (0.95, 18.0), (1.2, 12.0), (1.6, 0.0))
        curl = keys(t, (0, 0.0), (0.7, 34.0), (0.95, 58.0), (1.2, 40.0), (1.6, 0.0))
        fangs = keys(t, (0, 0.0), (0.7, -12.0), (0.95, 48.0), (1.2, 30.0), (1.6, 0.0))
        shake = keys(t, (0.0, 0.0), (0.4, 1.0), (0.85, 1.0), (1.0, 0.0)) * math.sin(TAU * t * 11)
        pose = reared(stand(t, 0.0), back, (0, 0.05, -0.05 + back * 0.004), max(0.0, back) * 1.6, 8, fangs)
        pose["Abdomen"] = {"turn": (curl, 5 * shake, 0)}
        return pose

    def hit(t):
        jolt = keys(t, (0, 0.0), (0.09, 1.0), (0.4, 0.0))
        return reared(stand(t, 0.0), 13 * jolt, (0.04 * jolt, 0.03 * jolt, -0.14 * jolt), 24 * jolt, 10 * jolt, 26 * jolt)

    def death(t):
        over = keys(t, (0, 0.0), (0.14, 0.08), (0.55, 1.0), (1.4, 1.0))
        shut = keys(t, (0, 0.0), (0.3, 0.0), (0.95, 1.0), (1.4, 1.0))
        pose = {"Root": {"turn": (0, 0, 180 * over), "move": (0, 0.78 * over + 0.45 * math.sin(math.pi * over), 0)}}
        for leg, shin, *_ in legs:
            pose[leg] = {"about": (lift_axis[leg], 32 * shut)}
            pose[shin] = {"about": (lift_axis[leg], -72 * shut)}
        return pose

    m.clips = {
        "Idle": (2.0, stand), "Walk": (0.8, lambda t: pace(t, 0.8, 13, 16)), "Run": (0.42, lambda t: pace(t, 0.42, 21, 24)),
        "Attack_01": (0.95, attack), "Venom_Spit": (1.6, spit), "Hit": (0.4, hit), "Death": (1.4, death),
    }
    return m


# ---------------------------------------------------------------- the frost slimes
def slime(name, seed, tris, shards, plates, brow, drops):
    m = Model(name, {
        "jelly": ["124f9e", "1f86cf", "56c8ee", "b4f1fa", "f3ffff"],
        "ice": ["2b86b8", "7ad8f0", "f6ffff"],
        "frost": ["8fd3ea", "dff7fd", "ffffff"],
        "dark": ["07142e", "0f2a55"],
        "eye": ["ff5208", "ff8a18", "ffb83c"],
    }, glowing=("eye",), seed=seed)
    m.bone("Root", None, (0, 0, 0), (0, 0.1, 0))
    m.bone("Low", "Root", (0, 0, 0), (0, 0.3, 0))
    m.bone("Mid", "Low", (0, 0.32, 0), (0, 0.55, 0))
    m.bone("Top", "Mid", (0, 0.58, 0), (0, 0.8, 0))
    f = Flesh(m)
    f.ball("Low", (0, 0.2, 0), (0.55, 0.2, 0.52))
    f.ball("Low", (0, 0.33, 0), (0.52, 0.31, 0.49))
    f.ball("Mid", (0, 0.44, -0.01), (0.46, 0.33, 0.44))
    f.ball("Top", (0, 0.6, -0.02), (0.27, 0.2, 0.26))
    for i in range(drops):  # the skirt it drags along
        a = TAU * (i + m.rng.uniform(-0.25, 0.25)) / drops
        r = m.rng.uniform(0.45, 0.53)
        f.ball("Low", (math.sin(a) * r, 0.085, math.cos(a) * r), (0.14, 0.085, 0.14))

    def skin(p, n, c):
        # Clear at the crown, deep below, a pale foot where it freezes to the floor.
        foot = clamp((0.09 - p.y) / 0.09)
        return "jelly", mix(0.1 + 0.98 * p.y, 0.8, foot)
    f.melt(tris, 0.03, 0.09, skin, smooth=14)

    def surface(a, y):
        """A point of the skin at angle a and height y, and the way out of it."""
        r = 0.545 * math.sqrt(max(0.0, 1 - (max(y - 0.2, 0.0) / 0.6) ** 2))
        d = V(math.sin(a), 0, math.cos(a))
        return V(0, y, 0) + d * r, (d + V(0, 0.25 + y * 0.9, 0)).normalized()

    def of(y):
        return "Low" if y < 0.33 else ("Mid" if y < 0.6 else "Top")
    for x, z, lean, long, thick in shards:
        m.crystal("Top", (x, 0.735 - abs(x) * 0.45, z), (lean, 1, -0.28 + z), long, thick)
    for a, y, size in plates:  # ice frozen on to it
        at, out = surface(math.radians(a), y)
        m.rock(of(y), at - out * size * 0.12, (size, size * 0.36, size * 0.8), "frost", along=out, count=12, light=0.62, spread=0.2)
    for s in (1, -1):
        at, out = surface(s * 0.38, 0.4)
        face = V(out.x, 0.16, out.z)
        m.eye("Mid", at + out * 0.012, (0.1, 0.066), s * brow, face)
        if name == "Frost_Slime_Large":
            m.hull("Mid", [at + V(s * x, y, z) for x, y, z in ((-0.12, 0.03, 0.03), (-0.1, 0.09, 0.0), (0.12, 0.14, -0.07),
                    (0.14, 0.09, -0.06), (-0.1, 0.06, 0.085), (0.1, 0.12, 0.035), (0.0, 0.13, 0.03))], "ice", 0.6, 0.3)
    # A crooked mouth; the big one has teeth of ice.
    at, out = surface(0, 0.27)
    m.hull("Low", [at + V(x, y, z - 0.012) for x, y, z in ((-0.1, 0.012, -0.01), (0.1, 0.02, -0.01), (0.0, -0.032, 0.012), (0.0, 0.012, 0.02),
            (-0.06, -0.018, 0.004), (0.06, -0.014, 0.004), (0, 0, -0.03))], "dark", 0.5, 0.0)
    if name == "Frost_Slime_Large":
        for x in (-0.055, 0.055):
            m.spike("Low", at + V(x, 0.02, 0.004), at + V(x, -0.06, 0.02), 0.019, "ice", 0.5, 1.0)

    def squashed(tall, lean=0.0, sway=0.0, top=0.0, up=0.0, ahead=0.0):
        """tall: its height against rest; it widens as it sinks. lean and sway tip its upper parts."""
        wide = min(tall ** -0.55, 1.65)
        return {"Low": {"scale": (wide, tall, wide), "move": (0, up, ahead)},
                "Mid": {"turn": (lean, 0, sway)}, "Top": {"turn": (lean * 1.2 + top, 0, sway * 1.5)}}

    def idle(t):
        return squashed(1 + 0.05 * wave(t, 1.6), 2 * wave(t, 1.6, 0.2), 2.5 * wave(t, 3.2, 0.1), 3 * wave(t, 1.6, 0.3))

    def crawl(t, length, big):
        u = t / length
        tall = 1 + big * math.sin(TAU * u)
        return squashed(tall, -20 * big * math.cos(TAU * (u - 0.08)) + 5, 0, 26 * big * math.cos(TAU * (u - 0.22)))

    def bound(t):
        """The small ones' run: a string of hops."""
        u = t / 0.5
        air = max(0.0, math.sin(TAU * (u - 0.22)))
        tall = 1 + 0.24 * math.sin(TAU * (u - 0.17))
        return squashed(tall, 9 * math.cos(TAU * u), 0, -14 * math.cos(TAU * (u - 0.15)), 0.2 * air)

    def attack(t):
        tall = keys(t, (0, 1.0), (0.24, 0.7), (0.38, 1.28), (0.47, 0.78), (0.62, 1.1), (0.76, 0.96), (0.9, 1.0))
        lean = keys(t, (0, 0.0), (0.24, -15.0), (0.45, 19.0), (0.6, 12.0), (0.9, 0.0))
        ahead = keys(t, (0, 0.0), (0.24, -0.07), (0.45, 0.24), (0.6, 0.18), (0.9, 0.0))
        return squashed(tall, lean, 0, lean * 0.3, 0.0, ahead)

    def leap(t):
        # In the air all through: long on the way up, round at the top, long again, flat as it lands.
        tall = keys(t, (0, 0.72), (0.3, 1.34), (0.9, 0.96), (1.5, 1.24), (1.72, 0.74), (1.8, 0.7))
        lean = keys(t, (0, 14.0), (0.3, 10.0), (0.9, 0.0), (1.5, -10.0), (1.8, 0.0))
        return squashed(tall, lean, 0, -lean * 1.4)

    def hit(t):
        jolt = keys(t, (0, 0.0), (0.08, 1.0), (0.2, -0.45), (0.3, 0.2), (0.4, 0.0))
        return squashed(1 - 0.24 * jolt, -20 * jolt, 9 * jolt, -14 * jolt)

    def death(t):
        tall = keys(t, (0, 1.0), (0.15, 1.2), (0.55, 0.3), (0.75, 0.38), (1.2, 0.14))
        return squashed(tall, keys(t, (0, 0.0), (0.15, -12.0), (0.55, 10.0), (1.2, 4.0)), 0, 6)

    m.clips = {
        "Idle": (1.6, idle), "Walk": (0.9, lambda t: crawl(t, 0.9, 0.17)),
        "Run": (0.5, bound), "Attack_01": (0.9, attack), "Spring_Leap": (1.8, leap), "Hit": (0.4, hit), "Death": (1.2, death),
    }
    return m


def frost_slime_small():
    return slime("Frost_Slime_Small", 21, 260, [(0.0, 0.0, 0.12, 0.3, 0.075)], [(150, 0.4, 0.09)], 10, 6)


def frost_slime():
    return slime("Frost_Slime", 22, 380, [(0, 0, 0.05, 0.33, 0.08), (0.12, -0.03, 0.55, 0.22, 0.055), (-0.12, -0.04, -0.6, 0.24, 0.058)],
                 [(120, 0.3, 0.12), (-140, 0.45, 0.1), (175, 0.25, 0.12)], 18, 8)


def frost_slime_large():
    return slime("Frost_Slime_Large", 23, 560,
                 [(0, 0, 0, 0.34, 0.075), (0.11, 0.02, 0.45, 0.26, 0.06), (-0.11, 0.02, -0.45, 0.27, 0.06), (0.19, -0.08, 0.95, 0.2, 0.05),
                  (-0.19, -0.08, -0.95, 0.19, 0.05), (0.0, -0.14, 0.05, 0.25, 0.06)],
                 [(75, 0.3, 0.13), (-80, 0.24, 0.15), (120, 0.48, 0.1), (-130, 0.42, 0.13), (165, 0.28, 0.16), (-170, 0.55, 0.09),
                  (48, 0.13, 0.1), (-52, 0.12, 0.11)], 24, 10)


# ---------------------------------------------------------------- the snow troll
def snow_troll():
    m = Model("Snow_Troll", {
        "hide": ["1c3c5e", "3a7296", "78b6cb", "c4e8ee"],
        "fur": ["6f93b4", "b9d4e6", "f4fbff", "ffffff"],
        "leather": ["2a1a1c", "5a3930", "96684a"],
        "wood": ["1f1a26", "473a44", "7c6964"],
        "ice": ["1f79b4", "62cdee", "eaffff"],
        "bone": ["a58f72", "e8dcc0", "fffdf2"],
        "dark": ["0a0e18", "18243a"],
        "eye": ["ff5208", "ff8a18", "ffb83c"],
        "metal": ["39414f", "7b8a99", "cfdbe2"],
    }, glowing=("eye",), seed=31)
    m.bone("Hips", None, (0, 0.98, 0), (0, 1.25, 0))
    m.bone("Chest", "Hips", (0, 1.3, -0.02), (0, 1.75, -0.02))
    m.bone("Head", "Chest", (0, 1.93, 0.14), (0, 2.3, 0.2))
    rest = {}
    for s, side in ((-1, ".R"), (1, ".L")):
        shoulder = V(s * 0.52, 1.76, -0.02)
        elbow = shoulder + V(s * 0.7, -0.7, 0.14).normalized() * 0.52
        wrist = elbow + V(s * 0.42, -0.72, 0.5).normalized() * 0.5
        m.bone("Arm" + side, "Chest", shoulder, elbow)
        m.bone("Forearm" + side, "Arm" + side, elbow, wrist)
        hip, knee, ankle = V(s * 0.24, 0.95, 0), V(s * 0.35, 0.57, 0.1), V(s * 0.43, 0.19, 0.0)
        rest[side] = (shoulder, elbow, wrist, hip, knee, ankle)
        if side == ".R":
            grip = wrist + (wrist - elbow).normalized() * 0.13
            haft = V(-0.2, 0.25, 0.95).normalized()
            m.bone("Club", "Forearm.R", grip, grip + haft * 0.8)
    for s, side in ((-1, ".R"), (1, ".L")):
        _, _, _, hip, knee, ankle = rest[side]
        m.bone("Thigh" + side, "Hips", hip, knee)
        m.bone("Shin" + side, "Thigh" + side, knee, ankle)
        m.bone("Foot" + side, "Shin" + side, ankle, ankle + V(0, -0.2, 1).normalized() * 0.25)

    f = Flesh(m)
    f.ball("Hips", (0, 0.99, 0), (0.37, 0.25, 0.31))
    f.ball("Chest", (0, 1.28, 0.08), (0.42, 0.33, 0.38))
    f.ball("Chest", (0, 1.6, -0.02), (0.53, 0.36, 0.38))
    f.ball("Chest", (0, 1.82, -0.1), (0.36, 0.2, 0.27))
    f.ball("Chest", (0.2, 1.62, 0.2), (0.24, 0.17, 0.17))
    f.ball("Chest", (-0.2, 1.62, 0.2), (0.24, 0.17, 0.17))
    f.ball("Head", (0, 2.08, 0.25), (0.235, 0.25, 0.24))
    f.ball("Head", (0, 1.95, 0.38), (0.225, 0.13, 0.17))
    for s, side in ((-1, ".R"), (1, ".L")):
        shoulder, elbow, wrist, hip, knee, ankle = rest[side]
        f.ball("Arm" + side, shoulder, 0.245)
        f.rod("Arm" + side, shoulder, elbow, 0.2, 0.155)
        f.rod("Forearm" + side, elbow, wrist, 0.16, 0.2)
        way = (wrist - elbow).normalized()
        f.ball("Forearm" + side, wrist + way * 0.12, 0.185)
        for k in range(3):  # knuckles
            f.ball("Forearm" + side, wrist + way * 0.24 + V(s * (0.09 - 0.09 * k), 0, 0.06 + 0.045 * (k - 1)), 0.075)
        f.ball("Forearm" + side, wrist + way * 0.13 + V(-s * 0.15, 0.0, 0.1), 0.07)
        f.rod("Thigh" + side, hip, knee, 0.225, 0.17)
        f.rod("Shin" + side, knee, ankle, 0.17, 0.15)
        f.ball("Foot" + side, ankle + V(0, -0.075, 0.1), (0.19, 0.115, 0.27))
        f.ball("Head", (s * 0.12, 2.16, 0.4), (0.11, 0.06, 0.07))

    def hide(p, n, c):
        v = 0.22 + 0.24 * p.y + 0.18 * n.y
        # A paler belly and muzzle.
        if n.z > 0.45 and abs(c.x) < 0.3 and 1.05 < c.y < 1.6:
            v += 0.22
        return "hide", v
    f.melt(1700, 0.034, 0.06, hide, smooth=4)

    def tuft(bone, base, way, long, thick, low=0.0, high=1.0):
        base, way = Vector(base), Vector(way).normalized()
        out = way.cross(V(0, 1, 0)) if abs(way.y) < 0.95 else V(1, 0, 0)
        across = way.cross(out)
        long *= m.rng.uniform(0.85, 1.2)
        way = (way + V(m.rng.uniform(-0.12, 0.12), 0, m.rng.uniform(-0.12, 0.12))).normalized()
        m.spike(bone, base, base + way * long, thick, "fur", low, high, sides=4, flat=0.5, across=across)
    # The cape of fur: rows over the shoulders and back, longest on the back.
    for row, (y, rx, rz, long) in enumerate(((1.95, 0.3, 0.25, 0.27), (1.83, 0.47, 0.34, 0.31), (1.66, 0.55, 0.4, 0.33), (1.46, 0.5, 0.39, 0.32))):
        count = 13 if row else 11
        for i in range(count):
            a = math.radians(mix(62, 298, (i + (0.5 if row % 2 else 0.25)) / count)) if row else math.radians(mix(25, 335, (i + 0.5) / count))
            d = V(math.sin(a), 0, math.cos(a))
            base = V(d.x * rx, y, d.z * rz - 0.05)
            tuft("Chest", base, d * 0.6 + V(0, -1, 0), long, 0.1, 0.05 + 0.1 * row)
    for s, side in ((-1, ".R"), (1, ".L")):
        shoulder, elbow, wrist, hip, knee, ankle = rest[side]
        arm, fore = (elbow - shoulder).normalized(), (wrist - elbow).normalized()
        for k in range(8):
            a = TAU * k / 8
            out = arm.cross(V(0, 0, 1)).normalized() * math.cos(a) + V(0, 0, 1) * math.sin(a)
            tuft("Arm" + side, shoulder + arm * 0.05 + out * 0.2, arm * 1.0 + out * 0.45, 0.27, 0.095, 0.1)
        for ring, along in ((0, 0.12), (1, 0.36)):
            for k in range(7):
                a = TAU * (k + 0.5 * ring) / 7
                side_way = fore.cross(V(1, 0, 0)).normalized()
                out = side_way * math.cos(a) + fore.cross(side_way) * math.sin(a)
                tuft("Forearm" + side, elbow + fore * along + out * 0.155, fore + out * 0.5, 0.2, 0.075, 0.0)
        for k in range(7):
            a = TAU * k / 7
            out = V(math.sin(a), 0, math.cos(a))
            tuft("Shin" + side, ankle + V(0, 0.13, 0) + out * 0.13, V(0, -1, 0) + out * 0.55, 0.19, 0.08, 0.1)
        for k in (-1, 0, 1):
            toe = ankle + V(k * 0.1, -0.1, 0.3)
            m.spike("Foot" + side, toe, toe + V(k * 0.03, -0.06, 0.12), 0.05, "bone", 0.1, 1.0)
        # The face: eyes under one heavy brow, tusks, horns of ice, ragged ears.
        m.eye("Head", (s * 0.105, 2.11, 0.475), (0.055, 0.032), s * 22, (s * 0.3, 0, 1))
        m.spike("Head", (s * 0.12, 1.94, 0.5), (s * 0.165, 2.12, 0.585), 0.042, "bone", 0.1, 1.0, sides=5)
        m.spike("Head", (s * 0.21, 2.1, 0.2), (s * 0.44, 2.17, 0.08), 0.075, "hide", 0.5, 0.9, sides=4, flat=0.45, across=(0, 0, 1))
        bend = [V(s * 0.15, 2.24, 0.24), V(s * 0.31, 2.36, 0.24), V(s * 0.37, 2.51, 0.31), V(s * 0.34, 2.64, 0.41)]
        for k, r in enumerate((0.078, 0.062, 0.043)):
            a, b = bend[k], bend[k + 1]
            m.spike("Head", a - (b - a) * 0.1, a + (b - a) * (1.0 if k == 2 else 2.0), r, "ice", 0.05 + 0.3 * k, 0.75 + 0.12 * k, sides=6)
    m.rock("Head", (0, 2.075, 0.53), (0.075, 0.065, 0.075), "hide", count=13, light=0.35)
    m.hull("Head", [V(x, y, z) for x, y, z in ((-0.17, 1.965, 0.49), (0.17, 1.965, 0.49), (-0.12, 1.925, 0.525), (0.12, 1.925, 0.525), (0, 1.985, 0.56),
            (0, 1.915, 0.55), (0, 1.95, 0.45))], "dark", 0.4, 0.0)
    for x in (-0.05, 0.05):
        m.spike("Head", (x, 1.985, 0.55), (x, 1.935, 0.56), 0.022, "bone", 0.5, 1.0)
    # Hair down the middle of the head, and the beard.
    for k in range(6):
        z = 0.42 - 0.085 * k
        tuft("Head", (0, 2.3 - 0.5 * (z - 0.24) ** 2, z), V(0, 1, -0.75), 0.22, 0.075, 0.3)
    for k in range(9):
        a = math.radians(mix(-95, 95, k / 8))
        d = V(math.sin(a), 0, math.cos(a))
        tuft("Head", V(d.x * 0.2, 1.885 + 0.05 * abs(d.x), 0.36 + d.z * 0.13), d * 0.3 + V(0, -1, 0), 0.3 - 0.1 * abs(d.x), 0.075, 0.0)
    # Belt, buckle, and the pelt hung from it.
    ring = 14
    for k in range(ring):
        a, b = TAU * k / ring, TAU * (k + 1) / ring
        corners = []
        for angle in (a, b):
            for r, y in ((1.0, 1.14), (1.0, 1.02), (0.86, 1.02), (0.86, 1.14)):
                corners.append(V(math.sin(angle) * 0.435 * r, y - 0.03 * math.cos(angle), math.cos(angle) * 0.385 * r + 0.03))
        m.hull("Hips", corners, "leather", 0.55, 0.2)
        d = V(math.sin(a), 0, math.cos(a))
        if abs(d.x) < 0.75:
            m.spike("Hips", (d.x * 0.4, 1.05, d.z * 0.35 + 0.03), (d.x * 0.43, 0.62 + 0.14 * abs(d.x), d.z * 0.38 + 0.03), 0.125, "leather", 0.75, 0.15,
                    sides=4, flat=0.35, across=d)
        tuft("Hips", (d.x * 0.4, 1.05, d.z * 0.355 + 0.03), d * 0.35 + V(0, -1, 0), 0.23, 0.1, 0.1)
    m.crystal("Hips", (0, 1.0, 0.44), (0, 1, 0.05), 0.17, 0.065, sides=6)
    # The club: a trunk bound in leather, its head frozen into a block.
    grip = m.head("Club")
    haft = V(-0.2, 0.25, 0.95).normalized()
    side = haft.cross(V(0, 1, 0)).normalized()
    over = side.cross(haft)
    for a, b, ra, rb in ((-0.24, 0.45, 0.05, 0.075), (0.4, 1.08, 0.075, 0.125)):
        ends = []
        for t, r in ((a, ra), (b, rb)):
            ends += [grip + haft * t + (side * math.cos(TAU * i / 7) + over * math.sin(TAU * i / 7)) * r for i in range(7)]
        m.hull("Club", ends, "wood", 0.5, 0.3)
    for t in (-0.2, 0.3, 0.44):
        ends = []
        for shift in (-0.035, 0.035):
            ends += [grip + haft * (t + shift) + (side * math.cos(TAU * i / 7) + over * math.sin(TAU * i / 7)) * 0.09 for i in range(7)]
        m.hull("Club", ends, "leather", 0.6, 0.3)
    m.rock("Club", grip + haft * 0.93, (0.2, 0.25, 0.2), "ice", along=haft, count=18, light=0.5, spread=0.3)
    for k in range(7):
        a = TAU * k / 7 + 0.3
        out = side * math.cos(a) + over * math.sin(a)
        at = grip + haft * (0.83 if k % 2 else 1.0) + out * 0.15
        m.crystal("Club", at, out + haft * 0.3, 0.24, 0.062, sides=5)
    m.crystal("Club", grip + haft * 1.1, haft, 0.24, 0.085, sides=5)

    # A head a size too big reads better from the game's camera.
    neck = V(0, 1.93, 0.12)
    for p, shares in zip(m.at, m.shares):
        p += (p - neck) * 0.2 * shares.get("Head", 0.0)

    # Its real clips are posed in troll_clips.gd; the model only has to bring a player and a rest.
    m.clips = {"Idle": (0.5, lambda t: {})}
    return m


# ---------------------------------------------------------------- the golem
def cave_golem():
    # Greys: golem_look.gd turns their light and dark into each boss's own rock, and what is darker than its
    # CREVICE shines once the armour breaks.
    m = Model("Cave_Golem", {
        "rock": ["3e3e3e", "6c6c6c", "8f8f8f", "bcbcbc"],
        "plate": ["5a5a5a", "8c8c8c", "b4b4b4", "e4e4e4"],
        "deep": ["303030", "424242", "5c5c5c"],
        "crack": ["161616", "161616"],
    }, seed=43)
    m.bone("B-hips", None, (0, 1.24, 0), (0, 1.44, 0))
    m.bone("B-spine", "B-hips", (0, 1.4, 0), (0, 1.66, 0))
    m.bone("B-chest", "B-spine", (0, 1.7, 0), (0, 2.1, 0))
    m.bone("B-head", "B-chest", (0, 2.3, 0.14), (0, 2.6, 0.18))
    m.bone("B-jaw", "B-head", (0, 2.41, 0.18), (0, 2.34, 0.38))
    for s, side in ((1, ".L"), (-1, ".R")):
        m.bone("B-upperArm" + side, "B-chest", (s * 0.76, 2.08, -0.02), (s * 1.3, 2.08, -0.02))
        m.bone("B-forearm" + side, "B-upperArm" + side, (s * 1.3, 2.08, -0.02), (s * 1.9, 2.08, -0.02))
        m.bone("B-hand" + side, "B-forearm" + side, (s * 1.9, 2.08, -0.02), (s * 2.14, 2.08, -0.02))
        m.bone("B-fingers01" + side, "B-hand" + side, (s * 2.17, 2.07, -0.02), (s * 2.33, 2.07, -0.02))
        m.bone("B-fingers02" + side, "B-fingers01" + side, (s * 2.33, 2.07, -0.02), (s * 2.49, 2.07, -0.02))
        m.bone("B-thumb01" + side, "B-hand" + side, (s * 2.0, 2.0, 0.22), (s * 2.12, 1.95, 0.34))
        m.bone("B-thigh" + side, "B-hips", (s * 0.32, 1.17, 0), (s * 0.36, 0.75, 0.05))
        m.bone("B-shin" + side, "B-thigh" + side, (s * 0.36, 0.75, 0.05), (s * 0.4, 0.32, 0))
        m.bone("B-foot" + side, "B-shin" + side, (s * 0.4, 0.32, 0), (s * 0.4, 0.1, 0.25))

    def core(bone, a, b, r):
        """What shows between the stones: dark, and alight once the armour breaks."""
        a, b = Vector(a), Vector(b)
        m.rock(bone, (a + b) / 2, (r, (b - a).length / 2 + r * 0.4, r), "crack", along=b - a, count=14, rough=0.06, light=0.5, spread=0.0)
    # Trunk: a boulder of a body, as deep as it is wide, under a hump that rises behind the head.
    core("B-hips", (0, 1.15, 0), (0, 1.45, 0), 0.34)
    core("B-spine", (0, 1.35, 0), (0, 1.75, 0), 0.4)
    core("B-chest", (-0.5, 1.98, 0), (0.5, 1.98, 0), 0.32)
    m.block("B-hips", (0, 1.2, 0.0), (0.54, 0.21, 0.44), "rock", taper=(0.92, 0.92), light=0.4)
    m.block("B-hips", (0, 1.03, 0.3), (0.21, 0.17, 0.12), "plate", (12, 0, 0), (1.3, 1.1), light=0.42)
    m.block("B-hips", (0, 1.02, -0.3), (0.26, 0.2, 0.13), "rock", taper=(1.3, 1.1), light=0.4)
    for s in (1, -1):
        m.block("B-spine", (s * 0.225, 1.5, 0.25), (0.215, 0.145, 0.24), "rock", (0, s * 14, s * 4), light=0.42)
        m.block("B-spine", (s * 0.41, 1.51, -0.05), (0.19, 0.2, 0.33), "deep", (0, 0, s * -8), light=0.6)
        m.block("B-spine", (s * 0.2, 1.5, -0.3), (0.21, 0.19, 0.15), "rock", light=0.4)
        # Two slabs for a chest with a seam between, and slabs of back behind.
        m.block("B-chest", (s * 0.375, 1.97, 0.28), (0.365, 0.32, 0.3), "plate", (-6, s * 13, s * 5), (1.1, 0.82), light=0.4)
        m.block("B-chest", (s * 0.36, 1.68, 0.24), (0.3, 0.1, 0.25), "rock", (0, s * 12, s * 10), light=0.4)
        m.block("B-chest", (s * 0.4, 2.02, -0.27), (0.42, 0.43, 0.33), "rock", (8, 0, s * -4), (1.05, 0.9), light=0.42)
    m.block("B-chest", (0, 2.02, 0.32), (0.13, 0.27, 0.19), "deep", (-6, 0, 0), light=0.6)
    m.block("B-chest", (0, 2.31, -0.22), (0.46, 0.19, 0.36), "plate", (14, 0, 0), (0.72, 0.72), light=0.4)
    m.block("B-chest", (0, 1.9, -0.55), (0.2, 0.36, 0.13), "plate", (8, 0, 0), (0.8, 0.8), light=0.42)
    # Head: a brow slab over deep sockets, cheeks, a heavy jaw, set low between the shoulders.
    core("B-head", (0, 2.32, 0.14), (0, 2.52, 0.19), 0.18)
    m.block("B-head", (0, 2.625, 0.12), (0.26, 0.115, 0.26), "plate", (-6, 0, 0), (0.78, 0.8), light=0.46)
    m.block("B-head", (0, 2.605, 0.315), (0.25, 0.055, 0.09), "plate", (12, 0, 0), light=0.58)
    m.block("B-head", (0, 2.49, 0.355), (0.05, 0.085, 0.06), "rock", (-10, 0, 0), (0.75, 0.6), light=0.55)
    for s in (1, -1):
        m.block("B-head", (s * 0.155, 2.44, 0.275), (0.09, 0.055, 0.1), "rock", (0, s * 14, s * 8), light=0.48)
        m.block("B-head", (s * 0.225, 2.5, 0.08), (0.07, 0.15, 0.17), "rock", (0, 0, s * -4), light=0.42)
    m.block("B-jaw", (0, 2.32, 0.24), (0.25, 0.09, 0.19), "plate", (4, 0, 0), (1.03, 1.0), light=0.4)
    for s in (1, -1):
        m.spike("B-jaw", (s * 0.125, 2.38, 0.38), (s * 0.14, 2.5, 0.415), 0.042, "plate", 0.5, 1.0, sides=4)
    # Arms, laid out along X: boulders for shoulders, forearms like tree trunks. The palms face down.
    for s, side in ((1, ".L"), (-1, ".R")):
        upper, fore, hand = "B-upperArm" + side, "B-forearm" + side, "B-hand" + side
        core(upper, (s * 0.72, 2.08, -0.02), (s * 1.26, 2.08, -0.02), 0.2)
        core(fore, (s * 1.27, 2.08, -0.02), (s * 1.9, 2.08, -0.02), 0.2)
        m.block(upper, (s * 0.85, 2.15, -0.03), (0.37, 0.385, 0.42), "plate", (0, 0, s * -8), (0.8, 0.82), light=0.42)
        m.block(upper, (s * 0.83, 2.5, -0.06), (0.22, 0.09, 0.26), "rock", (0, 0, s * -10), (0.75, 0.75), light=0.46)
        m.block(upper, (s * 1.17, 2.08, -0.02), (0.2, 0.26, 0.27), "rock", light=0.42)
        m.block(fore, (s * 1.44, 2.09, -0.02), (0.19, 0.29, 0.3), "rock", light=0.42)
        m.block(fore, (s * 1.72, 2.1, -0.02), (0.28, 0.36, 0.39), "plate", (0, 0, s * 5), (0.86, 0.86), light=0.42)
        m.block(fore, (s * 1.67, 2.43, -0.03), (0.2, 0.11, 0.21), "rock", (0, 0, s * 8), (0.72, 0.72), light=0.48)
        m.block(hand, (s * 2.05, 2.08, -0.02), (0.16, 0.23, 0.33), "rock", light=0.42)
        for k in range(3):
            z = -0.02 + 0.215 * (k - 1)
            m.block("B-fingers01" + side, (s * 2.26, 2.08, z), (0.125, 0.155, 0.103), "plate", light=0.45)
            m.block("B-fingers02" + side, (s * 2.43, 2.07, z), (0.11, 0.13, 0.092), "rock", light=0.45)
        m.block("B-thumb01" + side, (s * 2.08, 1.95, 0.31), (0.11, 0.135, 0.12), "rock", (0, 0, s * 25), light=0.45)
        # Legs: squat pillars.
        thigh, shin, foot = "B-thigh" + side, "B-shin" + side, "B-foot" + side
        core(thigh, (s * 0.32, 1.15, 0), (s * 0.36, 0.77, 0.04), 0.2)
        core(shin, (s * 0.36, 0.75, 0.05), (s * 0.4, 0.32, 0), 0.18)
        m.block(thigh, (s * 0.37, 0.95, 0.02), (0.285, 0.23, 0.33), "rock", (0, 0, s * 7), light=0.4)
        m.block(shin, (s * 0.385, 0.71, 0.19), (0.19, 0.13, 0.16), "plate", (-6, 0, 0), light=0.5)
        m.block(shin, (s * 0.415, 0.46, 0.0), (0.32, 0.23, 0.33), "rock", (0, 0, s * 4), (0.8, 0.82), light=0.4)
        m.block(foot, (s * 0.43, 0.15, 0.05), (0.35, 0.15, 0.4), "plate", (0, s * 5, 0), (0.82, 0.82), light=0.36)
        for k in range(3):
            m.block(foot, (s * 0.44 + 0.205 * (k - 1), 0.095, 0.45), (0.1, 0.095, 0.12), "rock", (0, s * 5, 0), (0.8, 0.7), light=0.45)
    # Nothing under the floor.
    low = min(p.y for p in m.at)
    for p in m.at:
        if p.y < 0.03:
            p.y = 0.0 if p.y < 0.015 else p.y
    print("golem lowest %.3f" % low)
    return m


BUILDS = {"ice_bat": ice_bat, "ice_spider": ice_spider, "frost_slime_small": frost_slime_small, "frost_slime": frost_slime,
          "frost_slime_large": frost_slime_large, "snow_troll": snow_troll, "cave_golem": cave_golem}


# ---------------------------------------------------------------- pictures to check by
def shots(model, ob, rig, folder):
    scene = bpy.context.scene
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            pass
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x = scene.render.resolution_y = 420
    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.22, 0.25, 0.32, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(48), 0, math.radians(30))
    scene.collection.objects.link(sun)
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.type = "ORTHO"
    scene.collection.objects.link(camera)
    scene.camera = camera
    points = np.array([p[:] for p in model.at])
    middle, size = (points.max(0) + points.min(0)) / 2, points.max(0) - points.min(0)
    camera.data.ortho_scale = max(size) * 1.12

    def shoot(way, name):
        eye = TO_BLENDER @ (Vector(middle) + Vector(way).normalized() * 12)
        camera.location = eye
        camera.rotation_euler = (TO_BLENDER @ Vector(way)).to_track_quat("Z", "Y").to_euler()
        scene.render.filepath = os.path.join(folder, "%s_%s.png" % (model.name, name))
        bpy.ops.render.render(write_still=True)
    for track in rig.animation_data.nla_tracks if rig.animation_data else []:
        track.mute = True
    for name, way in (("0front", (0, 0.1, 1)), ("1three", (0.7, 0.35, 0.8)), ("2side", (1, 0.1, 0)), ("3back", (-0.6, 0.45, -0.9))):
        shoot(way, name)
    if len(model.clips) > 1:
        camera.data.ortho_scale *= 1.15
        for k, (clip, (length, _)) in enumerate(model.clips.items()):
            for track in rig.animation_data.nla_tracks:
                track.mute = track.name != clip
            for i, share in enumerate((0.25, 0.5, 0.75)):
                scene.frame_set(round(length * FPS * share))
                shoot((0.7, 0.3, 0.8), "clip%d%d_%s" % (k, i, clip))


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    folder = ""
    if "--shots" in args:
        i = args.index("--shots")
        folder = args[i + 1]
        del args[i:i + 2]
    for name in args or BUILDS:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.context.scene.render.fps = FPS
        model = BUILDS[name]()
        ob, rig = assemble(model)
        if model.clips:
            animate(model, rig)
        export(model, ob, rig)
        if folder:
            shots(model, ob, rig, folder)


main()

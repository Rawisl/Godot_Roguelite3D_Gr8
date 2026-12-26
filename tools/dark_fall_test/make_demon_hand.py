"""Builds the giant demon hand of DarkFall: levels/dark_point/dark_fall/hand/demon_hand.glb, and its crack texture.

Run: blender -b --factory-startup -P tools/dark_fall_test/make_demon_hand.py

Rigid parts on a chain of joints (Arm > Palm > Finger<n>A > B > C, ThumbA > B > C). Each part reaches up from its joint;
the palm looks at +Z in Godot, so a joint closes by turning about +X. The palm is one unit wide.
Corner colours: rgb the hide or the plate, alpha how much the cracks glow there. UV: the cracks, laid on from the side.
"""
import math, os, random
import bpy, bmesh
import numpy as np
from mathutils import Vector, Matrix, noise

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "../../levels/dark_point/dark_fall/hand"))
random.seed(7)
bpy.ops.wm.read_factory_settings(use_empty=True)

HIDE = Vector((0.20, 0.075, 0.085))
HIDE_DEEP = Vector((0.055, 0.02, 0.035))
PLATE = Vector((0.035, 0.028, 0.042))
PLATE_EDGE = Vector((0.40, 0.30, 0.31))
CLAW = Vector((0.03, 0.022, 0.03))
CLAW_TIP = Vector((0.85, 0.62, 0.42))


def ball(bm, at, size, turn=None):
    m = Matrix.Translation(at) @ (turn or Matrix()) @ Matrix.Diagonal((*size, 1.0))
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0, matrix=m)


def limb(bm, a, b, ra, rb, flat=1.0):
    """A bone-shaped rod of overlapping balls."""
    a, b = Vector(a), Vector(b)
    n = max(3, int((b - a).length / (min(ra, rb) * 0.45)))
    for i in range(n + 1):
        t = i / n
        r = ra + (rb - ra) * t
        ball(bm, a.lerp(b, t), (r, r * flat, r))


def flesh(name, fill, tris, voxel, rough):
    """Balls and rods melted into one skin, wrinkled, then cut to flat faces."""
    bm = bmesh.new()
    fill(bm)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh); bm.free()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(ob)
    m = ob.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = voxel
    m = ob.modifiers.new("s", "SMOOTH"); m.factor = 0.5; m.iterations = 3
    bake(ob)
    for v in ob.data.vertices:
        p = v.co * 7.0
        fold = noise.noise(Vector((p.x * 0.8, p.y * 0.8, p.z * 2.4))) * 0.7 + noise.noise(p * 2.3) * 0.3
        v.co += v.normal * fold * rough
    m = ob.modifiers.new("d", "DECIMATE"); m.ratio = min(1.0, tris / max(1, len(ob.data.polygons) * 2))
    bake(ob)
    return ob


def bake(ob):
    deps = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(ob.evaluated_get(deps))
    ob.modifiers.clear()
    ob.data = mesh


def colour(ob, pick):
    mesh = ob.data
    mesh.calc_loop_triangles()
    col = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    uv = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        poly.use_smooth = False
        n = poly.normal
        axis = max(range(3), key=lambda i: abs(n[i]))
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            rgb, glow = pick(co, n, poly)
            col.data[li].color = (rgb[0], rgb[1], rgb[2], glow)
            flat = [co[i] for i in range(3) if i != axis]
            uv.data[li].uv = (flat[0] * 0.62 + axis * 0.37, flat[1] * 0.62 + axis * 0.21)


def hide_colour(axis_r, glow):
    """Dark in the hollows, redder where it stands out from the bone."""
    def pick(co, n, poly):
        out = min(1.0, math.hypot(co.x, co.y) / axis_r)
        rgb = HIDE_DEEP.lerp(HIDE, max(0.0, min(1.0, (out - 0.45) * 1.8)))
        rgb = rgb * (0.85 + 0.3 * noise.noise(poly.center * 5.0))
        g = glow(co) if callable(glow) else glow
        return rgb, max(0.0, min(1.0, g))
    return pick


def grid(rows, thick, name, base, edge, glow=0.0):
    """A plate: rows of points, the last row its free edge, given a thickness."""
    bm = bmesh.new()
    made = [[bm.verts.new(p) for p in row] for row in rows]
    for a, b in zip(made, made[1:]):
        for i in range(len(a) - 1):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name); bm.to_mesh(mesh); bm.free()
    ob = bpy.data.objects.new(name, mesh); bpy.context.collection.objects.link(ob)
    m = ob.modifiers.new("t", "SOLIDIFY"); m.thickness = thick; m.offset = 0.0
    m = ob.modifiers.new("tri", "TRIANGULATE")
    bake(ob)
    zs = [p.z for row in rows for p in row]
    lo, hi = min(zs), max(zs)

    def pick(co, n, poly):
        t = (co.z - lo) / max(0.001, hi - lo)
        worn = max(0.0, t - 0.55) * 1.6 + max(0.0, 0.25 * noise.noise(poly.center * 9.0))
        return base.lerp(edge, min(1.0, worn)), glow
    colour(ob, pick)
    return ob


def back_plate(name, z0, z1, width, depth, r0, r1, keel, point, columns=9, rows=5, ragged=0.0):
    """Armour over the back (+Y) of a bone: an arch with a keel, running out in a point."""
    out = []
    for j in range(rows + 1):
        t = j / rows
        r = r0 + (r1 - r0) * t
        row = []
        for i in range(columns):
            s = i / (columns - 1) * 2.0 - 1.0
            a = s * width
            mid = 1.0 - abs(s)
            lift = r * (1.0 + 0.10 * math.sin(t * math.pi)) + keel * mid ** 3 * (0.35 + t) + 0.035 * t
            z = z0 + (z1 - z0) * t + point * t * (mid - 0.45) + ragged * t * noise.noise(Vector((s * 5, z1 * 7, 1)))
            row.append(Vector((math.sin(a) * lift, math.cos(a) * lift * depth, z)))
        out.append(row)
    return grid(out, 0.028, name, PLATE, PLATE_EDGE)


def spike(name, at, way, length, radius, bend, sides=6, steps=6, flat=1.0, base=None, tip=None):
    """A horn or a claw: a cone that bends."""
    way = Vector(way).normalized()
    bend = Vector(bend)
    side = way.cross(Vector((1, 0, 0)) if abs(way.x) < 0.9 else Vector((0, 1, 0))).normalized()
    other = way.cross(side).normalized()
    bm = bmesh.new()
    rings = []
    for j in range(steps):
        t = j / steps
        middle = Vector(at) + way * length * t + bend * length * t * t
        r = radius * (1.0 - t) ** 0.8 * (1.0 + 0.12 * math.sin(t * 20.0))
        rings.append([bm.verts.new(middle + (side * math.cos(a) * flat + other * math.sin(a)) * r)
                      for a in [math.tau * k / sides for k in range(sides)]])
    top = bm.verts.new(Vector(at) + way * length + bend * length)
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    for k in range(sides):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % sides], top))
    bm.faces.new(rings[0])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name); bm.to_mesh(mesh); bm.free()
    ob = bpy.data.objects.new(name, mesh); bpy.context.collection.objects.link(ob)
    foot = Vector(at)
    lo, hi = base or CLAW, tip or CLAW_TIP
    colour(ob, lambda co, n, poly: (lo.lerp(hi, min(1.0, ((co - foot).length / length) ** 2.2)), 0.0))
    return ob


def join(name, parts, joint, parent, turn=(0, 0, 0)):
    with bpy.context.temp_override(active_object=parts[0], selected_editable_objects=parts, selected_objects=parts):
        bpy.ops.object.join()
    ob = parts[0]
    ob.name = name
    ob.data.name = name
    ob.data.materials.clear()
    ob.data.materials.append(SKIN)
    ob.parent = parent
    ob.location = joint
    ob.rotation_euler = turn
    return ob


SKIN = bpy.data.materials.new("demon_hand")


def bone(name, length, r, joint, parent, turn=(0, 0, 0), last=False, claw=0.5, tris=460):
    """One bone of a finger: a big knuckle, a lean shaft, armour on its back; the last carries the claw."""
    def fill(bm):
        ball(bm, (0, 0.012, 0), (r * 1.22, r * 1.18, r * 1.18))
        limb(bm, (0, 0, 0), (0, 0.01, length * 0.5), r * 0.98, r * 0.70)
        limb(bm, (0, 0.01, length * 0.5), (0, 0, length), r * 0.70, r * (0.80 if last else 0.9))
        # The pad on the side of the palm, and two sinews.
        ball(bm, (0, -r * 0.55, length * 0.46), (r * 0.66, r * 0.52, length * 0.30))
        for s in (-1, 1):
            limb(bm, (s * r * 0.62, -r * 0.30, 0), (s * r * 0.45, -r * 0.18, length * 0.95), r * 0.26, r * 0.22)
    skin = flesh(name, fill, tris, r * 0.13, r * 0.13)
    knuckle = lambda co: 0.95 - co.z / length * 1.3 if co.z > 0 else 0.95
    colour(skin, hide_colour(r * 1.15, lambda co: max(0.22, knuckle(co))))
    parts = [skin]
    parts.append(back_plate(name + "p", r * 0.35, length * (0.80 if last else 0.90), 1.25, 1.0, r * 1.12, r * 1.02, r * 0.55, r * 1.3))
    parts.append(spike(name + "k", (0, r * 1.0, r * 0.1), (0, 1, 0.25), r * 1.9, r * 0.42, (0, -0.1, 0.45), base=PLATE, tip=PLATE_EDGE))
    if last:
        parts.append(spike(name + "c", (0, 0, length * 0.86), (0, 0.18, 1), claw, r * 0.92, (0, -0.55, -0.06), sides=7, steps=9, flat=0.8))
    return join(name, parts, joint, parent, turn)


# The arm, from its joint (the wrist) down.
def arm_fill(bm):
    limb(bm, (0, 0, 0.02), (0, 0, -0.8), 0.27, 0.33, 0.82)
    limb(bm, (0, 0, -0.8), (0, 0.02, -3.0), 0.40, 0.56, 0.9)
    for x, y in ((-0.2, -0.16), (0.0, -0.24), (0.2, -0.16)):
        limb(bm, (x, y, 0.1), (x * 1.9, y * 1.7, -1.5), 0.055, 0.11)
    limb(bm, (0.24, 0.05, -0.5), (0.38, 0.05, -2.2), 0.12, 0.24)
    limb(bm, (-0.24, 0.05, -0.5), (-0.38, 0.05, -2.2), 0.12, 0.24)


arm = flesh("Arm", arm_fill, 1500, 0.035, 0.035)
colour(arm, hide_colour(0.5, lambda co: 0.25 + 0.75 * max(0.0, min(1.0, (-co.z - 0.6) / 1.8))))
arm_parts = [arm]
for i in range(4):
    top = -0.10 - i * 0.62
    size = 0.33 + i * 0.075
    # Bands that overlap toward the hand, each flaring at its top edge.
    arm_parts.append(back_plate("band%d" % i, top - 0.80, top, 1.45, 0.92, size + 0.08, size + 0.06, 0.10, 0.34, 11, 5, 0.12))
    arm_parts.append(spike("horn%d" % i, (0, size * 0.98, top - 0.18), (0, 1, 0.5), 0.40 + i * 0.09, 0.10 + i * 0.015, (0, -0.15, 0.55), base=PLATE, tip=PLATE_EDGE))
    for s in (-1, 1):
        arm_parts.append(spike("side%d%d" % (i, s), (s * size * 0.92, size * 0.35, top - 0.34), (s, 0.35, 0.35), 0.26 + i * 0.05, 0.07, (-s * 0.1, 0, 0.5), base=PLATE, tip=PLATE_EDGE))
arm = join("Arm", arm_parts, (0, 0, 0), None)

# The palm: heel, the ball of the thumb, sinews to each finger.
ROOTS = [(0.385, 0.93, -0.13), (0.135, 1.02, -0.04), (-0.125, 0.98, 0.05), (-0.365, 0.86, 0.16)]


def palm_fill(bm):
    ball(bm, (0, 0, 0.05), (0.27, 0.20, 0.24))
    for x, z, _ in ROOTS:
        limb(bm, (x * 0.45, 0.02, 0.1), (x, 0.03, z), 0.17, 0.145, 0.95)
        limb(bm, (x * 0.35, 0.15, 0.1), (x, 0.13, z), 0.035, 0.05)
    ball(bm, (0.27, -0.13, 0.33), (0.17, 0.14, 0.29), Matrix.Rotation(0.45, 4, "Y"))
    ball(bm, (-0.29, -0.11, 0.36), (0.14, 0.12, 0.30))
    for x, z, _ in ROOTS:
        ball(bm, (x * 0.97, -0.10, z - 0.10), (0.125, 0.09, 0.11))


palm = flesh("Palm", palm_fill, 1900, 0.024, 0.022)


def palm_glow(co):
    middle = math.hypot(co.x * 1.0, (co.z - 0.55))
    return 0.25 + (1.1 - middle * 1.7 if co.y < 0 else 0.0)


colour(palm, hide_colour(0.42, palm_glow))
palm_parts = [palm]
# Three plates down the back of the hand, and a horn over each knuckle.
for i, (z0, z1, r) in enumerate([(0.42, 0.90, 0.46), (0.16, 0.62, 0.43), (-0.10, 0.34, 0.37)]):
    palm_parts.append(back_plate("shell%d" % i, z0, z1, 1.05, 0.50, r, r * 1.03, 0.12, 0.26, 11, 5, 0.10))
for x, z, _ in ROOTS:
    palm_parts.append(spike("knuckle", (x, 0.13, z - 0.03), (x * 0.3, 1, 0.45), 0.36, 0.085, (0, -0.1, 0.45), base=PLATE, tip=PLATE_EDGE))
palm = join("Palm", palm_parts, (0, 0, 0.12), arm)

LENGTHS = [(0.60, 0.44, 0.32), (0.68, 0.50, 0.35), (0.63, 0.46, 0.33), (0.50, 0.36, 0.28)]
WIDTHS = [0.125, 0.132, 0.125, 0.108]
for i, (x, z, lean) in enumerate(ROOTS):
    r = WIDTHS[i]
    a, b, c = LENGTHS[i]
    one = bone("Finger%dA" % (i + 1), a, r, (x, 0.03, z), palm, (0, -lean, 0))
    two = bone("Finger%dB" % (i + 1), b, r * 0.88, (0, 0, a), one)
    bone("Finger%dC" % (i + 1), c, r * 0.76, (0, 0, b), two, last=True, claw=0.74 - 0.05 * abs(i - 1))
# The thumb grows from the heel, turned to face the fingers.
one = bone("ThumbA", 0.46, 0.155, (0.27, -0.06, 0.16), palm, (0.35, 0.80, -0.9))
two = bone("ThumbB", 0.44, 0.13, (0, 0, 0.46), one)
bone("ThumbC", 0.32, 0.112, (0, 0, 0.44), two, last=True, claw=0.68)

print("TRIS", sum(len(p.vertices) - 2 for ob in bpy.data.objects if ob.type == "MESH" for p in ob.data.polygons))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "demon_hand.glb"), export_format="GLB", export_yup=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_normals=True)

# Cracks that repeat without a seam: bright where two cells meet, wandering a little.
N = 512
rng = np.random.default_rng(11)
K = 7
seeds = np.array([[(i + 0.15 + 0.7 * rng.random()) / K, (j + 0.15 + 0.7 * rng.random()) / K] for i in range(K) for j in range(K)])
u, v = np.meshgrid(np.arange(N) / N, np.arange(N) / N)
warp = lambda p, q, k: 0.012 * np.sin(math.tau * (3 * p + k)) + 0.007 * np.sin(math.tau * (8 * q + 2 * k)) + 0.004 * np.sin(math.tau * (19 * p + 13 * q))
uu, vv = u + warp(v, u, 0.1), v + warp(u, v, 0.6)
first = np.full((N, N), 9.0); second = np.full((N, N), 9.0)
for sx, sy in seeds:
    dx = np.abs(uu - sx) % 1.0; dy = np.abs(vv - sy) % 1.0
    d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
    second = np.where(d < first, first, np.minimum(second, d)); first = np.minimum(first, d)
gap = second - first
# They open wide in places and close up in others.
wave = lambda a, b, k: np.sin(math.tau * (a * u + b * v + k))
wide = np.clip(0.5 + 0.34 * wave(1, 2, 0.1) + 0.3 * wave(3, -1, 0.4) + 0.26 * wave(-2, 4, 0.7) + 0.2 * wave(5, 3, 0.2), 0.0, 1.0)
line = np.clip(1.0 - gap / (0.002 + 0.026 * wide), 0, 1) ** 0.7 * np.clip(wide * 2.4, 0, 1)
halo = np.exp(-gap * 20.0) * wide
pixels = np.ones((N, N, 4), dtype=np.float32)
pixels[..., 0] = line; pixels[..., 1] = halo; pixels[..., 2] = 0.0
image = bpy.data.images.new("cracks", N, N)
image.colorspace_settings.name = "Non-Color"
image.pixels = pixels.ravel()
image.filepath_raw = os.path.join(OUT, "demon_hand_cracks.png"); image.file_format = "PNG"; image.save()

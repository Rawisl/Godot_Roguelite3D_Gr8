"""Chunky flat-shaded parts made of plain shapes, for tools/art/build_inferno_monsters.py.

Each face gets one flat colour, painted into the vertices, and each shape hangs on one bone: one
stone material and two that glow.
"""
import numpy as np

from glb_tools import Glb

# name: (base colour, emissive) as linear factors. Stone takes its colour from the vertices.
# Stone comes last: Godot 4.7 leaves the vertex colours off a mesh's first surface.
MATERIALS = {
    "lava": ([0.12, 0.02, 0.0], [1.0, 0.23, 0.01]),
    "eye": ([0.2, 0.1, 0.0], [1.0, 0.68, 0.06]),
    "stone": ([1.0, 1.0, 1.0], None),
}


def linear(code):
    c = np.array([int(code[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def material_entry(name):
    base, glow = MATERIALS[name]
    entry = {"name": name, "pbrMetallicRoughness": {
        "baseColorFactor": base + [1.0], "metallicFactor": 0.0, "roughnessFactor": 1.0}}
    if glow:
        entry["emissiveFactor"] = glow
    return entry


def icosahedron(detail):
    t = (1 + 5 ** 0.5) / 2
    points = [np.array(p, float) for p in
              [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t),
               (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]]
    points = [p / np.linalg.norm(p) for p in points]
    faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2),
             (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5),
             (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(detail):
        middles = {}

        def middle(a, b):
            key = (min(a, b), max(a, b))
            if key not in middles:
                p = points[a] + points[b]
                points.append(p / np.linalg.norm(p))
                middles[key] = len(points) - 1
            return middles[key]

        finer = []
        for a, b, c in faces:
            ab, bc, ca = middle(a, b), middle(b, c), middle(c, a)
            finer += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        faces = finer
    return np.array(points), faces


class Sculpt:
    def __init__(self, seed=7):
        self.bones = []
        self.faces = []  # (triangle 3x3, material, colour, bone index)
        self.random = np.random.default_rng(seed)

    def bone(self, name, parent, at):
        self.bones.append((name, parent, np.array(at, float)))

    def _face(self, bone, triangle, material, colour, inside=None):
        a, b, c = (np.array(p, float) for p in triangle)
        normal = np.cross(b - a, c - a)
        length = np.linalg.norm(normal)
        if length < 1e-9:
            return
        if inside is not None and normal @ ((a + b + c) / 3 - inside) < 0:
            b, c = c, b
            normal = -normal
        shade = 1.0
        if material == "stone":
            # A little lighter on top and uneven face to face, so the facets read.
            shade = (0.82 + 0.2 * (normal[1] / length + 1) / 2) * self.random.uniform(0.93, 1.07)
        names = [n for n, _, _ in self.bones]
        self.faces.append((np.array([a, b, c]), material, linear(colour) * shade, names.index(bone)))

    def blob(self, bone, centre, radii, colour="ffffff", material="stone", detail=1, rough=0.08):
        """A faceted boulder."""
        points, faces = icosahedron(detail)
        points = points * (1 + self.random.uniform(-rough, rough, len(points)))[:, None]
        points = points * np.array(radii, float) + centre
        for face in faces:
            self._face(bone, points[list(face)], material, colour, np.array(centre, float))

    def limb(self, bone, start, end, radius, end_radius, colour="ffffff", material="stone", sides=6):
        """A tapered prism from start to end, closed at both ends."""
        start, end = np.array(start, float), np.array(end, float)
        along = (end - start) / np.linalg.norm(end - start)
        other = np.array([0.0, 1, 0]) if abs(along[1]) < 0.9 else np.array([1.0, 0, 0])
        u = np.cross(along, other)
        u /= np.linalg.norm(u)
        v = np.cross(along, u)
        turns = np.arange(sides) / sides * np.pi * 2
        ring = np.cos(turns)[:, None] * u + np.sin(turns)[:, None] * v
        low = start + ring * radius
        high = end + ring * end_radius
        middle = (start + end) / 2
        for i in range(sides):
            j = (i + 1) % sides
            self._face(bone, (low[i], low[j], high[j]), material, colour, middle)
            self._face(bone, (low[i], high[j], high[i]), material, colour, middle)
            self._face(bone, (start, low[i], low[j]), material, colour, middle)
            self._face(bone, (end, high[i], high[j]), material, colour, middle)

    def spike(self, bone, base, tip, radius, colour="ffffff", material="stone", sides=4):
        self.limb(bone, base, tip, radius, radius * 0.04, colour, material, sides)

    def sheet(self, bone, points, colour, material="stone"):
        """A thin membrane, seen from both sides."""
        for i in range(1, len(points) - 1):
            self._face(bone, (points[0], points[i], points[i + 1]), material, colour)
            self._face(bone, (points[0], points[i + 1], points[i]), material, colour)

    def triangles(self, bone, triangles, colour, material="stone"):
        """Faces taken from another model; colour may be a function of the face's middle."""
        for triangle in triangles:
            code = colour(np.mean(triangle, axis=0)) if callable(colour) else colour
            self._face(bone, triangle, material, code)

    def glb(self):
        glb = Glb.empty()
        names = [n for n, _, _ in self.bones]
        nodes = []
        for name, parent, at in self.bones:
            base = self.bones[names.index(parent)][2] if parent else np.zeros(3)
            nodes.append({"name": name, "translation": (at - base).tolist()})
        for i, (_, parent, _) in enumerate(self.bones):
            if parent:
                nodes[names.index(parent)].setdefault("children", []).append(i)
        binds = []
        for _, _, at in self.bones:
            m = np.eye(4)
            m[:3, 3] = -at
            binds.append(m.T.ravel())

        primitives = []
        for material in MATERIALS:
            faces = [f for f in self.faces if f[1] == material]
            if not faces:
                continue
            positions = np.vstack([f[0] for f in faces])
            normals = []
            for triangle, _, _, _ in faces:
                n = np.cross(triangle[1] - triangle[0], triangle[2] - triangle[0])
                normals += [n / np.linalg.norm(n)] * 3
            joints = np.zeros((len(positions), 4))
            joints[:, 0] = np.repeat([f[3] for f in faces], 3)
            weights = np.zeros((len(positions), 4))
            weights[:, 0] = 1
            attributes = {"POSITION": glb.add(positions, 5126, "VEC3", True),
                          "NORMAL": glb.add(normals, 5126, "VEC3"),
                          "JOINTS_0": glb.add(joints, 5123, "VEC4"),
                          "WEIGHTS_0": glb.add(weights, 5126, "VEC4")}
            # White on the glowing ones: Godot wants every surface of the mesh to carry colours, or
            # the stone's are ignored.
            colours = np.repeat([np.r_[np.clip(f[2], 0, 1), 1.0] if material == "stone" else np.ones(4)
                                 for f in faces], 3, axis=0)
            attributes["COLOR_0"] = glb.add(colours, 5126, "VEC4")
            glb.g["materials"].append(material_entry(material))
            primitives.append({"attributes": attributes, "material": len(glb.g["materials"]) - 1})

        nodes.append({"name": "body_mesh", "mesh": 0, "skin": 0})
        glb.g["nodes"] = nodes
        glb.g["meshes"] = [{"name": "body_mesh", "primitives": primitives}]
        glb.g["skins"] = [{"joints": list(range(len(self.bones))), "skeleton": 0,
                           "inverseBindMatrices": glb.add(binds, 5126, "MAT4")}]
        glb.g["scenes"] = [{"nodes": [0, len(nodes) - 1]}]
        return glb

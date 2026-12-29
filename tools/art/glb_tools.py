"""Just enough of glTF 2.0 binary for tools/art/build_inferno_monsters.py: reading a .glb, posing
and skinning it, and writing it back with only the data still in use.

Needs numpy.
"""
import json
import struct

import numpy as np

TYPES = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
SIZES = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Glb:
    def __init__(self, path):
        data = open(path, "rb").read()
        length = struct.unpack("<I", data[12:16])[0]
        self.g = json.loads(data[20:20 + length])
        self.bin = bytes(data[20 + length + 8:])
        # Accessors made in memory, by index; they take the place of data in the file.
        self.fresh = {}
        # Image bytes replaced or added, by image index.
        self.images = {}

    @classmethod
    def empty(cls):
        """A file with nothing in it, to be filled by hand."""
        glb = cls.__new__(cls)
        glb.g = {"asset": {"version": "2.0"}, "nodes": [], "meshes": [], "materials": [], "accessors": [],
                 "scenes": [{"nodes": []}], "scene": 0}
        glb.bin = b""
        glb.fresh = {}
        glb.images = {}
        return glb

    # ---- data
    def acc(self, index):
        if index in self.fresh:
            return self.fresh[index]
        a = self.g["accessors"][index]
        view = self.g["bufferViews"][a["bufferView"]]
        kind = TYPES[a["componentType"]]
        size = struct.calcsize(kind)
        count = SIZES[a["type"]]
        stride = view.get("byteStride") or size * count
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        raw = np.frombuffer(self.bin[start:start + stride * (a["count"] - 1) + size * count], np.uint8)
        picks = (np.arange(a["count"])[:, None] * stride + np.arange(size * count)[None, :]).ravel()
        return np.frombuffer(raw[picks].tobytes(), np.dtype("<" + kind)).reshape(a["count"], count)

    def floats(self, index):
        a = self.g["accessors"][index]
        out = self.acc(index)
        if a.get("normalized"):
            return out.astype(float) / np.iinfo(out.dtype).max
        return out.astype(float)

    def add(self, array, component, kind, bounds=False):
        array = np.asarray(array).astype("<" + TYPES[component]).reshape(-1, SIZES[kind])
        a = {"componentType": component, "type": kind, "count": len(array)}
        if bounds:
            a["min"] = array.min(0).tolist()
            a["max"] = array.max(0).tolist()
        self.g.setdefault("accessors", []).append(a)
        self.fresh[len(self.g["accessors"]) - 1] = array
        return len(self.g["accessors"]) - 1

    def image(self, index):
        if index in self.images:
            return self.images[index]
        view = self.g["bufferViews"][self.g["images"][index]["bufferView"]]
        start = view.get("byteOffset", 0)
        return self.bin[start:start + view["byteLength"]]

    # ---- transforms
    def parents(self):
        out = {}
        for i, node in enumerate(self.g["nodes"]):
            for child in node.get("children", []):
                out[child] = i
        return out

    def use_trs(self):
        """Animated nodes cannot hold a matrix, so every matrix becomes translation, rotation, scale."""
        for i, node in enumerate(self.g["nodes"]):
            if "matrix" in node:
                t, q, s = self.trs(i)
                del node["matrix"]
                node["translation"], node["rotation"], node["scale"] = t.tolist(), q.tolist(), s.tolist()

    def trs(self, index):
        node = self.g["nodes"][index]
        if "matrix" in node:
            m = np.array(node["matrix"], float).reshape(4, 4).T
            s = np.linalg.norm(m[:3, :3], axis=0)
            if np.linalg.det(m[:3, :3]) < 0:
                s[0] = -s[0]
            return m[:3, 3].copy(), mat_quat(m[:3, :3] / s), s
        return (np.array(node.get("translation", [0, 0, 0]), float),
                np.array(node.get("rotation", [0, 0, 0, 1]), float),
                np.array(node.get("scale", [1, 1, 1]), float))

    def channels(self, animation):
        out = {}
        a = self.g["animations"][animation]
        for channel in a["channels"]:
            node = channel["target"].get("node")
            path = channel["target"]["path"]
            if node is None:
                continue
            sampler = a["samplers"][channel["sampler"]]
            times = self.floats(sampler["input"])[:, 0]
            values = self.floats(sampler["output"])
            mode = sampler.get("interpolation", "LINEAR")
            if mode == "CUBICSPLINE":
                values = values[1::3]
            if path == "weights":
                values = values.reshape(len(times), -1)
            out[(node, path)] = (times, values, mode)
        return out

    def pose(self, channels=None, time=0.0):
        """The local (translation, rotation, scale) of every node."""
        out = []
        for i in range(len(self.g["nodes"])):
            t, q, s = self.trs(i)
            if channels:
                if (i, "translation") in channels:
                    t = sample(*channels[(i, "translation")], time)
                if (i, "rotation") in channels:
                    q = sample(*channels[(i, "rotation")], time, True)
                if (i, "scale") in channels:
                    s = sample(*channels[(i, "scale")], time)
            out.append((t, q, s))
        return out

    def worlds(self, pose):
        parents = self.parents()
        done = {}

        def get(i):
            if i not in done:
                m = compose(*pose[i])
                done[i] = get(parents[i]) @ m if i in parents else m
            return done[i]

        return [get(i) for i in range(len(self.g["nodes"]))]

    def points(self, pose):
        """Every vertex as posed, per primitive: (node, primitive, N x 3)."""
        worlds = self.worlds(pose)
        out = []
        for ni, node in enumerate(self.g["nodes"]):
            if "mesh" not in node:
                continue
            for pi, primitive in enumerate(self.g["meshes"][node["mesh"]]["primitives"]):
                v = self.floats(primitive["attributes"]["POSITION"])
                h = np.c_[v, np.ones(len(v))]
                if "skin" in node:
                    skin = self.g["skins"][node["skin"]]
                    binds = self.floats(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
                    joints = np.array([worlds[j] @ binds[k] for k, j in enumerate(skin["joints"])])
                    picks = self.acc(primitive["attributes"]["JOINTS_0"]).astype(int)
                    weights = self.floats(primitive["attributes"]["WEIGHTS_0"])
                    if weights.max() > 1.5:
                        weights = weights / (255 if weights.max() <= 255 else 65535)
                    p = sum(np.einsum("nij,nj->ni", joints[picks[:, k]], h) * weights[:, k:k + 1] for k in range(4))
                else:
                    p = h @ worlds[ni].T
                out.append((ni, pi, p[:, :3]))
        return out

    # ---- writing
    def save(self, path):
        g = self.g
        chunk = bytearray()
        views = []
        accessors = []
        moved = {}

        def view(data, target=None):
            while len(chunk) % 4:
                chunk.append(0)
            entry = {"buffer": 0, "byteOffset": len(chunk), "byteLength": len(data)}
            if target:
                entry["target"] = target
            chunk.extend(data)
            views.append(entry)
            return len(views) - 1

        def keep(index, target=None):
            if index not in moved:
                a = dict(g["accessors"][index])
                data = self.acc(index)
                count = SIZES[a["type"]]
                width = struct.calcsize(TYPES[a["componentType"]]) * count
                a.pop("byteOffset", None)
                a.pop("sparse", None)
                # Vertex attributes must start every element on four bytes.
                if target == 34962 and width % 4:
                    padded = (width + 3) // 4 * 4
                    raw = np.frombuffer(data.tobytes(), np.uint8).reshape(len(data), width)
                    out = np.zeros((len(data), padded), np.uint8)
                    out[:, :width] = raw
                    a["bufferView"] = view(out.tobytes(), target)
                    views[a["bufferView"]]["byteStride"] = padded
                else:
                    a["bufferView"] = view(data.tobytes(), target)
                moved[index] = len(accessors)
                accessors.append(a)
            return moved[index]

        images = [self.image(i) for i in range(len(g.get("images", [])))]
        for mesh in g.get("meshes", []):
            for primitive in mesh["primitives"]:
                primitive["attributes"] = {k: keep(v, 34962) for k, v in primitive["attributes"].items()}
                if "targets" in primitive:
                    primitive["targets"] = [{k: keep(v, 34962) for k, v in t.items()} for t in primitive["targets"]]
                if "indices" in primitive:
                    primitive["indices"] = keep(primitive["indices"], 34963)
        for skin in g.get("skins", []):
            skin["inverseBindMatrices"] = keep(skin["inverseBindMatrices"])
        for animation in g.get("animations", []):
            for sampler in animation["samplers"]:
                sampler["input"] = keep(sampler["input"])
                sampler["output"] = keep(sampler["output"])
        for i, data in enumerate(images):
            g["images"][i] = {"bufferView": view(data), "name": g["images"][i].get("name", "image%d" % i),
                              "mimeType": "image/png" if data[:4] == b"\x89PNG" else "image/jpeg"}
        g["accessors"] = accessors
        g["bufferViews"] = views
        g["buffers"] = [{"byteLength": len(chunk)}]
        head = json.dumps(g, separators=(",", ":")).encode()
        head += b" " * (-len(head) % 4)
        chunk.extend(b"\0" * (-len(chunk) % 4))
        with open(path, "wb") as out:
            out.write(struct.pack("<III", 0x46546C67, 2, 28 + len(head) + len(chunk)))
            out.write(struct.pack("<II", len(head), 0x4E4F534A) + head)
            out.write(struct.pack("<II", len(chunk), 0x004E4942) + bytes(chunk))


def sample(times, values, mode, time, quat=False):
    if time <= times[0]:
        return values[0]
    if time >= times[-1]:
        return values[-1]
    i = int(np.searchsorted(times, time, "right")) - 1
    if mode == "STEP":
        return values[i]
    f = (time - times[i]) / (times[i + 1] - times[i])
    a, b = values[i], values[i + 1]
    if quat:
        return slerp(a, b, f)
    return a + (b - a) * f


def slerp(a, b, f):
    if np.dot(a, b) < 0:
        b = -b
    out = a + (b - a) * f
    return out / np.linalg.norm(out)


def quat_mul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return np.array([aw * bx + ax * bw + ay * bz - az * by,
                     aw * by - ax * bz + ay * bw + az * bx,
                     aw * bz + ax * by - ay * bx + az * bw,
                     aw * bw - ax * bx - ay * by - az * bz])


def axis_quat(axis, degrees):
    half = np.radians(degrees) / 2
    v = np.zeros(3)
    v["xyz".index(axis)] = np.sin(half)
    return np.array([v[0], v[1], v[2], np.cos(half)])


def quat_mat(q):
    x, y, z, w = q / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def mat_quat(m):
    w = np.sqrt(max(0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    x = np.sqrt(max(0, 1 + m[0, 0] - m[1, 1] - m[2, 2])) / 2
    y = np.sqrt(max(0, 1 - m[0, 0] + m[1, 1] - m[2, 2])) / 2
    z = np.sqrt(max(0, 1 - m[0, 0] - m[1, 1] + m[2, 2])) / 2
    x = np.copysign(x, m[2, 1] - m[1, 2])
    y = np.copysign(y, m[0, 2] - m[2, 0])
    z = np.copysign(z, m[1, 0] - m[0, 1])
    q = np.array([x, y, z, w])
    return q / np.linalg.norm(q)


def compose(t, q, s):
    m = np.eye(4)
    m[:3, :3] = quat_mat(q) * s
    m[:3, 3] = t
    return m

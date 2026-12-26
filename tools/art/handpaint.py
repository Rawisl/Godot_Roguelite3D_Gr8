"""Paints a rigged model a new texture by hand-painting rules, for tools/art/build_inferno_monsters.py.

The model keeps its mesh, bones and animations. Every triangle is laid out in a new square picture
and each pixel is coloured from where it sits on the model: the brush gives the colour of its zone,
then the same finish goes over all of it (darker in the hollows, a light line along sharp edges),
which is what makes flat low-poly shapes read as painted.
"""
from types import SimpleNamespace

import numpy as np

PAD = 3


def srgb(code):
    return np.array([int(code[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def grad(stops, value):
    """Colours along [(position, hex), ...] for an array of positions."""
    at = [p for p, _ in stops]
    colours = np.array([srgb(c) for _, c in stops])
    return np.stack([np.interp(value, at, colours[:, k]) for k in range(3)], -1)


def mix(a, b, amount):
    return a + (b - a) * np.clip(amount, 0, 1)[..., None]


def _hash(cells, seed):
    n = cells @ np.array([374761393, 668265263, 1274126177]) + seed * 1442695041
    n = (n ^ (n >> 13)) * 1103515245
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def noise(points, size, seed=1):
    """Smooth blotches about `size` across, 0..1."""
    q = points / size
    base = np.floor(q).astype(np.int64)
    f = q - base
    f = f * f * (3 - 2 * f)
    out = 0
    for corner in np.ndindex(2, 2, 2):
        weight = np.prod(np.where(corner, f, 1 - f), axis=1)
        out = out + _hash(base + corner, seed) * weight
    return out


def cells(points, size, seed=3):
    """Voronoi cells about `size` across: (gap to the cell's border in cell sizes, offset from the
    cell's centre in cell sizes, a random number per cell)."""
    q = points / size
    base = np.floor(q).astype(np.int64)
    first = np.full(len(points), 9.0)
    second = np.full(len(points), 9.0)
    offset = np.zeros((len(points), 3))
    pick = np.zeros(len(points))
    for step in np.ndindex(3, 3, 3):
        cell = base + np.array(step) - 1
        centre = cell + np.stack([_hash(cell, seed + k) for k in range(3)], 1)
        away = q - centre
        far = np.linalg.norm(away, axis=1)
        nearer = far < first
        second = np.where(nearer, first, np.minimum(second, far))
        first = np.where(nearer, far, first)
        offset[nearer] = away[nearer]
        pick[nearer] = _hash(cell, seed + 7)[nearer]
    return second - first, offset, pick


def spread(points, count):
    """`count` of the points, as far apart from each other as they can be."""
    chosen = [int(points[:, 1].argmax())]
    far = np.linalg.norm(points - points[chosen[0]], axis=1)
    while len(chosen) < min(count, len(points)):
        chosen.append(int(far.argmax()))
        far = np.minimum(far, np.linalg.norm(points - points[chosen[-1]], axis=1))
    return points[chosen]


def nearest(points, targets, chunk=40000):
    """For each point, the distance to the closest target."""
    out = np.full(len(points), np.inf)
    if not len(targets):
        return out
    for i in range(0, len(points), chunk):
        part = points[i:i + chunk]
        out[i:i + chunk] = np.sqrt(((part[:, None, :] - targets[None, :, :]) ** 2).sum(2).min(1))
    return out


def stick_eyes(triangles, starts, ahead, long, tall, out=0.3):
    """A small raised diamond where a ray from each start (towards the model's middle plane along
    the given way) first meets the model. starts is [(point, way), ...]."""
    edge1, edge2 = triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0]
    eyes = []
    for start, way in starts:
        start, way = np.array(start, float), np.array(way, float)
        h = np.cross(way, edge2)
        det = (edge1 * h).sum(1)
        det = np.where(np.abs(det) < 1e-12, 1e-12, det)
        offset = start - triangles[:, 0]
        u = (offset * h).sum(1) / det
        q = np.cross(offset, edge1)
        v = (q @ way) / det
        far = (edge2 * q).sum(1) / det
        hit = np.where((u >= 0) & (v >= 0) & (u + v <= 1) & (far > 0))[0]
        if not len(hit):
            raise SystemExit("no face where an eye goes, at %s" % start)
        face = hit[far[hit].argmin()]
        at = start + way * far[face]
        normal = np.cross(edge1[face], edge2[face])
        normal /= np.linalg.norm(normal)
        if normal @ way > 0:
            normal = -normal
        forward = np.array(ahead, float)
        forward -= normal * (forward @ normal)
        forward /= np.linalg.norm(forward)
        up = np.cross(normal, forward)
        rim = [at + forward * long, at + up * tall, at - forward * long, at - up * tall]
        tip = at + normal * tall * (1 + out)
        parts = []
        for k in range(4):
            a, b = rim[k], rim[(k + 1) % 4]
            if np.cross(a - tip, b - tip) @ normal < 0:
                a, b = b, a
            parts.append(np.array([tip, a, b]))
        eyes.append(SimpleNamespace(at=at, forward=forward, triangles=parts))
    return eyes


# ---------------------------------------------------------------- what the shape itself says
def _shade(triangles, scale):
    """Per corner of every face, how open it is to the sky around it (1 open, 0 shut in)."""
    keys = np.round(triangles.reshape(-1, 3) / (scale * 1e-4)).astype(np.int64)
    _, first, which = np.unique(keys, axis=0, return_index=True, return_inverse=True)
    points = triangles.reshape(-1, 3)[first]
    face_normals = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
    normals = np.zeros_like(points)
    np.add.at(normals, which, np.repeat(face_normals, 3, axis=0))
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)

    random = np.random.default_rng(5)
    rays = random.normal(size=(40, 3))
    rays /= np.linalg.norm(rays, axis=1, keepdims=True)
    a = triangles[:, 0]
    edge1, edge2 = triangles[:, 1] - a, triangles[:, 2] - a
    reach = scale * 0.16
    hits = np.zeros(len(points))
    starts = points + normals * scale * 0.004
    for ray in rays:
        for way, mine in ((ray, normals @ ray >= 0), (-ray, normals @ ray < 0)):
            index = np.where(mine)[0]
            if not len(index):
                continue
            h = np.cross(way, edge2)
            det = (edge1 * h).sum(1)
            good = np.abs(det) > 1e-12
            inv = 1.0 / np.where(good, det, 1.0)
            for i in range(0, len(index), 600):
                part = index[i:i + 600]
                offset = starts[part][:, None, :] - a[None]
                u = (offset * h).sum(2) * inv
                q = np.cross(offset, edge1[None])
                v = (q @ way) * inv
                far = (q * edge2[None]).sum(2) * inv
                hit = good & (u >= 0) & (v >= 0) & (u + v <= 1) & (far > 0) & (far < reach)
                hits[part] += hit.any(1)
    open_to = 1 - hits / len(rays)
    return open_to[which].reshape(-1, 3)


def _edges(triangles, scale):
    """The sharp edges of every face: [(start, end, +1 for a ridge or -1 for a crease), ...]."""
    keys = np.round(triangles / (scale * 1e-4)).astype(np.int64)
    normals = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)
    shared = {}
    for f in range(len(triangles)):
        for k in range(3):
            a, b = tuple(keys[f, k]), tuple(keys[f, (k + 1) % 3])
            shared.setdefault((min(a, b), max(a, b)), []).append((f, k))
    out = [[] for _ in triangles]
    for users in shared.values():
        for f, k in users:
            others = [g for g, _ in users if g != f]
            kind = 1
            if others:
                g = others[0]
                if normals[f] @ normals[g] > np.cos(np.radians(28)):
                    continue
                behind = (triangles[g].mean(0) - triangles[f, k]) @ normals[f]
                kind = 1 if behind < 0 else -1
            out[f].append((triangles[f, k], triangles[f, (k + 1) % 3], kind))
    return out


def edge_lines(edges, face, points, width):
    """Per pixel (its face and where it is on the model), how strongly it lies on a sharp edge of
    that face: (ridge, crease), 1 on the edge and 0 `width` away. edges is from _edges."""
    ridge = np.zeros(len(face))
    crease = np.zeros(len(face))
    order_by_face = np.argsort(face, kind="stable")
    starts = np.searchsorted(face[order_by_face], np.arange(len(edges) + 1))
    for f, sharp in enumerate(edges):
        mine = order_by_face[starts[f]:starts[f + 1]]
        for a, b, kind in sharp:
            along = b - a
            t = np.clip((points[mine] - a) @ along / max(along @ along, 1e-20), 0, 1)
            far = np.linalg.norm(points[mine] - a - t[:, None] * along, axis=1)
            strength = np.clip(1 - far / width, 0, 1)
            target = ridge if kind > 0 else crease
            target[mine] = np.maximum(target[mine], strength)
    return ridge, crease


# ---------------------------------------------------------------- the new picture
def _layout(triangles, order, size):
    """Lays every triangle flat in a size x size picture, all at one scale: their corners in pixels."""
    flat = np.zeros((len(triangles), 3, 2))
    for f, t in enumerate(triangles):
        lengths = [np.linalg.norm(t[(k + 1) % 3] - t[k]) for k in range(3)]
        k = int(np.argmax(lengths))
        a, b, c = t[k], t[(k + 1) % 3], t[(k + 2) % 3]
        along = (b - a) / max(lengths[k], 1e-12)
        x = (c - a) @ along
        y = np.linalg.norm(c - a - along * x)
        corners = np.array([(0, 0), (lengths[k], 0), (x, y)])
        flat[f, [k, (k + 1) % 3, (k + 2) % 3]] = corners
    sizes = flat.max(1)

    def pack(scale):
        x = y = row = 0
        places = np.zeros((len(triangles), 2))
        for f in order:
            w, h = (np.ceil(sizes[f] * scale) + 2 * PAD + 1).astype(int)
            if w > size:
                return None
            if x + w > size:
                x, y, row = 0, y + row, 0
            places[f] = (x + PAD, y + PAD)
            x, row = x + w, max(row, h)
        return places if y + row <= size else None

    low, high = 0.0, size / max(sizes.max(), 1e-12)
    for _ in range(40):
        middle = (low + high) / 2
        low, high = (middle, high) if pack(middle) is not None else (low, middle)
    return flat * low + pack(low)[:, None, :]


def _pixels(corners, size):
    """Every pixel of every triangle and a margin round it: face, weights of its corners, x, y."""
    faces, weights, xs, ys = [], [], [], []
    for f, c in enumerate(corners):
        low = np.maximum(np.floor(c.min(0)) - PAD, 0).astype(int)
        high = np.minimum(np.ceil(c.max(0)) + PAD, size - 1).astype(int)
        x, y = np.meshgrid(np.arange(low[0], high[0] + 1), np.arange(low[1], high[1] + 1))
        x, y = x.ravel(), y.ravel()
        (ax, ay), (bx, by), (cx, cy) = c
        d = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(d) < 1e-9:
            w = np.full((len(x), 3), 1 / 3)
        else:
            px, py = x + 0.5 - cx, y + 0.5 - cy
            u = ((by - cy) * px + (cx - bx) * py) / d
            v = ((cy - ay) * px + (ax - cx) * py) / d
            w = np.clip(np.stack([u, v, 1 - u - v], 1), 0, 1)
            w /= w.sum(1, keepdims=True)
        faces.append(np.full(len(x), f))
        weights.append(w)
        xs.append(x)
        ys.append(y)
    return tuple(np.concatenate(v) for v in (faces, weights, xs, ys))


def sharp_edges(triangles, scale):
    """The sharp edges of every face, for edge_lines."""
    return _edges(triangles, scale)


def soften(picture, used, radius):
    """The picture (H x W x 3, 0..1) with its fine grain and hairlines taken out (a median), its
    colours first bled past the used pixels so that nothing picks up the empty background."""
    sheet = picture.copy()
    filled = used.copy()
    for _ in range(radius + 3):
        for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
            grow = ~filled & np.roll(filled, step, axis)
            sheet[grow] = np.roll(sheet, step, axis)[grow]
            filled |= grow
    width = 2 * radius + 1
    padded = np.pad(np.round(sheet * 255).astype(np.uint8), ((radius, radius), (radius, radius), (0, 0)), "edge")
    out = np.zeros_like(sheet)
    for top in range(0, len(sheet), 64):
        rows = padded[top:top + 64 + 2 * radius]
        windows = np.lib.stride_tricks.sliding_window_view(rows, (width, width), (0, 1))
        flat = windows.reshape(*windows.shape[:3], width * width)
        out[top:top + 64] = np.partition(flat, width * width // 2, axis=-1)[..., width * width // 2] / 255.0
    return out


def atlas(uvs, size):
    """For a model that keeps its own picture: which face (of uvs, F x 3 x 2) covers each pixel, -1
    for none, and the weights of that face's corners there."""
    face = np.full((size, size), -1)
    weight = np.zeros((size, size, 3))
    for f, uv in enumerate(uvs):
        c = (uv - np.floor(uv.mean(0))) * size
        low, high = np.floor(c.min(0)).astype(int) - 1, np.ceil(c.max(0)).astype(int) + 1
        x, y = np.meshgrid(np.arange(low[0], high[0] + 1), np.arange(low[1], high[1] + 1))
        (ax, ay), (bx, by), (cx, cy) = c
        d = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(d) < 1e-9:
            continue
        px, py = x + 0.5 - cx, y + 0.5 - cy
        u = ((by - cy) * px + (cx - bx) * py) / d
        v = ((cy - ay) * px + (ax - cx) * py) / d
        w = np.stack([u, v, 1 - u - v], -1)
        inside = w.min(-1) >= -0.02
        face[y[inside] % size, x[inside] % size] = f
        weight[y[inside] % size, x[inside] % size] = np.clip(w[inside], 0, 1)
    return face, weight


def paint(glb, zone_of, brush, encode, shape=None, extra=None, picture=None, line=0.011, size=1024, clear=(), alpha=0.72, scale=None, marks=None):
    """Gives a skinned model one new material painted by rule.

    zone_of(face) names the zone of a face; a face has .index (its place among the mesh's faces),
    .at, .rel (its place in the model's box, 0..1), .high, .normal, .bone, .material (its old name)
    and .texel (samples of the old picture, when given). marks, F x 3, is a number per corner of
    those faces, given to the brush as t.mark (0 on added faces). Zones listed in `clear` stay see-through, at `alpha`.
    brush(t) colours all the pixels of zone t.zone at once: t.p, t.n, t.high, t.rel, t.near
    (distance to the glowing faces over the model's size) are arrays; it returns (colour, glow),
    glow being None for a surface that only reflects. shape(positions, weight_of) may move
    vertices; extra(triangles) returns [(triangle, zone, joint name)] to add. Zones whose names
    start with "glow" or "eye" shine and get no shading.
    """
    posed = {(ni, pi): points for ni, pi, points in glb.points(glb.pose())}
    primitives = {key: glb.g["meshes"][glb.g["nodes"][key[0]]["mesh"]]["primitives"][key[1]] for key in posed}
    skins = {key: [glb.g["nodes"][j].get("name", "") for j in glb.g["skins"][glb.g["nodes"][key[0]]["skin"]]["joints"]]
             for key in posed}
    positions = {key: glb.floats(prim["attributes"]["POSITION"]) for key, prim in primitives.items()}
    if shape:
        for key, prim in primitives.items():
            joints = glb.acc(prim["attributes"]["JOINTS_0"]).astype(int)
            weights = glb.floats(prim["attributes"]["WEIGHTS_0"])
            names = skins[key]
            positions[key] = shape(positions[key], lambda name: (weights * (joints == names.index(name))).sum(1))
            posed[key] = positions[key]
    everything = np.vstack(list(posed.values()))
    floor, top = everything.min(0), everything.max(0)
    height = top[1] - floor[1]
    # `scale` sets the grain of the brushwork for a piece cut from something bigger.
    scale = scale or (top - floor).max()

    old = glb.g.get("materials", [])
    both_sides = any(m.get("doubleSided") for m in old)
    zones, triangles, keys, data = [], [], [], []
    was = []  # per face, where it sat on the old picture
    marked = []  # per face, the caller's number at each corner
    for key, prim in primitives.items():
        points, names = posed[key], skins[key]
        joints = glb.acc(prim["attributes"]["JOINTS_0"]).astype(int)
        weights = glb.floats(prim["attributes"]["WEIGHTS_0"])
        uv = glb.floats(prim["attributes"]["TEXCOORD_0"]) if picture is not None else None
        normals = glb.floats(prim["attributes"]["NORMAL"])
        indices = (glb.acc(prim["indices"])[:, 0].astype(int) if "indices" in prim
                   else np.arange(len(points))).reshape(-1, 3)
        for triangle in indices:
            a, b, c = points[triangle]
            normal = np.cross(b - a, c - a)
            normal /= max(np.linalg.norm(normal), 1e-12)
            pull = np.zeros(len(names))
            np.add.at(pull, joints[triangle].ravel(), weights[triangle].ravel())
            texel = None
            if picture is not None:
                spots = np.array([[1, 1, 1], [4, 1, 1], [1, 4, 1], [1, 1, 4]], float)
                spots = (spots / spots.sum(1)[:, None]) @ uv[triangle]
                extent = np.array([picture.shape[1], picture.shape[0]])
                xy = np.clip((spots % 1.0) * extent, 0, extent - 1).astype(int)
                texel = picture[xy[:, 1], xy[:, 0], :3]
            middle = (a + b + c) / 3
            marked.append(np.zeros(3) if marks is None else marks[len(triangles)])
            zones.append(zone_of(SimpleNamespace(
                index=len(triangles), at=middle, rel=(middle - floor) / (top - floor), high=(middle[1] - floor[1]) / height,
                normal=normal, bone=names[pull.argmax()], texel=texel,
                material=old[prim["material"]].get("name", "") if "material" in prim else "")))
            if picture is not None:
                was.append(uv[triangle])
            triangles.append(points[triangle])
            keys.append(key)
            data.append((positions[key][triangle], normals[triangle], joints[triangle], weights[triangle]))
        if extra and key == next(iter(primitives)):
            skin = glb.g["skins"][glb.g["nodes"][key[0]]["skin"]]
            binds = glb.floats(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
            worlds = glb.worlds(glb.pose())
            for triangle, zone, bone in extra(np.array([points[t] for t in indices])):
                # Given where it shows; stored where the mesh is kept, before the bone moves it.
                at = names.index(bone)
                back = np.linalg.inv(worlds[skin["joints"][at]] @ binds[at])
                kept = triangle @ back[:3, :3].T + back[:3, 3]
                n = np.cross(kept[1] - kept[0], kept[2] - kept[0])
                joint = np.zeros((3, 4), int)
                joint[:, 0] = at
                if picture is not None:
                    was.append(np.full((3, 2), np.nan))
                marked.append(np.zeros(3))
                zones.append(zone)
                triangles.append(triangle)
                keys.append(key)
                data.append((kept, np.tile(n / np.linalg.norm(n), (3, 1)), joint,
                             np.tile([1.0, 0, 0, 0], (3, 1))))

    triangles = np.array(triangles)
    zones = np.array(zones)
    shining = np.array([z.startswith(("glow", "eye")) for z in zones])
    openness = _shade(triangles, scale)
    edges = _edges(triangles, scale)
    flat = np.cross(triangles[:, 1] - triangles[:, 0], triangles[:, 2] - triangles[:, 0])
    flat /= np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-12)

    heights = triangles[:, :, 1].mean(1)
    order = sorted(range(len(triangles)), key=lambda f: (zones[f], -heights[f]))
    corners = _layout(triangles, order, size)
    face, weight, x, y = _pixels(corners, size)
    points = np.einsum("nk,nkj->nj", weight, triangles[face])
    normals = flat[face]
    high = (points[:, 1] - floor[1]) / height
    openness = (openness[face] * weight).sum(1)

    ridge, crease = edge_lines(edges, face, points, scale * line)

    near = nearest(points, triangles[shining & ~np.char.startswith(zones, "eye")].mean(1)) / scale

    # The old picture's colour under every new pixel (black on added faces).
    before = np.zeros((len(face), 3))
    if picture is not None:
        spot = np.einsum("nk,nkj->nj", weight, np.array(was)[face])
        known = ~np.isnan(spot[:, 0])
        extent = np.array([picture.shape[1], picture.shape[0]])
        xy = np.clip((spot[known] % 1.0) * extent, 0, extent - 1).astype(int)
        before[known] = picture[xy[:, 1], xy[:, 0], :3]
    colour = np.zeros((len(face), 3))
    glow = np.zeros((len(face), 3))
    mark = np.einsum("nk,nk->n", weight, np.array(marked)[face])
    for zone in np.unique(zones):
        mine = np.where(zones[face] == zone)[0]
        t = SimpleNamespace(zone=str(zone), p=points[mine], n=normals[mine], high=high[mine],
                            rel=(points[mine] - floor) / (top - floor), near=near[mine], scale=scale,
                            old=before[mine], mark=mark[mine])
        base, shine = brush(t)
        colour[mine] = base
        if shine is not None:
            glow[mine] = shine

    solid = ~shining[face]
    # Hollows and feet darker, faces that look up a touch lighter, soft blotches like brush marks.
    finish = (0.55 + 0.45 * openness) * (0.84 + 0.24 * high) * (0.93 + 0.1 * np.clip(normals[:, 1], -1, 1))
    finish *= 0.95 + 0.1 * noise(points, scale * 0.07)
    colour[solid] *= finish[solid, None]
    light = np.clip(colour * 1.35 + np.array([0.11, 0.07, 0.04]), 0, 1)
    colour[solid] = mix(colour, light, ridge ** 1.3 * 0.75)[solid]
    colour[solid] *= (1 - 0.3 * crease[solid])[:, None]
    # What glows lights the surfaces around it.
    colour[solid] = mix(colour, np.array([1.0, 0.42, 0.08]), np.clip(1 - near / 0.11, 0, 1) ** 2 * 0.55)[solid]

    pictures = []
    for values in (colour, glow):
        sheet = np.zeros((size, size, 4))
        filled = np.zeros((size, size), bool)
        sheet[y, x, :3] = values
        filled[y, x] = True
        for _ in range(6):  # bleed outwards so that smaller mip levels do not pick up black
            for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
                moved = np.roll(sheet, step, axis)
                grow = ~filled & np.roll(filled, step, axis)
                sheet[grow] = moved[grow]
                filled |= grow
        sheet[..., 3] = 1
        pictures.append(sheet)
    pictures[1] = pictures[1].reshape(size // 2, 2, size // 2, 2, 4).mean((1, 3))

    solid_material = {"name": "painted", "doubleSided": both_sides, "emissiveFactor": [1.0, 1.0, 1.0],
                      "emissiveTexture": {"index": 1},
                      "pbrMetallicRoughness": {"baseColorTexture": {"index": 0},
                                               "metallicFactor": 0.0, "roughnessFactor": 1.0}}
    glb.g["materials"] = [solid_material]
    if clear:
        see = dict(solid_material, name="painted_clear", alphaMode="BLEND", doubleSided=True)
        see["pbrMetallicRoughness"] = dict(see["pbrMetallicRoughness"], baseColorFactor=[1.0, 1.0, 1.0, alpha])
        glb.g["materials"].append(see)
    glb.g["images"] = [{"name": "painted"}, {"name": "glow"}]
    glb.g["textures"] = [{"source": 0, "sampler": 0}, {"source": 1, "sampler": 0}]
    glb.g["samplers"] = [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}]
    glb.images = {0: encode(pictures[0], False), 1: encode(pictures[1], False)}

    uv = corners / size
    # Back to front within a mesh, so that replacing one primitive by two keeps the others' places.
    for key in sorted(primitives, reverse=True):
        ni, pi = key
        new = []
        for material, see_through in enumerate([False, True][:len(glb.g["materials"])]):
            mine = [f for f in range(len(triangles)) if keys[f] == key and (zones[f] in clear) == see_through]
            if not mine:
                continue
            new.append({"material": material, "attributes": {
                "POSITION": glb.add(np.vstack([data[f][0] for f in mine]), 5126, "VEC3", True),
                "NORMAL": glb.add(np.vstack([data[f][1] for f in mine]), 5126, "VEC3"),
                "TEXCOORD_0": glb.add(uv[mine].reshape(-1, 2), 5126, "VEC2"),
                "JOINTS_0": glb.add(np.vstack([data[f][2] for f in mine]), 5123, "VEC4"),
                "WEIGHTS_0": glb.add(np.vstack([data[f][3] for f in mine]), 5126, "VEC4")}})
        glb.g["meshes"][glb.g["nodes"][ni]["mesh"]]["primitives"][pi:pi + 1] = new

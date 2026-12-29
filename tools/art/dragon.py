"""The parts the downloaded dragon is given to be a final boss, for rock_dragon() in
tools/art/build_inferno_monsters.py: eyes, ridged horns, a crest of blades from nape to tail, plates
down the breast, fangs and a barbed tail end. dragon_stand.py stands it on four legs and gives it
jointed wings; dragon_anims.py moves it.

Everything is in the source model's units (it is about 277 high and faces +Z, its left is +X) and
was measured on it.

Needs numpy.
"""
import numpy as np


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-12)


class Parts:
    """Triangles added to the model. Each has a zone for the brush; an anchor whose bones it follows
    (None: every corner follows the bones of its own place); per corner a mark for the brush, 0 at
    a part's root and 1 at its far end; and per corner how far it goes with a wing's outer bone."""

    def __init__(self, body):
        self.body = body  # the source body's triangles, F x 3 x 3
        self.faces = []  # (triangle, zone, anchor, marks, tips)

    # ---- where the body's surface is
    def cast(self, origin, way):
        """The first point of the body that a ray meets, or None."""
        origin, way = np.array(origin, float), unit(way)
        a = self.body[:, 0]
        e1, e2 = self.body[:, 1] - a, self.body[:, 2] - a
        h = np.cross(way, e2)
        det = (e1 * h).sum(1)
        det = np.where(np.abs(det) < 1e-9, 1e-9, det)
        offset = origin - a
        u = (offset * h).sum(1) / det
        q = np.cross(offset, e1)
        v = (q @ way) / det
        far = (e2 * q).sum(1) / det
        hit = (u >= 0) & (v >= 0) & (u + v <= 1) & (far > 0)
        return origin + way * far[hit].min() if hit.any() else None

    # ---- shapes
    def face(self, a, b, c, zone, anchor=None, out=None, marks=(0, 0, 0), tips=(0, 0, 0)):
        triangle = np.array([a, b, c], float)
        normal = np.cross(triangle[1] - triangle[0], triangle[2] - triangle[0])
        if np.linalg.norm(normal) < 1e-6:
            return
        order = [0, 1, 2]
        if out is not None and normal @ (triangle.mean(0) - out) < 0:
            order = [0, 2, 1]
        self.faces.append((triangle[order], zone, None if anchor is None else np.array(anchor, float),
                           np.array(marks, float)[order], np.array(tips, float)[order]))

    def tube(self, path, radii, sides, zone, anchor=None, tip=0.0):
        """A tapered prism along a path; a last radius of 0 ends it in a point."""
        path = np.array(path, float)
        rings = []
        across = np.array([1.0, 0, 0])
        for i, (at, radius) in enumerate(zip(path, radii)):
            along = unit(path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)])
            u = unit(across - along * (across @ along))
            v = np.cross(along, u)
            turns = np.arange(sides) / sides * np.pi * 2
            rings.append(at + radius * (np.cos(turns)[:, None] * u + np.sin(turns)[:, None] * v))
        all_tip = (tip, tip, tip)
        for i in range(len(path) - 1):
            middle = (path[i] + path[i + 1]) / 2
            low, high = i / (len(path) - 1), (i + 1) / (len(path) - 1)
            for k in range(sides):
                j = (k + 1) % sides
                a, b, c, d = rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]
                if radii[i + 1] <= 0:
                    self.face(a, b, path[i + 1], zone, anchor, middle, (low, low, high), all_tip)
                else:
                    self.face(a, b, c, zone, anchor, middle, (low, low, high), all_tip)
                    self.face(a, c, d, zone, anchor, middle, (low, high, high), all_tip)
        for end, inward in ((0, 1), (len(path) - 1, len(path) - 2)):
            if radii[end] > 0:
                mark = (end > 0,) * 3
                for k in range(sides):
                    self.face(path[end], rings[end][k], rings[end][(k + 1) % sides], zone, anchor, path[inward],
                              mark, all_tip)

    def horn(self, path, thick, zone, anchor, sides=6, rings=2, ridge=0.84, tip=0.0):
        """A horn through the points of `path`, thickest at the first and ending at the last in a
        point, its growth rings standing proud."""
        path = np.array(path, float)
        fine, radii = [], []
        steps = (len(path) - 1) * rings
        for i in range(steps + 1):
            t = i / rings
            k = min(int(t), len(path) - 2)
            f = t - k
            # Catmull-Rom, so that the horn curves through its points and does not kink.
            p0, p1, p2, p3 = (path[min(max(k + j, 0), len(path) - 1)] for j in (-1, 0, 1, 2))
            fine.append(0.5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f
                               + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3))
            radius = thick * (1 - (i / steps) ** 1.3)
            radii.append(radius * (ridge if i % 2 else 1.0))
        radii[-1] = 0.0
        self.tube(fine, radii, sides, zone, anchor, tip)

    def blade(self, foot, up, along, high, long, wide, zone, sink=3.0):
        """A crest blade standing on the surface at `foot`: its root `long` down the body's line,
        its tip swept back against `along`, with one bend on the way."""
        up, along = unit(up), unit(along - unit(up) * (np.dot(along, unit(up))))
        side = np.cross(up, along)
        foot = np.array(foot, float)
        base = foot - up * sink
        low = [base + along * long * 0.55, base + side * wide, base - along * long * 0.55, base - side * wide]
        waist = foot + up * high * 0.55 - along * high * 0.16
        bend = [waist + along * long * 0.24, waist + side * wide * 0.55,
                waist - along * long * 0.3, waist - side * wide * 0.55]
        tip = foot + up * high - along * high * 0.55
        for k in range(4):
            j = (k + 1) % 4
            middle = (base + waist) / 2
            self.face(low[k], low[j], bend[j], zone, foot, middle, (0, 0, 0.55))
            self.face(low[k], bend[j], bend[k], zone, foot, middle, (0, 0.55, 0.55))
            self.face(bend[k], bend[j], tip, zone, foot, waist, (0.55, 0.55, 1))


# The source's head is turned some 21 degrees off the model's line. These are the plane it is a
# mirror of, fitted to its corners as they come, before rock_dragon() makes the head bigger, and the
# frame anything symmetrical on it is built in.
SIDE = unit((0.931, 0.078, -0.357))
AHEAD = unit(np.cross(SIDE, (0, 1, 0)))
RISE = np.cross(AHEAD, SIDE)
SKULL = np.array((-92.0, 140.0, 145.0)) - (np.array((-92.0, 140.0, 145.0)) @ SIDE + 126.32) * SIDE
EYEBALL = 34  # the last faces eyes() adds: both irises, slits and glints


def on_head(across, up, forward):
    return SKULL + SIDE * across + RISE * up + AHEAD * forward


# The eye sockets' openings, each in its own plane: (along the eye towards the snout, up it),
# anticlockwise from the corner by the snout. The first three edges are the brow.
OPENING = np.array([(6.2, -0.6), (2.4, 2.5), (-3.0, 3.3), (-5.6, 0.9), (-2.8, -2.8), (2.6, -2.6)])


SHALLOW = 0.8  # how far a socket's floor lies under its edge


def socket_frame(body, side):
    """Where a socket is: its middle on the skin and the ways along the eye, up it and out of it."""
    out = unit(SIDE * side * 0.74 + RISE * 0.26 + AHEAD * 0.62)
    along = AHEAD * 0.75 - RISE * 0.62  # falling towards the snout, as the bridge of it does
    along = unit(along - out * (along @ out))
    up = np.cross(out, along)
    up = up if up @ RISE > 0 else -up
    return Parts(body).cast(on_head(side * 9.0, -4.5, 5.0) + out * 60, -out), along, up, out


def _cut(polygon, distance):
    """The part of a polygon (rows of numbers per corner) where distance is at least 0."""
    kept = []
    for k in range(len(polygon)):
        a, b = polygon[k], polygon[(k + 1) % len(polygon)]
        near, far = distance[k], distance[(k + 1) % len(polygon)]
        if near >= 0:
            kept.append(a)
        if (near > 0 > far) or (near < 0 < far):
            kept.append(a + (b - a) * (near / (near - far)))
    return np.array(kept) if kept else np.zeros((0, polygon.shape[1]))


def _area(polygon):
    if len(polygon) < 3:
        return 0.0
    a, b = polygon[:, 0], polygon[:, 1]
    return abs(a @ np.roll(b, -1) - b @ np.roll(a, -1)) / 2


def carve(body, normals):
    """Cuts the eye sockets' openings out of the skull. Returns the body's triangles and their normals
    with the holes in them and, per socket, its frame and the edge left round the hole as
    [(which edge of OPENING, one end, the other), ...]."""
    edges = [(p, q - p, np.array((p[1] - q[1], q[0] - p[0]))) for p, q in zip(OPENING, np.roll(OPENING, -1, 0))]
    sockets = []
    for side in (1, -1):
        centre, along, up, out = socket_frame(body, side)
        frame = np.stack([along, up, out])
        local = (body - centre) @ frame.T
        near = (normals.mean(1) @ out > 0.05) & (local[:, :, 2].min(1) > -8) & (local[:, :, 2].max(1) < 5)
        triangles, shading, rim = [], [], []
        for f in range(len(body)):
            polygon = np.hstack([local[f], normals[f]])
            inside = polygon
            for start, _, inward in edges:
                inside = _cut(inside, (inside[:, :2] - start) @ inward) if len(inside) else inside
            if not near[f] or _area(inside) < 1e-3:
                triangles.append(body[f])
                shading.append(normals[f])
                continue
            rest = polygon
            for start, _, inward in edges:
                distance = (rest[:, :2] - start) @ inward
                piece = _cut(rest, -distance)
                for k in range(1, len(piece) - 1):
                    corners = piece[[0, k, k + 1]]
                    if np.linalg.norm(np.cross(corners[1, :3] - corners[0, :3], corners[2, :3] - corners[0, :3])) > 1e-4:
                        triangles.append(corners[:, :3] @ frame + centre)
                        shading.append(corners[:, 3:])
                rest = _cut(rest, distance)
                if len(rest) < 3:
                    break
            for k in range(len(rest)):
                a, b = rest[k], rest[(k + 1) % len(rest)]
                for i, (start, way, inward) in enumerate(edges):
                    if (max(abs((a[:2] - start) @ inward), abs((b[:2] - start) @ inward)) < 1e-6
                            and np.linalg.norm(a[:3] - b[:3]) > 1e-4):
                        rim.append((i, a[:3] @ frame + centre, b[:3] @ frame + centre))
        body, normals = np.array(triangles), np.array(shading)
        sockets.append((centre, along, up, out, rim))

    # A brow: the upper edge of each hole drawn out a little, most over the middle of the eye.
    for centre, along, up, out, rim in sockets:
        def lifted(point, i):
            if i > 2:
                return point
            start, way, _ = edges[i]
            t = np.clip((np.array(((point - centre) @ along, (point - centre) @ up)) - start) @ way / (way @ way), 0, 1)
            along_brow = (i + t) / 3
            return point + (out * 0.5 + up * 0.4) * np.sin(np.pi * along_brow) ** 0.7

        moved = {}
        for i, a, b in rim:
            for point in (a, b):
                moved[tuple(np.round(point, 3))] = lifted(point, i)
        body = np.array([[moved.get(tuple(np.round(p, 3)), p) for p in t] for t in body])
        rim[:] = [(i, moved[tuple(np.round(a, 3))], moved[tuple(np.round(b, 3))]) for i, a, b in rim]
    return body, normals, sockets


def _beside(a, b, i):
    """How far (a, b) is from edge i of OPENING, and how far along it."""
    start = OPENING[i]
    way = OPENING[(i + 1) % len(OPENING)] - start
    t = np.clip((np.array((a, b)) - start) @ way / (way @ way), 0, 1)
    return np.linalg.norm(start + way * t - (a, b)), t


def _floor(deep, a, b):
    """The depth of a socket's floor at (a, b): flat from its middle to each two corners."""
    middle = deep.mean()
    best = None
    for i in range(len(OPENING)):
        j = (i + 1) % len(OPENING)
        u, v = np.linalg.solve(np.stack([OPENING[i], OPENING[j]], 1), (a, b))
        if best is None or min(u, v) > best[0]:
            best = (min(u, v), middle + (deep[i] - middle) * u / 0.82 + (deep[j] - middle) * v / 0.82)
    return best[1]


def eyes(parts, sockets):
    """An eye at the bottom of each hole carve() left: walls down from the skull's edge to a floor, and
    on it a domed iris with its slit, nowhere standing out of the head."""
    almond = [(4.4, -0.4), (2.1, 1.5), (-0.5, 2.2), (-2.9, 1.9), (-4.1, 0.7), (-2.5, -1.4), (0.2, -2.0), (2.7, -1.5)]
    anchor = (-92.0, 140.0, 150.0)
    balls = []
    for centre, along, up, out, rim in sockets:
        # The floor is the skin itself set back a little: each corner SHALLOW under the edge above it,
        # so that the eye lies all but level with the head and nowhere stands out of it.
        edge = np.array([point - centre for _, a, b in rim for point in (a, b)]) @ np.stack([along, up, out]).T
        deep = np.array([edge[np.argmin(np.linalg.norm(edge[:, :2] - corner, axis=1)), 2] - SHALLOW
                         for corner in OPENING])
        for a, b, d in edge:  # where the edge dips between two corners, they go down with it
            i = min(range(len(OPENING)), key=lambda k: _beside(a, b, k)[0])
            t = _beside(a, b, i)[1]
            over = deep[i] * (1 - t) + deep[(i + 1) % len(deep)] * t - (d - SHALLOW * 0.5)
            if over > 0:
                deep[[i, (i + 1) % len(deep)]] -= over
        level = edge[:, 2].mean() - 3.0

        def at(a, b, lift, centre=centre, along=along, up=up, out=out, deep=deep):  # bound: used last
            return centre + along * a + up * b + out * (_floor(deep, a, b) + lift)

        floor = [at(a * 0.82, b * 0.82, 0.0) for a, b in OPENING]
        for i, a, b in rim:
            start = OPENING[i]
            way = OPENING[(i + 1) % len(OPENING)] - start
            low = []
            for point in (a, b):
                t = (np.array(((point - centre) @ along, (point - centre) @ up)) - start) @ way / (way @ way)
                low.append(floor[i] + (floor[(i + 1) % len(floor)] - floor[i]) * np.clip(t, 0, 1))
            past = (start + way * 0.5) * 2.5  # behind the wall, so that it faces into the hole
            beyond = centre + along * past[0] + up * past[1] + out * level
            parts.face(a, b, low[1], "eye_socket", anchor, beyond, (0, 0, 1))
            parts.face(a, low[1], low[0], "eye_socket", anchor, beyond, (0, 1, 1))
        for i in range(len(floor)):
            parts.face(at(0, 0, 0), floor[i], floor[(i + 1) % len(floor)], "eye_socket", anchor, at(0, 0, -20), (1, 1, 1))
        balls.append(at)

    for at in balls:
        inside = at(0, 0, -20)
        ring = [at(a, b, 0.15) for a, b in almond]
        ahead, top = at(1.3, 0.1, 0.45), at(0.3, 1.8, 0.3)
        back, foot = at(-0.7, 0.1, 0.45), at(0.3, -1.6, 0.3)
        for inner, a, b in ((ahead, 7, 0), (ahead, 0, 1), (top, 1, 2), (top, 2, 3), (back, 3, 4), (back, 4, 5),
                            (foot, 5, 6), (foot, 6, 7)):
            parts.face(inner, ring[a], ring[b], "eye_iris", anchor, inside, (0, 1, 1))
        for one, two, corner in ((ahead, top, 1), (top, back, 3), (back, foot, 5), (foot, ahead, 7)):
            parts.face(one, ring[corner], two, "eye_iris", anchor, inside, (0, 1, 0))
        middle = at(0.3, 0.1, 0.6)
        for one, two in ((ahead, top), (top, back), (back, foot), (foot, ahead)):
            parts.face(middle, one, two, "eye_pupil", anchor, inside)
        parts.face(at(1.3, 0.7, 0.75), at(2.2, 0.6, 0.65), at(1.8, 1.25, 0.6), "eye_glint", anchor, inside)


def head(parts):
    """Two great horns sweeping back over the nape, two smaller below and a nose spike; the brows come
    with the eyes."""
    skull = np.array([-92.0, 140.0, 134.0])
    # Horns and nose spike stand in the head's own frame (on_head: across, up, forward); the big
    # pair is rooted far enough back to leave the eye sockets clear.
    for side in (1, -1):
        def sweep(root, steps, side=side):
            return [root] + [root + SIDE * side * x + RISE * y + AHEAD * z for x, y, z in steps]

        parts.horn(sweep(on_head(side * 9.0, 3.0, -11.0), ((11, 20, -12), (21, 34, -32), (24, 40, -56), (20, 52, -76))),
                   10.0, "horn", skull, sides=6, rings=2)
        parts.horn(sweep(on_head(side * 11.5, -10.5, -9.5), ((13, 4, -14), (19, 11, -32), (18, 23, -44))),
                   5.5, "horn", skull, sides=5, rings=1)
    nose = on_head(0.0, -23.7, 17.6)
    parts.horn([nose, nose + RISE * 11, nose + RISE * 17 - AHEAD * 8], 4.2, "horn", skull, sides=5, rings=1)
    teeth(parts, skull)


# The lips that face into the open mouth, snout end first: (across, up, forward) on the head.
UPPER_LIP = ((3.6, -30.3, 20.8), (7.4, -25.6, 14.65), (9.4, -21.6, 10.55), (10.2, -15.5, 7.0), (10.5, -15.2, 2.0))
LOWER_LIP = ((2.7, -33.0, 7.0), (7.2, -22.1, 3.2), (9.6, -16.0, 2.7))


def teeth(parts, anchor):
    """Teeth rooted in the lips on both sides, each square to its jaw and curving back towards the
    throat: a long pair near the front of either jaw, smaller ones behind."""
    # (how far along the lip, in its segments; length; thickness)
    jaws = (
        (UPPER_LIP, -1, ((0.3, 9.5, 2.3), (1.05, 4.6, 1.5), (1.75, 6.2, 1.7), (2.5, 4.4, 1.5))),
        (LOWER_LIP, 1, ((0.12, 7.5, 2.0), (0.75, 4.2, 1.4), (1.25, 3.4, 1.3))),
    )
    for lip, upward, row in jaws:
        for side in (1, -1):
            points = [on_head(a * side, u, f) for a, u, f in lip]
            for at, length, thick in row:
                k = min(int(at), len(points) - 2)
                run = points[k + 1] - points[k]
                foot = points[k] + run * (at - k)
                back = unit(run - SIDE * (run @ SIDE))  # towards the throat, in the side plane
                into = np.cross(SIDE, back)             # square to the lip
                if (into @ RISE) * upward < 0:
                    into = -into
                aim = unit(into + back * (0.4 * upward))  # both rows stand nearer upright than the jaw
                root = foot - aim * 2.2 - SIDE * side * thick * 0.55
                lean = SIDE * side * 0.08 * length
                # A lower tooth is seated inside its own jaw, so that it opens with it.
                seat = anchor if upward < 0 else on_head(0.0, -23.0, 1.0)
                parts.horn([root, foot + aim * (length * 0.55) + lean,
                            foot + aim * (length - 0.4) + back * (length * 0.14) + lean],
                           thick, "fang", seat, sides=4, rings=1, ridge=1.0)


def breast(parts):
    """Overlapping plates down the throat and breast, the fire showing between them. Gives back the
    breast's middle line, [(height, x), ...] from low to high."""
    stations = (64.0, 53.0, 42.0, 31.0)  # higher up the throat's plates are the neck's own
    keel = []
    for y in stations:
        hits = [parts.cast((x, y, 400), (0, 0, -1)) for x in np.arange(-126, -54, 2.0)]
        hits = [h for h in hits if h is not None and 80 < h[2] < (125 if y > 92 else 150)]
        if not hits:
            continue
        front = max(h[2] for h in hits)
        keel.append((y, float(np.mean([h[0] for h in hits if h[2] > front - 3]))))
    for n, (y, x) in enumerate(keel):
        wide = np.interp(y, [30, 60, 90, 130], [19.0, 23.0, 15.0, 10.0])
        rows = []
        for dy, lift in ((6.0, 1.6), (-6.5, 4.6)):  # tucked in above, standing proud below
            row = []
            for dx, drop in ((-1.0, 3.0), (-0.5, 0.6), (0.0, -1.4), (0.5, 0.6), (1.0, 3.0)):
                at = parts.cast((x + dx * wide, y + dy + drop, 400), (0, 0, -1))
                row.append(None if at is None or at[2] < 75 or (y > 92 and at[2] > 128) else at + (0, 0, lift))
            rows.append(row)
        for k in range(4):
            a, b, c, d = rows[0][k], rows[0][k + 1], rows[1][k + 1], rows[1][k]
            if any(p is None for p in (a, b, c, d)) or np.ptp([p[2] for p in (a, b, c, d)]) > 16:
                continue
            inside = (a + b + c + d) / 4 - (0, 0, 20)
            parts.face(a, c, b, "plate", inside + (0, 0, 14), inside, (0, 1, 0))
            parts.face(a, d, c, "plate", inside + (0, 0, 14), inside, (0, 1, 1))
            # The lower lip, so a plate has an edge and is not a sticker.
            back_c, back_d = c - (0, 0, 5), d - (0, 0, 5)
            parts.face(d, back_c, c, "plate_edge", inside + (0, 0, 14), inside + (0, 8, 0))
            parts.face(d, back_d, back_c, "plate_edge", inside + (0, 0, 14), inside + (0, 8, 0))
    return keel[::-1]


def tail_end(parts, tail):
    """A broad barbed blade at the end of the tail, and hooks behind it."""
    end, before = tail[-1], tail[-2]
    along = unit((end - before) * (1, 0, 1))
    side = np.array([along[2], 0, -along[0]])
    heart = end + along * 20 + (0, 1.5, 0)

    def at(forward, across):
        return heart + along * forward + side * across

    # A thick socket for the blade, so that from afar it does not look to float off the tail.
    parts.tube([end - along * 34 + (0, 1, 0), end - along * 6 + (0, 3, 0), end + along * 16 + (0, 1.5, 0)],
               [5.0, 8.5, 4.0], 6, "spine", end)
    # A barbed leaf: long to the point, its two barbs raked back.
    outline = [at(84, 0), at(48, 13), at(18, 9), at(6, 32), at(-18, 42), at(-6, 14), at(-28, 0), at(-6, -14),
               at(-18, -42), at(6, -32), at(18, -9), at(48, -13)]
    for k in range(len(outline)):
        a, b = outline[k], outline[(k + 1) % len(outline)]
        for lift in (9.0, -7.0):
            parts.face(heart + (0, lift, 0), a, b, "tailblade", end, heart, (0, 1, 1))
    for t, high in ((3.45, 13.0), (3.2, 16.0)):
        k = min(int(t), len(tail) - 2)
        at_ = tail[k] + (tail[k + 1] - tail[k]) * (t - k)
        way = unit(tail[k] - tail[k + 1])
        across = unit(np.cross((0, 1, 0), way))
        for s in (1, -1):
            hit = parts.cast(at_ + across * 60 * s, -across * s)
            if hit is not None:
                parts.blade(hit, across * s + (0, 0.3, 0), way, high, 9.0, 2.4, "spine", sink=2.0)

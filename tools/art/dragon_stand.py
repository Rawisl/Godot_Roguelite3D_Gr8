"""The dragon stood up on four legs. The source lies on its belly, its wings two flat slabs: here
its spine is straightened and raised, it is given legs and wings drawn with joints, and each
corner is told which of its bones it follows.

Coordinates are the source's (about 68 to a metre of the game's), y up, +Z forward, +X its left.
"""
import numpy as np

import dragon


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- the spine, straightened
# The source's spine seen from above, from the neck's root back along the tail, as (x, z).
LYING = ((-92.0, 80.0), (-87.0, 45.0), (-74.0, 15.0), (-60.0, -10.0), (-35.0, -42.0), (0.0, -66.0), (60.0, -77.0),
         (125.0, -65.0), (170.0, -40.0), (205.0, -10.0), (238.0, 27.0), (265.0, 65.0))
# The standing one, by distance down it from the neck's root: how high it lifts what was there, and
# how far to the left of the spine's line the source's flesh sits. That is taken out, so that the
# dragon stands straight down its middle.
LIFT = ((0, 56), (97, 56), (150, 50), (210, 36), (270, 24), (340, 15))
OFF_CENTRE = ((-75, -3.7), (-45, -3.8), (-20, -0.8), (0, -0.9), (15, 2.4), (45, 1.7), (75, 3.7), (105, 6.8),
              (140, 11.8), (200, 11.1), (260, 8.2), (320, 4.1), (400, 0.0))
NECK_ROOT = np.array((0.0, 80.0))  # x, z
TAIL_FROM, TAIL_SHORTER = 97.0, 0.86
TWIST = -30.0  # the head is turned to look down the straightened spine


def _along(points):
    """For points seen from above: how far down the lying spine each is, how far to its left, and
    which way the spine runs there (degrees off straight back)."""
    p = points[:, [0, 2]]
    spine = np.array(LYING, float)
    best = np.full(len(p), 1e18)
    s, d, head = np.zeros(len(p)), np.zeros(len(p)), np.zeros(len(p))
    walked = 0.0
    for i in range(len(spine) - 1):
        a, b = spine[i], spine[i + 1]
        length = np.linalg.norm(b - a)
        way = (b - a) / length
        t = (p - a) @ way
        # The ends run on straight, so that the head and the tail's blade are carried rigidly.
        t = np.clip(t, -1e9 if i == 0 else 0.0, 1e9 if i == len(spine) - 2 else length)
        near = a + way * t[:, None]
        far = np.linalg.norm(p - near, axis=1)
        nearer = far < best
        best = np.where(nearer, far, best)
        s = np.where(nearer, walked + t, s)
        # Left of a spine that runs backwards is +X.
        d = np.where(nearer, (p - near) @ np.array((-way[1], way[0])), d)
        head = np.where(nearer, np.degrees(np.arctan2(way[0], -way[1])), head)
        walked += length
    return s, d, head


_S = np.arange(-300.0, 620.0)
_STEP = np.where(_S > TAIL_FROM, TAIL_SHORTER, 1.0)
_Z = NECK_ROOT[1] - (np.cumsum(_STEP) - np.cumsum(_STEP)[np.searchsorted(_S, 0.0)])


def spine_at(s):
    """The standing spine's place (x, z), the height it lifts by, and its way (it runs straight
    back), at distances s."""
    at = np.stack([np.zeros(np.shape(s)), np.interp(s, _S, _Z)], -1)
    return at, np.interp(s, *np.array(LIFT, float).T), np.zeros(np.shape(s))


def turn_y(vectors, angles):
    """Turns each vector about +Y by its own angle (radians)."""
    c, n = np.cos(angles), np.sin(angles)
    x, y, z = vectors[..., 0], vectors[..., 1], vectors[..., 2]
    return np.stack([x * c + z * n, y, z * c - x * n], -1)


def neck_weights(p):
    """How much each point of the source is head, upper neck and lower neck."""
    y, z = p[:, 1], p[:, 2]
    head = smooth(95, 115, z) * smooth(55, 85, y)
    neck = smooth(60, 85, z) * smooth(70, 100, y) * (1 - head)
    upper = neck * smooth(96, 122, y)
    return head, upper, neck - upper


def stand(points):
    """Where points of the lying source are on the standing dragon, how far down the spine they
    are, and how far about +Y (radians) they have been turned."""
    points = np.array(points, float)
    head, upper, lower = neck_weights(points)
    twist = np.radians(TWIST) * np.clip(head + 0.7 * upper + 0.25 * lower, 0, 1)
    pivot = np.array((-92.0, 0.0, 110.0))
    twisted = turn_y(points - pivot, twist) + pivot
    s, d, way = _along(twisted)
    at, lift, heading = spine_at(s)
    out = np.empty_like(points)
    out[:, 0] = at[:, 0] + d * np.cos(heading)
    out[:, 2] = at[:, 1] + d * np.sin(heading)
    out[:, 1] = points[:, 1] + lift
    # The source's head and neck sit a little to its right of where its spine says.
    out[:, 0] += 8.0 * np.clip(head + upper + 0.4 * lower, 0, 1) - np.interp(s, *np.array(OFF_CENTRE, float).T)
    return out, s, twist + np.radians(way) - heading


def front_legs(triangles):
    """Which of the body's faces are its two front legs, lying out on the ground."""
    middle = triangles.mean(1)
    s, d, _ = _along(middle)
    y, z = middle[:, 1], middle[:, 2]
    wide = np.interp(y, [0.0, 40.0, 70.0, 100.0], [30.0, 34.0, 36.0, 40.0])
    out = (z > 46) & (y < 82) & ((np.abs(d) > wide) | ((z > 128) & (y < 60) & (np.abs(d) > 24)))
    # Only what hangs together with a paw: a flank face that happens to stand wide is not a leg.
    key = np.round(triangles).astype(int)
    reached = out & (y < 8) & (np.abs(d) > wide)
    while True:
        held = {tuple(corner) for corner in key[reached].reshape(-1, 3)}
        more = out & ~reached & np.array([any(tuple(c) in held for c in f) for f in key])
        if not more.any():
            return reached
        reached |= more


# ---------------------------------------------------------------- the neck, built anew
# The source's neck is a few long triangles that fold and split open when it bends. These are the
# rings of the new one as it stands, from inside the breast up into the skull: (height, z, half
# width, half depth, {bone: share}).
NECK = ((108.0, 99.0, 28.0, 38.0, {"chest": 1.0}),
        (138.0, 97.0, 31.0, 33.0, {"chest": 0.65, "neck1": 0.35}),
        (158.0, 93.0, 23.0, 25.0, {"chest": 0.1, "neck1": 0.9}),
        (175.0, 91.0, 18.5, 20.0, {"neck1": 0.8, "neck2": 0.2}),
        (189.0, 92.0, 17.0, 18.5, {"neck1": 0.35, "neck2": 0.65}),
        (201.0, 99.0, 16.0, 17.5, {"neck2": 1.0}),
        (210.0, 111.0, 15.5, 17.0, {"neck2": 0.7, "head": 0.3}),
        (214.0, 123.0, 15.5, 16.5, {"neck2": 0.2, "head": 0.8}),
        (212.0, 136.0, 11.0, 12.0, {"head": 1.0}))


def neck_faces(middles):
    """Which faces of the stood body, by their middles, are the old neck: above its root, short of
    the skull."""
    y, z = middles[:, 1], middles[:, 2]
    return ((y - 140) * 0.94 + (z - 95) * 0.33 > -4) & (z > 40) & (y > 128) & (neck_skin(middles)[0] < 0.5)


def draw_in(points):
    """What the old neck left poking out round its root (a knob to either side, a fin's foot behind)
    drawn in under the new one. Changes the stood points in place."""
    x, y, z = points.T.copy()
    knob = (y > 112) & (y < 158) & (z > 70) & (z < 132) & (np.abs(x) > 24)
    points[knob, 0] = np.sign(x[knob]) * (24 + (np.abs(x[knob]) - 24) * 0.15)
    fin = (y > 141) & (y < 166) & (z < 62) & (np.abs(x) < 12)
    points[fin, 1] = 141 + (y[fin] - 141) * 0.15


def _mix(a, b, t):
    out = {bone: share * (1 - t) for bone, share in a.items()}
    for bone, share in b.items():
        out[bone] = out.get(bone, 0.0) + share * t
    return out


def neck(limbs):
    """The new neck: hide over the back and sides, and down the throat overlapping plates with the
    fire showing between them, every corner bending with its own ring."""
    sides, rows = 12, []
    for t in np.linspace(0, len(NECK) - 1, 15):
        i = min(int(t), len(NECK) - 2)
        a, b = NECK[i], NECK[i + 1]
        y, z, wide, deep = (np.array(a[:4]) + (np.array(b[:4]) - a[:4]) * (t - i))
        rows.append((np.array((0.0, y, z)), wide, deep, _mix(a[4], b[4], t - i)))
    centres = np.array([r[0] for r in rows])
    turns = np.arange(sides) / sides * np.pi * 2
    loops = []
    for i, (centre, wide, deep, _) in enumerate(rows):
        along = dragon.unit(centres[min(i + 1, len(rows) - 1)] - centres[max(i - 1, 0)])
        u = np.array((1.0, 0, 0))
        v = np.cross(along, u)  # towards the back of the neck, and up over its top
        loops.append(centre + (wide * np.cos(turns))[:, None] * u + (deep * np.sin(turns))[:, None] * v)
    mark = [float(np.clip((r[0][1] - 56) / 316.0, 0, 1)) for r in rows]
    for i in range(len(rows) - 1):
        middle = (centres[i] + centres[i + 1]) / 2
        low, high = rows[i][3], rows[i + 1][3]
        for k in range(sides):
            j = (k + 1) % sides
            front = np.sin((k + 0.5) / sides * np.pi * 2) < -0.45
            zone = "glow_breast" if front else "skin"
            a, b, c, d = loops[i][k], loops[i][j], loops[i + 1][j], loops[i + 1][k]
            limbs.face((a, b, c), zone, (low, low, high), middle, (mark[i], mark[i], mark[i + 1]))
            limbs.face((a, c, d), zone, (low, high, high), middle, (mark[i], mark[i + 1], mark[i + 1]))
            if not front:
                continue
            # A plate over the front: its lower edge stands proud and dips towards the middle line.
            corners, binds, skin = [], [], []
            for at, rise, lift in ((k, 0.14, 2.4), (j, 0.14, 2.4), (j, 1.0, 0.5), (k, 1.0, 0.5)):
                central = max(0.0, 1.0 - abs(at / sides - 0.75) * 6)
                t = rise - (0.3 * central if rise < 0.5 else 0.0)
                point = loops[i][at] + (loops[i + 1][at] - loops[i][at]) * t
                out = dragon.unit(point - (centres[i] + (centres[i + 1] - centres[i]) * t))
                corners.append(point + out * lift)
                skin.append(point - out * 0.5)
                binds.append(_mix(low, high, float(np.clip(t, 0, 1))))
            p, q, r_, s_ = corners
            limbs.face((p, q, r_), "plate", (binds[0], binds[1], binds[2]), middle, (1.0, 1.0, 0.1))
            limbs.face((p, r_, s_), "plate", (binds[0], binds[2], binds[3]), middle, (1.0, 0.1, 0.1))
            limbs.face((p, skin[1], q), "plate_edge", (binds[0], binds[1], binds[1]), middle + (0, 6, 0))
            limbs.face((p, skin[0], skin[1]), "plate_edge", (binds[0], binds[0], binds[1]), middle + (0, 6, 0))


def crest(parts):
    """A row of blades down the middle of the standing dragon, from the nape along the back and out
    the tail. `parts` is the stood body, to seat them on."""
    # Over the top of the neck, then down the back of it, which faces -Z.
    for z, high in ((112.0, 19.0), (99.0, 24.0)):
        hit = parts.cast((0.0, 600.0, z), (0, -1, 0))
        if hit is not None:
            parts.blade(hit, (0, 1, -0.3), (0, 0, 1), high, 13.0, 3.6, "spine")
    for y, high in ((188.0, 27.0), (173.0, 31.0), (158.0, 35.0), (143.0, 37.0), (130.0, 36.0)):
        hit = parts.cast((0.0, y, -600.0), (0, 0, 1))
        if hit is not None and hit[2] > 20:
            parts.blade(hit, (0, 0.45, -1), (0, 1, 0.15), high, 14.0, 4.0, "spine")
    # Along the back.
    for z, high in ((34.0, 36.0), (15.0, 40.0), (-6.0, 36.0), (-26.0, 31.0)):
        hit = parts.cast((0.0, 600.0, z), (0, -1, 0))
        if hit is not None:
            parts.blade(hit, (0, 1, 0), (0, 0, 1), high, 18.0, 4.6, "spine")
    # Out along the tail, shrinking.
    for i, z in enumerate(np.linspace(-48.0, -250.0, 11)):
        hit = parts.cast((0.0, 600.0, z), (0, -1, 0))
        if hit is None:
            continue
        size = 1 - i / 14
        parts.blade(hit, (0, 1, 0), (0, 0, 1), 30 * size, 17 * size + 3, 4.4 * size, "spine", sink=2.0)


def caps(kept, gone):
    """Triangles that close what is left open where faces were cut away: kept and gone are F x 3 x 3.
    Each opening is fanned from its middle, set a little into the body."""
    def key(p):
        return tuple(np.round(p).astype(int))

    held = {}
    for f in kept:
        for i in range(3):
            a, b = key(f[i]), key(f[(i + 1) % 3])
            held[(a, b)] = (f[i], f[(i + 1) % 3])
    cut = {frozenset((key(f[i]), key(f[(i + 1) % 3]))) for f in gone for i in range(3)}
    # The rim: edges a kept face now has to itself, that a cut face had too. A cap runs them backwards.
    rim = {b: (a, p, q) for (a, b), (p, q) in held.items() if (b, a) not in held and frozenset((a, b)) in cut}
    out = []
    while rim:
        start = next(iter(rim))
        loop, here = [], start
        while here in rim:
            back, p, q = rim.pop(here)
            loop.append((q, p))
            here = back
        points = np.array([q for q, _ in loop])
        normal = sum(np.cross(q - points.mean(0), p - points.mean(0)) for q, p in loop)
        middle = points.mean(0) - dragon.unit(normal) * 4.0
        out += [np.array((q, p, middle)) for q, p in loop]
        if here != start:
            out.append(np.array((loop[-1][1], loop[0][0], middle)))
    return out


# ---------------------------------------------------------------- new limbs
class Limbs:
    """Faces built for the standing dragon, each corner with the bones it follows."""

    def __init__(self):
        self.faces = []  # (triangle, zone, marks, [{bone: share}] * 3)

    def face(self, corners, zone, binds, out, marks=(0.0, 0.0, 0.0)):
        triangle = np.array(corners, float)
        normal = np.cross(triangle[1] - triangle[0], triangle[2] - triangle[0])
        if np.linalg.norm(normal) < 1e-6:
            return
        order = [0, 1, 2]
        if out is not None and normal @ (triangle.mean(0) - out) < 0:
            order = [0, 2, 1]
        self.faces.append((triangle[order], zone, np.array(marks, float)[order], [binds[i] for i in order]))

    def tube(self, rings, sides, zone, rough=0.0, seed=1, marks=None, caps=True):
        """rings: [(centre, half width, half depth, {bone: share}), ...]; the width lies along the
        dragon's own sideways."""
        random = np.random.default_rng(seed)
        centres = np.array([r[0] for r in rings], float)
        loops = []
        for i, (centre, wide, deep, _) in enumerate(rings):
            along = dragon.unit(centres[min(i + 1, len(rings) - 1)] - centres[max(i - 1, 0)])
            hint = np.array((1.0, 0, 0)) if abs(along[0]) < 0.9 else np.array((0, 0, 1.0))
            u = dragon.unit(hint - along * (hint @ along))
            v = np.cross(along, u)
            turns = np.arange(sides) / sides * np.pi * 2
            swell = 1 + rough * (random.random(sides) - 0.5)
            loops.append(centres[i] + (swell * wide * np.cos(turns))[:, None] * u
                         + (swell * deep * np.sin(turns))[:, None] * v)
        marks = marks or [i / max(len(rings) - 1, 1) for i in range(len(rings))]
        for i in range(len(rings) - 1):
            middle = (centres[i] + centres[i + 1]) / 2
            low, high, a_, b_ = marks[i], marks[i + 1], rings[i][3], rings[i + 1][3]
            for k in range(sides):
                j = (k + 1) % sides
                a, b, c, d = loops[i][k], loops[i][j], loops[i + 1][j], loops[i + 1][k]
                if rings[i + 1][1] <= 0:
                    self.face((a, b, centres[i + 1]), zone, (a_, a_, b_), middle, (low, low, high))
                else:
                    self.face((a, b, c), zone, (a_, a_, b_), middle, (low, low, high))
                    self.face((a, c, d), zone, (a_, b_, b_), middle, (low, high, high))
        if caps:
            for end, inward in ((0, 1), (len(rings) - 1, len(rings) - 2)):
                if rings[end][1] > 0:
                    for k in range(sides):
                        self.face((centres[end], loops[end][k], loops[end][(k + 1) % sides]), zone,
                                  (rings[end][3],) * 3, centres[inward], (marks[end],) * 3)

    def horn(self, path, thick, zone, bind, sides=5):
        """A hook or spike through the points of `path`, ending in a point."""
        path = np.array(path, float)
        count = len(path)
        rings = [(p, thick * (1 - i / (count - 1)) ** 0.8, thick * (1 - i / (count - 1)) ** 0.8, bind)
                 for i, p in enumerate(path)]
        self.tube(rings, sides, zone)


def both(a, b, share=0.5):
    return {a: 1 - share, b: share}


# The legs' joints on the left, mirrored for the right: front shoulder, elbow, wrist; hind hip,
# knee, hock and the ball of the foot.
FRONT = {"shoulder": (31.0, 100.0, 64.0), "elbow": (50.0, 56.0, 48.0), "wrist": (52.0, 17.0, 78.0)}
HIND = {"hip": (29.0, 92.0, -6.0), "knee": (48.0, 56.0, 21.0), "hock": (47.0, 25.0, -19.0), "ball": (49.0, 8.0, -3.0)}


def legs(limbs):
    for side, sign in (("L", 1.0), ("R", -1.0)):
        def at(x, y, z):
            return np.array((x * sign, y, z))

        def one(bone):
            return {bone + "_" + side: 1.0}

        def two(a, b, share=0.5):
            return {a + ("" if a in ("chest", "hips") else "_" + side): 1 - share, b + "_" + side: share}

        # ---- the foreleg: a great shoulder, an elbow standing out behind, a thick forearm
        limbs.tube([(at(14, 112, 66), 12, 17, {"chest": 1.0}), (at(28, 102, 66), 21, 26, two("chest", "arm", 0.45)),
                    (at(40, 88, 60), 19, 22, one("arm")), (at(47, 71, 53), 13.5, 16, one("arm")),
                    (at(50, 57, 48), 11.5, 13, two("arm", "forearm")), (at(51, 44, 55), 12.5, 14, one("forearm")),
                    (at(52, 30, 66), 9.5, 10.5, one("forearm")), (at(52, 18, 76), 8.5, 9, two("forearm", "hand")),
                    (at(52, 10, 83), 10, 8.5, one("hand"))], 8, "leg", rough=0.16, seed=11 if sign > 0 else 12)
        _paw(limbs, at, one("hand"), at(52, 9, 83), 96.0, sign)
        for out, up, size in (((0.4, 0.1, -1.0), 0.0, 20.0), ((0.7, -0.35, -0.7), -9.0, 13.0)):
            root = at(52, 58 + up, 42)
            way = dragon.unit((out[0] * sign, out[1], out[2]))
            limbs.horn([root - way * 4, root + way * size * 0.55 + (0, size * 0.18, 0), root + way * size + (0, size * 0.55, 0)],
                       4.6, "spine", two("arm", "forearm"))
        for n, (y, z, high) in enumerate(((111, 64, 25.0), (100, 52, 19.0), (87, 46, 14.0))):
            root = at(44 - n * 0.5 + 2, y, z)
            limbs.horn([root - at(7, 3, 0), root + at(high * 0.45, high * 0.42, -high * 0.2),
                        root + at(high * 0.55, high * 0.75, -high * 0.75)], 5.2 - n, "spine", two("chest", "arm", 0.6))

        # ---- the hind leg: a heavy haunch, knee forward, hock high behind
        limbs.tube([(at(12, 96, -10), 13, 20, {"hips": 1.0}), (at(29, 91, -6), 21, 29, two("hips", "thigh", 0.45)),
                    (at(40, 79, 4), 19.5, 25, one("thigh")), (at(46, 67, 14), 13.5, 17, one("thigh")),
                    (at(48, 56, 21), 11, 12.5, two("thigh", "shin")), (at(48, 45, 9), 11.5, 13.5, one("shin")),
                    (at(47, 33, -9), 8, 8.5, one("shin")), (at(47, 24, -19), 7.5, 8.5, two("shin", "hock")),
                    (at(48, 15, -12), 7, 7.5, one("hock")), (at(49, 9, -3), 9.5, 7.5, two("hock", "foot"))],
                   8, "leg", rough=0.16, seed=13 if sign > 0 else 14)
        _paw(limbs, at, one("foot"), at(49, 8, -3), 10.0, sign)
        root = at(48, 27, -24)
        limbs.horn([root + at(0, 1, 5), root + at(2, 5, -9), root + at(3, 14, -15)], 3.6, "spine", two("shin", "hock"))
        for n, (y, z, high) in enumerate(((102, -8, 21.0), (91, -19, 16.0))):
            root = at(44 - n, y, z)
            limbs.horn([root - at(7, 3, 0), root + at(high * 0.45, high * 0.42, -high * 0.3),
                        root + at(high * 0.55, high * 0.7, -high * 0.9)], 4.8 - n, "spine", two("hips", "thigh", 0.6))


def _paw(limbs, at, bind, ankle, knuckle_z, sign):
    """A palm on the ground, three clawed toes forward and a spur behind."""
    x = ankle[0] * sign
    limbs.tube([(ankle + (0, 2, -3), 8, 7, bind), (at(x, 7, (ankle[2] + knuckle_z) / 2), 11.5, 6.6, bind),
                (at(x, 5.4, knuckle_z), 12.5, 5.2, bind)], 8, "leg", rough=0.12)
    for k, (spread, reach) in enumerate(((-9.0, 15.0), (0.0, 18.0), (9.0, 15.0))):
        root = at(x + spread * 0.75, 5.6, knuckle_z - 2)
        middle = at(x + spread * 1.12, 7.0, knuckle_z + reach * 0.5)
        end = at(x + spread * 1.35, 4.0, knuckle_z + reach)
        limbs.tube([(root, 5.0, 4.8, bind), (middle, 4.6, 4.4, bind), (end, 3.0, 3.0, bind)], 6, "leg")
        ahead = dragon.unit((end - middle) * (1, 0, 1))
        limbs.horn([end - ahead * 2 + (0, 1.4, 0), end + ahead * 5 + (0, 2.6, 0), end + ahead * 9 - (0, 0.6, 0),
                    end + ahead * 10.5 - (0, 4.0, 0)], 3.3, "claw", bind)
    heel = at(x - 7, 8, ankle[2] - 1)
    limbs.horn([heel, heel + at(-4, 1, -8), heel + at(-5, -7, -12)], 3.2, "claw", bind)


# ---------------------------------------------------------------- the wings
# The left wing about its root: elbow, wrist, the four finger tips from the highest down, where the
# membrane meets the body, and the way the skin bellies. The right is its mirror.
SHOULDER = (17.0, 120.0, 56.0)
ELBOW = (45.0, 80.0, 36.0)
WRIST = (68.0, 168.0, 32.0)
TIPS = ((128.0, 250.0, -186.0), (102.0, 142.0, -202.0), (62.0, 70.0, -148.0), (27.0, 24.0, -70.0))
ATTACH = (-6.0, -2.0, -62.0)
BELLY = (0.87, -0.43, 0.25)


def wing_points(side):
    """Shoulder, elbow, wrist, finger tips, body point and belly way of one wing."""
    sign = 1.0 if side == "L" else -1.0
    mirror = np.array((sign, 1.0, 1.0))
    shoulder = np.array(SHOULDER) * mirror
    out = lambda p: shoulder + np.array(p) * mirror
    return shoulder, out(ELBOW), out(WRIST), [out(t) for t in TIPS], out(ATTACH), dragon.unit(np.array(BELLY) * mirror)


def wings(limbs):
    for side in "LR":
        _wing(limbs, side)


def _wing(limbs, side):
    shoulder, elbow, wrist, tips, body, out = wing_points(side)
    arm, fore = "wingarm_" + side, "wingfore_" + side
    fins = ["wingfin%d_%s" % (k, side) for k in (1, 2, 3, 4)]
    zone = "wing_" + side

    def finger(k, t):
        return wrist + (tips[k] - wrist) * t + out * 9 * np.sin(np.pi * t)

    def mixed(*pairs):
        bind = {}
        for share, weights in pairs:
            for bone, w in weights.items():
                bind[bone] = bind.get(bone, 0.0) + share * w
        return bind

    def skin(grid, marks, binds):
        rows, cols = grid.shape[:2]
        for i in range(rows - 1):
            for j in range(cols - 1):
                corners = ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))
                for pick in ((0, 1, 2), (0, 2, 3)):
                    at = [corners[n] for n in pick]
                    limbs.face([grid[c] for c in at], zone, [binds[c[0]][c[1]] for c in at], None,
                               [marks[c] for c in at])

    down, across = 6, 4
    # Between each finger and the next, the free edge scalloped in and the whole of it billowed.
    for k in range(3):
        grid = np.empty((down + 1, across + 1, 3))
        marks = np.empty((down + 1, across + 1))
        binds = [[None] * (across + 1) for _ in range(down + 1)]
        for j in range(across + 1):
            v = j / across
            reach = 1 - 0.24 * np.sin(np.pi * v)
            for i in range(down + 1):
                u = i / down
                p = finger(k, u * reach) * (1 - v) + finger(k + 1, u * reach) * v
                fold = 2.8 if j % 2 else -0.6  # every other rib stands higher, which reads as folds
                grid[i, j] = p + out * (8 * np.sin(np.pi * v) * np.sin(np.pi * min(u, 0.93)) + fold * u)
                marks[i, j] = u
                binds[i][j] = mixed((1 - v, {fins[k]: 1.0}), (v, {fins[k + 1]: 1.0}))
        skin(grid, marks, binds)

    # From the lowest finger in to the body, under the arm.
    def line(t):
        if t < 0.5:
            return wrist + (elbow - wrist) * (t * 2)
        return elbow + (shoulder - elbow) * (t * 2 - 1)

    def arm_bind(v):
        if v < 0.5:
            near = smooth(0.3, 0.5, v) * 0.5
            return {fore: 1 - near, arm: near}
        near_elbow = (1 - smooth(0.5, 0.7, v)) * 0.5
        near_root = smooth(0.8, 1.0, v) * 0.6
        return {arm: 1 - near_elbow - near_root, fore: near_elbow, "chest": near_root}

    grid = np.empty((down + 1, across + 3, 3))
    marks = np.empty((down + 1, across + 3))
    binds = [[None] * (across + 3) for _ in range(down + 1)]
    for j in range(across + 3):
        v = j / (across + 2)  # from the wrist (0) in to the body (1)
        edge = finger(3, 1.0) * (1 - v) + body * v
        edge = edge + (line(v) - edge) * 0.2 * np.sin(np.pi * v)
        for i in range(down + 1):
            u = i / down  # from the arm (0) out to the free edge (1)
            if j == 0:
                p = finger(3, u)
                binds[i][j] = {fins[3]: 1.0}
            else:
                p = line(v) + (edge - line(v)) * u
                p = p + out * (7 * np.sin(np.pi * v) * np.sin(np.pi * u) + (2.4 if j % 2 else -0.6) * u)
                tip = (1 - v) ** 2
                edge_bind = {fins[3]: tip, "chest": v, arm: max(0.0, 1 - tip - v)}
                binds[i][j] = mixed((1 - u, arm_bind(v)), (u, edge_bind))
            grid[i, j] = p
            marks[i, j] = u
    skin(grid, marks, binds)

    bone = "wingbone_" + side
    half = (shoulder + elbow) / 2 + out * 3
    limbs.tube([(shoulder, 13, 13, {"chest": 0.6, arm: 0.4}), (half, 10.5, 10.5, {arm: 1.0}),
                (elbow, 9, 9, {arm: 0.5, fore: 0.5})], 6, bone)
    limbs.tube([(elbow, 8.6, 8.6, {arm: 0.5, fore: 0.5}), ((elbow + wrist) / 2, 6.2, 6.2, {fore: 1.0}),
                (wrist, 8, 8, {fore: 1.0})], 6, bone)
    claw = "wingclaw_" + side
    for k, tip in enumerate(tips):
        thick = 5.4 - 0.5 * k
        sizes = (thick, thick * 0.7, thick * 0.75, thick * 0.45, 1.0)
        limbs.tube([(finger(k, t), r, r, {fins[k]: 1.0}) for t, r in zip((0, 0.3, 0.55, 0.8, 1.0), sizes)], 5, bone)
        way = dragon.unit(finger(k, 1.0) - finger(k, 0.85))
        limbs.horn([tip - way * 3, tip + way * 9 - (0, 1, 0), tip + way * 16 - (0, 8, 0)], 2.8, claw, {fins[k]: 1.0})
    # The thumb, hooked forward over the wrist, and a spur at the elbow.
    ahead = dragon.unit(wrist - elbow)
    limbs.horn([wrist, wrist + ahead * 17 + (0, 2, 8), wrist + ahead * 22 + (0, -6, 20)], 6.0, claw, {fore: 1.0})
    back = dragon.unit(elbow - (shoulder + wrist) / 2)
    limbs.horn([elbow, elbow + back * 13, elbow + back * 19 + (0, 9, -4)], 5.0, claw, {arm: 0.5, fore: 0.5})


# ---------------------------------------------------------------- the skeleton
TAIL_AT = (104.0, 148.0, 192.0, 240.0, 290.0, 345.0)  # down the spine
TAIL_HIGH = (80.0, 68.0, 52.0, 38.0, 26.0, 19.0)


def skeleton():
    """[(bone, parent, place), ...]; the root first."""
    bones = [("root", None, (0, 0, 0)), ("hips", "root", (0, 90, -8)), ("spine", "hips", (0, 96, 28)),
             ("chest", "spine", (0, 102, 58))]
    # The neck's joints run up the middle of the neck as it stands, an S from the breast to the skull.
    bones += [("neck1", "chest", (0.0, 140.0, 95.0)), ("neck2", "neck1", (0.0, 188.0, 90.0)),
              ("head", "neck2", (0.0, 212.0, 122.0))]
    _, y, z = stand([tuple(dragon.on_head(0.0, -13.0, 2.0))])[0][0]
    bones.append(("jaw", "head", (0.0, float(y), float(z))))
    parent = "hips"
    for i, (s, high) in enumerate(zip(TAIL_AT, TAIL_HIGH)):
        (x, z), _, _ = spine_at(s)
        bones.append(("tail%d" % (i + 1), parent, (float(x), high, float(z))))
        parent = "tail%d" % (i + 1)
    for side in "LR":
        sign = 1.0 if side == "L" else -1.0
        shoulder, elbow, wrist, _, _, _ = wing_points(side)
        bones += [("wingarm_" + side, "chest", tuple(shoulder)),
                  ("wingfore_" + side, "wingarm_" + side, tuple(elbow))]
        bones += [("wingfin%d_%s" % (k, side), "wingfore_" + side, tuple(wrist)) for k in (1, 2, 3, 4)]

        def at(p):
            return (p[0] * sign, p[1], p[2])

        bones += [("arm_" + side, "chest", at(FRONT["shoulder"])), ("forearm_" + side, "arm_" + side, at(FRONT["elbow"])),
                  ("hand_" + side, "forearm_" + side, at(FRONT["wrist"])),
                  ("thigh_" + side, "hips", at(HIND["hip"])), ("shin_" + side, "thigh_" + side, at(HIND["knee"])),
                  ("hock_" + side, "shin_" + side, at(HIND["hock"])), ("foot_" + side, "hock_" + side, at(HIND["ball"]))]
    return bones


def neck_skin(q):
    """How much each point of the standing dragon follows the head, the upper neck and the lower
    neck: the neck is cut across at each of its joints, so its front and back bend together."""
    y, z = q[:, 1], q[:, 2]
    # The skull: everything ahead of the neck's top, and the spikes of the cheeks under it.
    head = np.maximum(smooth(-7, 7, (z - 122) - (y - 212) * 0.06) * smooth(146, 156, y),
                      smooth(100, 106, z) * smooth(173, 179, y) * (1 - smooth(201, 207, y)))
    above_root = smooth(-11, 11, (y - 140) * 0.94 + (z - 95) * 0.33) * smooth(40, 58, z) * smooth(118, 136, y)
    above_middle = smooth(-11, 11, (y - 188) * 0.916 + (z - 90) * 0.40)
    neck = (1 - head) * above_root
    return head, neck * above_middle, neck * (1 - above_middle)


def body_weights(source, standing, s, skull):
    """{bone: share} arrays for points of the kept body: where they were on the source, where they
    stand, how far down the spine, and which belong to the head whatever their place."""
    head, upper, lower = neck_skin(standing)
    head = np.where(skull, 1.0, head)
    upper, lower = np.where(skull, 0.0, upper), np.where(skull, 0.0, lower)
    # The lower jaw: under the line of the mouth, ahead of its corner.
    rel = source - dragon.SKULL
    across, up, forward = rel @ dragon.SIDE, rel @ dragon.RISE, rel @ dragon.AHEAD
    lip = np.interp(up, [-33.0, -22.0, -15.5, -12.0], [13.5, 7.0, 4.4, 2.0])
    jaw = head * (np.abs(across) < 14) * (up < -12.5) * (up > -44) * smooth(1.5, -1.5, forward - lip) * (forward > -12)
    out = {"jaw": jaw, "head": head - jaw, "neck2": upper, "neck1": lower}
    rest = np.clip(1 - head - upper - lower, 0, 1)
    # Down the tail, each bone takes over from the one before it about its own joint.
    knots = TAIL_AT
    tail = smooth(knots[0] - 22, knots[0] + 14, s)
    for i in range(6):
        low = smooth(knots[i] - 16, knots[i] + 16, s) if i else 1.0
        high = 1 - smooth(knots[i + 1] - 16, knots[i + 1] + 16, s) if i < 5 else 1.0
        out["tail%d" % (i + 1)] = rest * tail * low * high
    trunk = rest * (1 - tail)
    z = standing[:, 2]
    front = smooth(32, 58, z)
    back = 1 - smooth(-2, 30, z)
    out["chest"] = trunk * front
    out["hips"] = trunk * back
    out["spine"] = trunk * np.clip(1 - front - back, 0, 1)
    return out

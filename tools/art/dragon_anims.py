"""The standing dragon's clips, on the ground and in the air.

Every pose comes from a handful of plain numbers: where the body is and how it leans, how the
spine, neck and tail bend, how wide the jaw gapes, a shape for the wings, and where each paw
stands or, in the air, how the leg hangs. Clips are those numbers over time, smoothed through
their keys, with waves running down the tail and neck on top. Paws on the ground are placed
exactly and the legs solved back from them, so nothing slides.

Distances are the model's own units, about 77 to a metre.
"""
import numpy as np

import dragon
import dragon_stand
from glb_tools import axis_quat, mat_quat, quat_mat, quat_mul, slerp

TAU = np.pi * 2
FLY_HIGH = 185.0  # about 2.4 m
# How near the floor each joint of the tail, down to its blade's point, may come.
TAIL_CLEAR = (24.0, 20.0, 17.0, 14.0, 12.0, 11.0)


def turned(x=0.0, y=0.0, z=0.0):
    """A turn: nod (+ down), then head round (+ to its left)."""
    return quat_mul(quat_mul(axis_quat("y", y), axis_quat("x", x)), axis_quat("z", z))


def inverse(q):
    return q * np.array([-1, -1, -1, 1])


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return float(t * t * (3 - 2 * t))


def off_floor(y, clear, give=16.0):
    """A height no lower than clear, eased into over the last `give` above it."""
    return y if y >= clear + give else clear + give * float(np.exp((y - clear - give) / give))


def lifted(way, rise_to):
    """way with its height changed to rise_to, its length and heading kept."""
    length = np.linalg.norm(way)
    rise_to = np.clip(rise_to, -length, length)
    flat = way * (1, 0, 1)
    flat = flat / max(np.linalg.norm(flat), 1e-9)
    return flat * np.sqrt(length * length - rise_to * rise_to) + (0, rise_to, 0)


def between(a, b):
    """The shortest turn that takes direction a onto direction b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    q = np.array([*np.cross(a, b), 1.0 + float(a @ b)])
    return q / np.linalg.norm(q)


def bump(u, start, end):
    """Nothing, up to one and back to nothing between start and end."""
    return float(np.sin(np.pi * np.clip((u - start) / (end - start), 0, 1)) ** 2)


def wave(u, times=1.0, phase=0.0):
    return float(np.sin(TAU * (u * times + phase)))


# ---------------------------------------------------------------- wing shapes
# Each as the left wing's: the arm's way and the way its under side faces, the forearm's the same,
# the four fingers' ways from the highest down and the side their skin faces under.
def _shape(arm, arm_n, fore, fore_n, fins, fin_n):
    return np.array([arm, arm_n, fore, fore_n, *fins, fin_n], float)


_UP = _shape((0.62, 0.77, 0.08), (0.77, -0.64, 0.0), (0.5, 0.86, -0.08), (0.86, -0.5, 0.0),
             ((0.36, 0.72, -0.59), (0.3, 0.34, -0.89), (0.22, -0.05, -0.97), (0.1, -0.4, -0.91)), (0.82, -0.55, 0.05))
_MID = _shape((0.93, 0.2, 0.26), (0.1, -1.0, 0.05), (0.98, 0.14, -0.05), (0.1, -1.0, 0.05),
              ((0.86, 0.08, -0.5), (0.6, 0.02, -0.8), (0.36, -0.02, -0.93), (0.14, -0.05, -0.99)), (0.0, -1.0, 0.05))
# The bottom of the beat stops just under level and stays wide: deeper, the skin runs through the legs.
_DOWN = _shape((0.95, -0.2, 0.24), (-0.2, -0.98, 0.0), (0.93, -0.34, 0.13), (-0.34, -0.94, 0.0),
               ((0.82, -0.38, -0.42), (0.7, -0.28, -0.66), (0.55, -0.14, -0.82), (0.42, 0.02, -0.91)), (-0.35, -0.94, 0.05))
_RISE = _shape((0.74, 0.36, -0.1), (0.3, -0.95, 0.0), (0.52, 0.32, 0.55), (0.2, -0.98, 0.0),
               ((0.36, -0.22, -0.9), (0.28, -0.44, -0.85), (0.2, -0.6, -0.77), (0.1, -0.7, -0.7)), (0.2, -0.97, 0.0))
# On the ground: the arm laid back, the wrist stood high over the shoulder, the fan drawn in behind.
_FOLD = _shape((0.3, 0.45, -0.84), (0.95, -0.25, 0.1), (0.1, 0.62, 0.78), (0.98, -0.1, 0.0),
               ((0.16, 0.06, -0.98), (0.15, -0.14, -0.98), (0.13, -0.35, -0.93), (0.1, -0.56, -0.82)), (1.0, -0.05, 0.0))
# Held shut: the first form's, chained.
_SHUT = _shape((0.16, 0.24, -0.96), (0.98, -0.2, 0.0), (0.05, 0.56, 0.83), (1.0, -0.05, 0.0),
               ((0.03, 0.0, -1.0), (0.03, -0.11, -0.99), (0.03, -0.23, -0.97), (0.02, -0.36, -0.93)), (1.0, 0.0, 0.0))
# Lying dead, spread slack over the ground.
_SLACK = _shape((0.84, -0.24, -0.3), (0.05, -1.0, 0.0), (0.9, -0.3, 0.2), (0.05, -1.0, 0.0),
                ((0.76, -0.04, -0.65), (0.56, -0.05, -0.83), (0.36, -0.05, -0.93), (0.16, -0.06, -0.98)),
                (0.0, -1.0, 0.0))
SHAPES = {"up": _UP, "mid": _MID, "down": _DOWN, "rise": _RISE, "fold": _FOLD, "shut": _SHUT, "slack": _SLACK}
# One beat: the top, half way down, the bottom, and the folded way back up.
BEAT = ((0.0, _UP), (0.22, _MID), (0.45, _DOWN), (0.72, _RISE))


def beat(p):
    p %= 1.0
    count = len(BEAT)
    i = max(k for k in range(count) if BEAT[k][0] <= p)

    def key(k):
        return BEAT[k % count][0] + (k // count), BEAT[k % count][1]

    (t0, a), (t1, b), (t2, c), (t3, d) = (key(k) for k in (i - 1, i, i + 1, i + 2))
    h = t2 - t1
    f = (p - t1) / h
    m1, m2 = (c - a) / (t2 - t0) * h, (d - b) / (t3 - t1) * h
    return ((2 * f ** 3 - 3 * f * f + 1) * b + (f ** 3 - 2 * f * f + f) * m1
            + (-2 * f ** 3 + 3 * f * f) * c + (f ** 3 - f * f) * m2)


# ---------------------------------------------------------------- legs in the air
# Each joint's nod from how it stands.
AIR = {
    # streaming back, for going somewhere
    "tuck": {"arm": 22, "forearm": -34, "hand": 90, "thigh": 70, "shin": -46, "hock": 98, "foot": 26},
    # hanging under it as it hovers
    "dangle": {"arm": 34, "forearm": -18, "hand": 44, "thigh": 24, "shin": 8, "hock": -8, "foot": 38},
    # all four reaching to seize
    "seize": {"arm": -52, "forearm": -34, "hand": -16, "thigh": -48, "shin": 22, "hock": -18, "foot": -14},
}

# The paw on the ground: where its toes are and, from there, its joints.
TOE = {"arm": np.array((52.0, 0.0, 102.0)), "thigh": np.array((49.0, 0.0, 20.0))}


class Puppet:
    def __init__(self, glb, legs):
        self.glb, self.legs = glb, legs
        self.rest = glb.pose()
        self.parents = glb.parents()
        self.id = {n.get("name"): i for i, n in enumerate(glb.g["nodes"])}
        self.wing_rest = {}
        for side in "LR":
            shoulder, elbow, wrist, tips, _, out = dragon_stand.wing_points(side)
            normal = dragon.unit(np.cross(tips[0] - wrist, tips[2] - wrist))
            if normal @ out < 0:
                normal = -normal
            self.wing_rest[side] = [(elbow - shoulder, normal), (wrist - elbow, normal)] + [
                (tip - wrist, normal) for tip in tips]
        # The far end of the tail's blade, from its last joint.
        points = np.vstack([p for _, _, p in glb.points(self.rest)])
        last = glb.worlds(self.rest)[self.id["tail6"]][:3, 3]
        self.tail_point = points[points[:, 2].argmin()] - last

    # ---- one joint
    def set(self, pose, bone, q):
        node = self.id[bone]
        t, _, s = pose[node]
        pose[node] = (t, q, s)

    def facing(self, pose, node):
        m = self.glb.worlds(pose)[node][:3, :3]
        return mat_quat(m / np.linalg.norm(m, axis=0))

    def look(self, pose, bone, q):
        """Sets a bone's turn in the world, whatever its parents do."""
        node = self.id[bone]
        self.set(pose, bone, quat_mul(inverse(self.facing(pose, self.parents[node])), q))

    # ---- the whole of it
    def __call__(self, v):
        pose = list(self.rest)
        # The body leans and turns about a point inside it, then moves.
        body = turned(v["pitch"], v["yaw"], v["roll"])
        pivot = np.array((0.0, 96.0, v["pivot"]))
        _, _, s = pose[self.id["root"]]
        pose[self.id["root"]] = (np.array((v["dx"], v["dy"], v["dz"])) + pivot - quat_mat(body) @ pivot, body, s)
        for bone in ("hips", "spine", "chest", "neck1", "neck2"):
            self.set(pose, bone, turned(v[bone + "_x"], v[bone + "_y"], v[bone + "_z"]))
        # The head holds its own level and aim while the neck under it moves.
        self.look(pose, "head", turned(v["head_x"], v["head_y"] + v["yaw"], v["head_z"] + v["roll"] * 0.5))
        self.set(pose, "jaw", turned(v["jaw"]))
        for i in range(6):
            n = "tail%d" % (i + 1)
            x = v["tail_x"] / 4 * (1 if i < 4 else 0.0) + v["tail_curl"] * (i / 5.0) ** 2 + v[n + "_x"]
            y = v["tail_y"] / 6 + v[n + "_y"]
            self.set(pose, n, turned(x, y))
        self.lay_tail(pose)
        for side, sign in (("L", 1.0), ("R", -1.0)):
            self.wing(pose, v, side, sign)
            self.leg(pose, v, "f" + side.lower(), side, sign)
            self.leg(pose, v, "h" + side.lower(), side, sign)
        return pose

    def lay_tail(self, pose):
        """Lets no stretch of the tail through the floor: from the root out, each is turned up
        as far as it needs to lie on it."""
        for i, clear in enumerate(TAIL_CLEAR):
            node = self.id["tail%d" % (i + 1)]
            worlds = self.glb.worlds(pose)
            here = worlds[node][:3, 3]
            if i < 5:
                way = worlds[self.id["tail%d" % (i + 2)]][:3, 3] - here
            else:
                way = worlds[node][:3, :3] @ self.tail_point
            end = here[1] + way[1]
            if end < clear + 16.0:
                self.legs.turn(pose, node, between(way, lifted(way, off_floor(end, clear) - here[1])))

    def wing(self, pose, v, side, sign):
        flip = np.array((sign, 1.0, 1.0))
        total = sum(v["w_" + name] for name in list(SHAPES) + ["beat"]) or 1.0

        def shape(lag):
            out = sum(v["w_" + name] * SHAPES[name] for name in SHAPES if v["w_" + name] > 1e-4)
            if v["w_beat"] > 1e-4:
                out = out + v["w_beat"] * beat(v["beat"] - lag)
            out = out / total
            if side == "L" and v["limp"] > 1e-4:  # struck: that wing hangs slack whatever the other does
                out = out * (1 - v["limp"]) + SHAPES["slack"] * v["limp"]
            if abs(v["wing_lean"]) > 1e-6:  # the shapes are the world's: this lays them along a steep body
                out = out @ quat_mat(turned(v["wing_lean"])).T
            return out

        def frame(way, normal):
            x = dragon.unit(way)
            z = dragon.unit(normal - x * (normal @ x))
            return np.stack([x, np.cross(z, x), z], 1)

        def aim(bone, rest, way, normal):
            """way and normal as they are on this side of the dragon."""
            self.look(pose, bone, mat_quat(frame(way, normal) @ frame(*rest).T))

        now = shape(0.0)
        rest = self.wing_rest[side]
        aim("wingarm_" + side, rest[0], now[0] * flip, now[1] * flip)
        aim("wingfore_" + side, rest[1], now[2] * flip, now[3] * flip)
        worlds = self.glb.worlds(pose)
        wrist = worlds[self.id["wingfin1_" + side]][:3, 3]
        for k in range(4):
            late = shape(0.025 * (k + 1))  # each finger follows the one above it
            length = np.linalg.norm(rest[2 + k][0]) + 16.0  # and the claw on its end
            way = dragon.unit(late[4 + k] * flip) * length
            # A tip that would go under the floor trails along it instead.
            if wrist[1] + way[1] < 8.0 + 16.0:
                way = lifted(way, off_floor(wrist[1] + way[1], 8.0) - wrist[1])
            aim("wingfin%d_%s" % (k + 1, side), rest[2 + k], way, late[8] * flip)

    def leg(self, pose, v, name, side, sign):
        front = name[0] == "f"
        bones = ("arm", "forearm", "hand") if front else ("thigh", "shin", "hock", "foot")
        ids = [self.id[b + "_" + side] for b in bones]
        air = v["air"]
        if air < 0.999:
            joints = dragon_stand.FRONT if front else dragon_stand.HIND
            toe_rest = TOE[bones[0]] * (sign, 1, 1)
            toe = toe_rest + (v[name + "_x"] * sign, v[name + "_y"], v[name + "_z"])
            flat = turned(y=v[name + "_yaw"] * sign)
            tip = quat_mat(quat_mul(flat, turned(v[name + "_p"])))

            def joint(key):
                return toe + tip @ (np.array(joints[key]) * (sign, 1, 1) - toe_rest)

            if front:
                self.legs.reach(pose, *ids, joint("wrist"), np.array((0.45 * sign, 0.1, -1.0)))
                self.look(pose, "hand_" + side, quat_mul(flat, turned(v[name + "_p"])))
            else:
                ball = joint("ball")
                bent = quat_mat(quat_mul(flat, turned(v[name + "_p"] * 0.55)))
                hock = ball + bent @ ((np.array(joints["hock"]) - np.array(joints["ball"])) * (sign, 1, 1))
                self.legs.reach(pose, ids[0], ids[1], ids[2], hock, np.array((0.3 * sign, 0.0, 1.0)))
                self.legs.aim(pose, ids[2], ids[3], ball - self.legs.at(pose, ids[2]))
                self.look(pose, "foot_" + side, quat_mul(flat, turned(v[name + "_p"])))
        if air > 0.001:
            total = sum(v["a_" + k] for k in AIR) or 1.0
            for bone, node in zip(bones, ids):
                nod = sum(v["a_" + k] * AIR[k][bone] for k in AIR) / total
                splay = 0.0
                if bone in ("arm", "thigh"):
                    nod += v["sway"] * (1.0 if side == "L" else 0.8)
                    splay = v["splay"] * sign
                t, q, s = pose[node]
                hung = turned(nod, 0.0, splay)
                pose[node] = (t, slerp(q, hung, air) if air < 0.999 else hung, s)


# ---------------------------------------------------------------- the numbers over time
NUMBERS = ("dx dy dz pitch yaw roll pivot hips_x hips_y hips_z spine_x spine_y spine_z chest_x chest_y chest_z "
           "neck1_x neck1_y neck1_z neck2_x neck2_y neck2_z head_x head_y head_z jaw tail_x tail_y tail_curl "
           "air sway splay beat wing_lean limp a_tuck a_dangle a_seize").split()
NUMBERS += ["tail%d_%s" % (i, a) for i in range(1, 7) for a in "xy"]
NUMBERS += ["%s_%s" % (leg, k) for leg in ("fl", "fr", "hl", "hr") for k in ("x", "y", "z", "p", "yaw")]
NUMBERS += ["w_" + name for name in list(SHAPES) + ["beat"]]


def frame(u, wing="fold", **numbers):
    """A key: at u, these numbers (the rest nothing) and this wing shape, or a blend of shapes."""
    out = {name: 0.0 for name in NUMBERS}
    out["pivot"] = 20.0
    if not any(k in numbers for k in ("a_tuck", "a_seize", "a_dangle")):
        out["a_dangle"] = 1.0
    for name, share in ({wing: 1.0} if isinstance(wing, str) else wing).items():
        out["w_" + name] = share
    unknown = set(numbers) - set(out)
    assert not unknown, unknown
    out.update(numbers)
    return u, out


def track(*frames):
    """The numbers at any u, through the keys: smooth, and never past a key's own value."""
    times = np.array([f[0] for f in frames])
    values = np.array([[f[1][n] for n in NUMBERS] for f in frames])
    steps = np.diff(times)
    slopes = np.diff(values, axis=0) / steps[:, None]
    lean = np.zeros_like(values)
    for i in range(1, len(frames) - 1):
        before, after = slopes[i - 1], slopes[i]
        a, b = steps[i - 1], steps[i]
        same = before * after > 0
        w1, w2 = 2 * b + a, b + 2 * a
        lean[i][same] = (w1 + w2) / (w1 / before[same] + w2 / after[same])
    wings = NUMBERS.index("beat")  # a beat under way carries straight on into and out of a clip
    lean[0][wings], lean[-1][wings] = slopes[0][wings], slopes[-1][wings]

    def at(u):
        u = float(np.clip(u, 0.0, 1.0))
        i = int(np.clip(np.searchsorted(times, u, "right") - 1, 0, len(frames) - 2))
        h = steps[i]
        f = (u - times[i]) / h
        row = ((2 * f ** 3 - 3 * f * f + 1) * values[i] + (f ** 3 - 2 * f * f + f) * h * lean[i]
               + (-2 * f ** 3 + 3 * f * f) * values[i + 1] + (f ** 3 - f * f) * h * lean[i + 1])
        return dict(zip(NUMBERS, row))
    return at


def sweep_tail(v, u, side=0.0, up=0.0, times=1.0, lag=0.11):
    """A wave running out along the tail: each joint behind the one before it and swinging wider."""
    for i in range(6):
        wide = 0.45 + i / 6.0
        v["tail%d_y" % (i + 1)] += side * wide * wave(u, times, -lag * i)
        v["tail%d_x" % (i + 1)] += up * wide * wave(u, times, -lag * i + 0.25)


# ---------------------------------------------------------------- on the ground
def idle(wing):
    base = track(frame(0.0, wing), frame(1.0, wing))
    look = track(frame(0.0), frame(0.1), frame(0.24, head_y=26), frame(0.38, head_y=24, head_x=-3), frame(0.52),
                 frame(0.62, head_y=-22, head_x=4), frame(0.76, head_y=-20), frame(0.9), frame(1.0))

    def at(u):
        v = base(u)
        seen = look(u)
        breath_in = wave(u, 2)
        late = wave(u, 2, -0.1)
        v["dy"] = 1.6 * breath_in
        v["dx"] = 3.0 * wave(u)
        v["roll"] = 0.9 * wave(u, 1, -0.05)
        v["spine_x"], v["chest_x"] = 0.8 * breath_in, -1.8 * breath_in
        v["head_y"], v["head_x"] = seen["head_y"], seen["head_x"] + 3 * late - 4 * bump(u, 0.40, 0.48)
        v["neck1_y"], v["neck2_y"] = 0.22 * look((u + 0.04) % 1)["head_y"], 0.3 * look((u + 0.02) % 1)["head_y"]
        v["neck1_x"], v["neck2_x"] = 2.5 * late, -1.5 * wave(u, 2, -0.2)
        v["jaw"] = 13 * bump(u, 0.40, 0.48) + 2 * max(breath_in, 0)
        sweep_tail(v, u, side=6.0, up=1.2)
        v["tail6_x"] += 14 * bump(u, 0.55, 0.68)
        # A shuffle of the wings and a paw lifted and set down again, so that it is never a statue.
        if wing == "fold":
            ruffle = bump(u, 0.64, 0.82)
            v["w_fold"], v["w_mid"] = 1 - 0.22 * ruffle, 0.22 * ruffle
        v["fr_y"], v["fr_p"] = 11 * bump(u, 0.80, 0.90), 28 * bump(u, 0.79, 0.90)
        return v
    return at


def walk(wing):
    base = track(frame(0.0, wing), frame(1.0, wing))
    stride, duty = 50.0, 0.72
    # A walking reptile's order: a hind paw, then the fore paw of the same side, then the other side.
    order = {"hl": 0.0, "fl": 0.25, "hr": 0.5, "fr": 0.75}

    def at(u):
        v = base(u)
        for leg, start in order.items():
            here = (u - start) % 1.0
            if here < duty:
                t = here / duty
                v[leg + "_z"] = stride / 2 - stride * t
                v[leg + "_p"] = 30 * smooth(0.74, 1.0, t)  # the heel peels up off planted toes
            else:
                t = (here - duty) / (1 - duty)
                v[leg + "_z"] = -stride / 2 + stride * (t * t * (3 - 2 * t))
                v[leg + "_y"] = (20 if leg[0] == "f" else 17) * np.sin(np.pi * t) ** 0.85
                v[leg + "_p"] = float(np.interp(t, [0.0, 0.3, 0.75, 1.0], [30, 46, -14, 0]))
        # The weight rides over whichever side is holding it, the shoulders against the hips.
        side = wave(u, 1, 0.06)
        v["dy"] = -3.0 + 2.6 * wave(u, 2, 0.1)
        v["dx"] = 4.5 * side
        v["roll"] = 1.6 * side
        v["hips_y"], v["hips_z"] = 5.0 * wave(u, 1, 0.25), 2.5 * side
        v["spine_y"], v["chest_y"] = -3.5 * wave(u, 1, 0.25), -4.5 * wave(u, 1, 0.2)
        v["pitch"] = 1.2 * wave(u, 2, 0.3)
        v["neck1_x"] = 9 + 3.0 * wave(u, 2, -0.02)
        v["neck1_y"], v["neck2_y"] = 3.5 * wave(u, 1, 0.15), 2.0 * wave(u, 1, 0.05)
        v["neck2_x"] = -2.5 * wave(u, 2, -0.12)
        v["head_x"] = 4 + 3.0 * wave(u, 2, -0.2)
        v["head_y"] = 3.0 * wave(u, 1, -0.05)
        v["jaw"] = 3 + 2 * wave(u, 2)
        v["tail_x"] = 4.0
        sweep_tail(v, u, side=9.0, up=1.4, lag=0.12)
        if wing == "fold":
            jog = max(wave(u, 2, 0.05), 0.0)
            v["w_fold"], v["w_mid"] = 1 - 0.07 * jog, 0.07 * jog
        return v
    return at


def bite(wing):
    """Draws back and up, throws itself forward jaws open, shuts them and shakes what it holds."""
    flare = {"fold": 0.35, "up": 0.65} if wing == "fold" else "shut"
    brace = {"fold": 0.45, "mid": 0.25, "up": 0.3} if wing == "fold" else "shut"
    keys = track(
        frame(0.0, wing),
        frame(0.26, flare, dz=-24, dy=-7, pitch=-7, neck1_x=-24, neck2_x=16, head_x=-10, head_y=-10, jaw=24,
              tail_x=18, fr_y=6, fr_p=18),
        frame(0.37, flare, dz=-28, dy=-9, pitch=-8, neck1_x=-29, neck2_x=19, head_x=-12, head_y=-13, jaw=40,
              tail_x=22, fr_y=30, fr_z=4, fr_p=34),
        frame(0.47, brace, dz=34, dy=-17, pitch=9, chest_x=9, neck1_x=40, neck2_x=12, head_x=17, jaw=50,
              tail_x=-6, fr_y=8, fr_z=40, fr_p=-16),
        frame(0.515, brace, dz=37, dy=-19, pitch=10, chest_x=10, neck1_x=44, neck2_x=12, head_x=21, jaw=0,
              tail_x=-8, fr_z=40),
        frame(0.70, brace, dz=24, dy=-12, pitch=4, chest_x=4, neck1_x=24, neck2_x=4, head_x=2, jaw=4, fr_z=40),
        frame(0.86, wing, dz=5, dy=-2, neck1_x=4, fr_y=15, fr_z=17, fr_p=26),
        frame(1.0, wing))

    def at(u):
        v = keys(u)
        shaking = bump(u, 0.53, 0.74)
        v["head_z"] += 20 * shaking * wave(u, 11)
        v["head_y"] += 13 * shaking * wave(u, 11, 0.12)
        v["neck2_y"] += 8 * shaking * wave(u, 11)
        sweep_tail(v, u, side=11 * bump(u, 0.3, 0.9), times=2.0)
        return v
    return at


def breath():
    """Rears on its hind legs to draw air in, comes down on both fore paws and pours it out from
    side to side."""
    keys = track(
        frame(0.0),
        frame(0.10, pivot=-8, dy=-12, neck1_x=16, head_x=10),
        frame(0.25, {"up": 0.7, "mid": 0.3}, pivot=-8, pitch=-22, dy=5, dz=-12, chest_x=-8, neck1_x=-22,
              neck2_x=-6, head_x=-20, jaw=9, tail_x=14, fl_y=44, fl_z=4, fl_p=42, fr_y=52, fr_z=10, fr_p=46),
        frame(0.32, "up", pivot=-8, pitch=-25, dy=7, dz=-14, chest_x=-11, neck1_x=-30, neck2_x=-8, head_x=-28,
              jaw=12, tail_x=18, fl_y=50, fl_z=8, fl_p=48, fr_y=58, fr_z=14, fr_p=52),
        frame(0.41, {"mid": 0.75, "up": 0.25}, pitch=8, dy=-19, dz=14, chest_x=7, neck1_x=46, neck2_x=20,
              head_x=8, jaw=50, tail_x=-10, fl_x=7, fl_z=18, fr_x=7, fr_z=22),
        frame(0.80, {"mid": 0.65, "up": 0.35}, pitch=6, dy=-17, dz=12, chest_x=5, neck1_x=42, neck2_x=18,
              head_x=6, jaw=48, tail_x=-6, fl_x=7, fl_z=18, fr_x=7, fr_z=22),
        frame(0.90, "fold", dy=-6, neck1_x=12, head_x=-4, jaw=10, fl_y=7, fl_z=8, fl_p=18, fl_x=3, fr_x=7, fr_z=22),
        frame(1.0))
    aim = track(frame(0.0), frame(0.42), frame(0.55, head_y=38), frame(0.71, head_y=-38), frame(0.83), frame(1.0))

    def at(u):
        v = keys(u)
        v["head_y"] += aim(u)["head_y"]
        v["neck1_y"] += 0.28 * aim(u + 0.03)["head_y"]
        v["neck2_y"] += 0.35 * aim(u + 0.015)["head_y"]
        v["chest_y"] += 0.12 * aim(u + 0.045)["head_y"]
        force = smooth(0.40, 0.45, u) * (1 - smooth(0.76, 0.82, u))
        v["head_x"] += 2.6 * force * wave(u, 23)
        v["jaw"] += 4 * force * wave(u, 19, 0.3)
        v["chest_z"] += 1.8 * force * wave(u, 27)
        v["dz"] += 1.8 * force * wave(u, 21)
        v["w_mid"] = max(v["w_mid"] + 0.07 * force * wave(u, 17), 0)
        v["w_up"] = max(v["w_up"] - 0.07 * force * wave(u, 17), 0)
        sweep_tail(v, u, side=8.0, times=2.0)
        return v
    return at


def roar():
    keys = track(
        frame(0.0),
        frame(0.17, "shut", pivot=-8, dy=-22, pitch=5, neck1_x=32, neck2_x=12, head_x=22, tail_x=-8),
        frame(0.34, "up", pivot=-8, pitch=-36, dy=9, chest_x=-9, neck1_x=-20, neck2_x=-4, head_x=-34, jaw=50,
              tail_x=24, fl_y=66, fl_z=18, fl_x=8, fl_p=40, fr_y=74, fr_z=22, fr_x=8, fr_p=46),
        frame(0.50, {"mid": 0.75, "up": 0.25}, pivot=-8, pitch=-39, dy=11, chest_x=-10, neck1_x=-22, neck2_x=-5,
              head_x=-38, jaw=52, tail_x=26, fl_y=56, fl_z=26, fl_x=10, fl_p=20, fr_y=80, fr_z=18, fr_x=8, fr_p=50),
        frame(0.70, {"mid": 0.5, "up": 0.5}, pivot=-8, pitch=-34, dy=8, chest_x=-8, neck1_x=-12, neck2_x=0,
              head_x=-26, jaw=46, tail_x=22, fl_y=68, fl_z=20, fl_x=8, fl_p=44, fr_y=60, fr_z=26, fr_x=10, fr_p=30),
        frame(0.84, {"mid": 0.5, "fold": 0.5}, pitch=5, dy=-20, neck1_x=24, neck2_x=8, head_x=14, jaw=12,
              tail_x=-8, fl_x=9, fl_z=8, fr_x=9, fr_z=10),
        frame(1.0))

    def at(u):
        v = keys(u)
        loud = smooth(0.34, 0.40, u) * (1 - smooth(0.66, 0.76, u))
        v["head_y"] += 9 * loud * wave(u, 7)
        v["head_z"] += 6 * loud * wave(u, 13)
        v["jaw"] += 4 * loud * wave(u, 17)
        v["neck1_y"] += 6 * loud * wave(u, 7, -0.1)
        sweep_tail(v, u, side=16 * bump(u, 0.2, 0.95), up=4 * loud, times=2.0)
        return v
    return at


def hit(wing):
    """Struck on the head and breast: snaps back and aside, gives ground on a fore leg, and comes
    back angry."""
    jolt = {"fold": 0.62, "mid": 0.38} if wing == "fold" else "shut"
    return track(
        frame(0.0, wing),
        frame(0.10, jolt, dz=-17, dy=-9, pitch=-6, yaw=5, roll=-3, chest_z=8, chest_y=8, neck1_x=-22,
              neck1_y=20, neck2_x=-10, head_x=-24, head_y=30, head_z=-26, jaw=28, tail_x=20, tail_y=18,
              fl_y=18, fl_z=-16, fl_p=24),
        frame(0.27, jolt, dz=-20, dy=-12, pitch=-3, yaw=4, roll=-2, chest_z=3, chest_y=4, neck1_x=4, neck1_y=10,
              head_x=12, head_y=13, head_z=-8, jaw=10, tail_x=6, tail_y=-10, fl_z=-24),
        frame(0.52, wing, dz=-9, dy=-5, neck1_x=12, neck2_x=4, head_x=9, head_y=-9, head_z=4, jaw=20, fl_z=-24),
        frame(0.76, wing, dz=-2, neck1_x=-3, head_x=-4, head_y=2, jaw=6, fl_y=12, fl_z=-10, fl_p=22),
        frame(1.0, wing))


def death(wing):
    """Takes the blow, roars once more without the breath for it, and its legs give way under it
    one end after the other; it rolls onto its side, the neck coming down last."""
    spread = {"mid": 0.6, "fold": 0.4} if wing == "fold" else "shut"
    lie = "slack" if wing == "fold" else "shut"
    down = dict(dy=-66, roll=20, pitch=2, hips_z=8, chest_z=6, neck1_x=52, neck1_y=10, neck2_x=30, neck2_y=8,
                head_x=12, head_y=18, head_z=40, jaw=18, tail_x=-4, tail_y=26,
                fl_x=24, fl_z=34, fr_x=34, fr_z=52, hl_x=26, hl_z=22, hr_x=34, hr_z=40)
    keys = track(
        frame(0.0, wing),
        frame(0.09, wing, dz=-16, dy=-6, pitch=-6, neck1_x=-14, head_x=-22, head_y=22, head_z=-18, jaw=30),
        frame(0.24, spread, dz=-8, dy=-4, pitch=-11, chest_x=-6, neck1_x=-26, neck2_x=-6, head_x=-34, jaw=42,
              tail_x=16),
        frame(0.34, spread, dz=-6, dy=-10, pitch=-6, neck1_x=-12, head_x=-10, head_z=10, jaw=26, tail_x=8),
        frame(0.50, spread, dy=-40, pitch=14, neck1_x=12, head_x=18, jaw=18, fl_x=14, fl_z=26, fr_x=18, fr_z=34),
        frame(0.64, {"slack": 0.6, "fold": 0.4} if wing == "fold" else "shut", dy=-58, pitch=6, roll=8,
              neck1_x=16, neck2_x=4, head_x=0, head_z=18, jaw=24, fl_x=20, fl_z=32, fr_x=28, fr_z=46,
              hl_x=20, hl_z=16, hr_x=26, hr_z=30),
        frame(0.78, lie, **down),
        frame(0.85, lie, **dict(down, dy=-59, neck1_x=40, neck2_x=22, head_z=30, jaw=30)),
        frame(0.93, lie, **down),
        frame(1.0, lie, **dict(down, jaw=12)))

    def at(u):
        v = keys(u)
        sweep_tail(v, u, side=10 * (1 - smooth(0.55, 0.9, u)), times=2.5)
        return v
    return at


# ---------------------------------------------------------------- in the air
def hovering(u):
    """One beat in place: the body sinks as the wings go up and is heaved as they come down."""
    heave = wave(u, 1, 0.75 - 0.45)  # highest when the stroke ends
    v = frame(0.0, "beat", air=1.0, a_dangle=1.0)[1]
    v.update(beat=u, dy=FLY_HIGH + 9.0 * heave, dz=-3.0 * wave(u, 1, 0.1), pitch=-27 - 2.5 * wave(u, 1, 0.2),
             chest_x=-3 * wave(u, 1, -0.1), neck1_x=18 + 4 * wave(u, 1, -0.15), neck2_x=9 - 3 * wave(u, 1, -0.3),
             head_x=9 - 2 * wave(u, 1, -0.4), jaw=4.0, tail_x=-6 + 8 * wave(u, 1, -0.2), tail_curl=15.0,
             sway=6 * wave(u, 1, -0.55), splay=4 + 3 * wave(u, 1, -0.3))
    sweep_tail(v, u, side=5.0, up=5.0, lag=0.13)
    return v


def flying(u):
    """Going forward: stretched out flat, legs trailing, long beats."""
    heave = wave(u, 1, 0.75 - 0.45)
    v = frame(0.0, "beat", air=1.0, a_tuck=1.0)[1]
    v.update(beat=u, dy=FLY_HIGH + 13.0 * heave, dz=7.0 * wave(u, 1, 0.55), pitch=5 + 4.0 * wave(u, 1, 0.1),
             spine_x=-2.5 * wave(u, 1, -0.1), chest_x=-2.5 * wave(u, 1, -0.2), neck1_x=40 - 4 * wave(u, 1, -0.12),
             neck2_x=4 - 4 * wave(u, 1, -0.28), head_x=2 - 2 * wave(u, 1, -0.4), jaw=5.0, tail_x=2.0,
             roll=2.5 * wave(u, 1, 0.3), sway=5 * wave(u, 1, -0.4), splay=2.0)
    sweep_tail(v, u, side=2.0, up=7.0, lag=0.14)
    return v


def _air_key(u, beat_at):
    """A key that is the hover's own first frame, so that a clip can leave it or come to it."""
    v = hovering(0.0)
    v["beat"] = beat_at
    return u, v


def takeoff():
    """Sinks onto its haunches with the wings raised, springs, and beats its way up."""
    keys = track(
        frame(0.0),
        frame(0.16, "beat", beat=0.0, dy=-34, pitch=3, neck1_x=24, neck2_x=8, head_x=8, tail_x=12, pivot=-8),
        frame(0.29, "beat", beat=0.45, dy=-4, dz=10, pitch=-24, neck1_x=-8, head_x=-6, tail_x=-14, jaw=14,
              pivot=-8),
        frame(0.40, "beat", beat=0.72, dy=36, dz=18, pitch=-31, neck1_x=6, air=0.75, sway=14, tail_x=-22),
        frame(0.54, "beat", beat=1.0, dy=52, dz=14, pitch=-28, neck1_x=20, neck2_x=10, air=1.0, sway=-6,
              tail_x=-24, tail_curl=6),
        frame(0.67, "beat", beat=1.45, dy=94, dz=8, pitch=-32, neck1_x=12, air=1.0, sway=12, tail_x=-18,
              tail_curl=10),
        frame(0.79, "beat", beat=1.72, dy=108, dz=4, pitch=-27, neck1_x=20, air=1.0, sway=-4, tail_x=-14,
              tail_curl=12),
        _air_key(1.0, 2.0))
    return keys


def land():
    """Comes down braking with great strokes, hind paws first, takes the weight deep and folds up."""
    keys = track(
        _air_key(0.0, 0.0),
        frame(0.16, "beat", beat=0.45, dy=124, pitch=-32, neck1_x=14, air=1.0, sway=10, tail_x=-10),
        frame(0.29, "beat", beat=0.72, dy=96, pitch=-30, neck1_x=20, air=1.0, sway=-4, tail_x=-6),
        frame(0.43, "beat", beat=1.0, dy=60, pitch=-27, neck1_x=20, air=0.6, sway=-14, tail_x=2, pivot=-8,
              fl_y=58, fl_p=20, fr_y=58, fr_p=20, hl_y=18, hl_p=24, hr_y=18, hr_p=24),
        frame(0.57, "beat", beat=1.45, dy=10, pitch=-20, neck1_x=6, air=0.0, pivot=-8, tail_x=12, jaw=10,
              fl_y=44, fl_z=20, fl_p=-12, fr_y=44, fr_z=20, fr_p=-12, hl_z=6, hr_z=6),
        frame(0.70, "mid", dy=-30, pitch=5, neck1_x=30, neck2_x=10, head_x=12, jaw=14, tail_x=-10,
              fl_x=8, fl_z=14, fr_x=8, fr_z=16),
        frame(0.82, {"fold": 0.6, "mid": 0.4}, dy=-8, neck1_x=-6, head_x=-8, fl_x=8, fl_z=14, fr_x=8, fr_z=16),
        frame(0.92, "fold", dy=-2, fl_y=8, fl_z=7, fl_x=4, fl_p=18, fr_x=8, fr_z=16),
        frame(1.0))
    return keys


def swoop():
    """From the hover: rears back, drops on its prey with all four claws and its jaws, and beats
    back up to where it was."""
    keys = track(
        _air_key(0.0, 0.0),
        frame(0.22, "beat", beat=1.0, dy=FLY_HIGH + 34, dz=-42, pitch=-42, neck1_x=-10, neck2_x=-4,
              head_x=-6, jaw=22, air=1.0, a_dangle=1.0, tail_x=-28, tail_curl=14, sway=10),
        frame(0.40, "rise", beat=1.25, dy=FLY_HIGH - 45, dz=30, pitch=20, neck1_x=30, neck2_x=10,
              head_x=12, jaw=46, air=1.0, a_seize=0.6, a_dangle=0.4, tail_x=16),
        frame(0.52, {"rise": 0.7, "mid": 0.3}, beat=1.3, dy=30, dz=86, pitch=24, chest_x=8, neck1_x=38,
              neck2_x=16, head_x=18, jaw=52, air=1.0, a_seize=1.0, tail_x=24, splay=12),
        frame(0.57, {"mid": 0.6, "down": 0.4}, beat=1.32, dy=24, dz=94, pitch=18, chest_x=10, neck1_x=40,
              neck2_x=18, head_x=22, jaw=0, air=1.0, a_seize=1.0, tail_x=18, splay=10),
        frame(0.72, "beat", beat=1.45, dy=62, dz=52, pitch=-30, neck1_x=14, head_x=-4, jaw=8, air=1.0,
              a_seize=0.3, a_dangle=0.7, sway=14, tail_x=-20, tail_curl=8),
        frame(0.86, "beat", beat=1.72, dy=FLY_HIGH - 36, dz=20, pitch=-32, neck1_x=16, air=1.0, sway=-6,
              tail_x=-18, tail_curl=10),
        _air_key(1.0, 2.0))

    def at(u):
        v = keys(u)
        v["head_z"] += 14 * bump(u, 0.57, 0.72) * wave(u, 13)
        return v
    return at


def animate(model, legs, sealed=False):
    """Gives the model its clips; `sealed` is the first form, its wings held shut: ground only."""
    puppet = Puppet(model.glb, legs)
    wing = "shut" if sealed else "fold"

    def clip(name, seconds, numbers, loop=False):
        model.clip(name, seconds, lambda u: puppet(numbers(u)), None, loop)

    clip("idle", 4.2, idle(wing), True)
    clip("walk", 2.2, walk(wing), True)
    clip("attack", 2.0, bite(wing))
    clip("hit", 0.75, hit(wing))
    clip("death", 3.4, death(wing))
    if sealed:
        return
    clip("breath", 3.4, breath())
    clip("roar", 3.2, roar())
    clip("takeoff", 2.4, takeoff())
    clip("hover", 1.3, hovering, True)
    clip("fly", 1.5, flying, True)
    clip("swoop", 2.6, swoop())
    clip("land", 2.3, land())


# ---------------------------------------------------------------- the boss's own moves
def held_shut(numbers):
    """The same move with the wings held shut, for the form shot out of the sky."""
    def at(u):
        v = numbers(u)
        for name in list(SHAPES) + ["beat"]:
            v["w_" + name] = 0.0
        v["w_shut"] = 1.0
        return v
    return at


def claw(wing):
    """A fore paw raked across in front of it, then the other back the other way: they pass its middle at
    CLAWS of the clip."""
    flare = {"fold": 0.4, "up": 0.6} if wing == "fold" else "shut"
    brace = {"fold": 0.5, "mid": 0.5} if wing == "fold" else "shut"

    def drawn(paw, side, **more):
        return dict(dz=-12, dy=-8, pitch=-10, yaw=-9 * side, chest_y=-12 * side, roll=3 * side, neck1_x=-14, neck2_x=8,
                    head_x=4, head_y=16 * side, jaw=20, tail_x=12, tail_y=14 * side,
                    **{paw + "_y": 74, paw + "_x": 44, paw + "_z": 6, paw + "_p": 34}, **more)

    def raking(paw, side, **more):
        return dict(dz=24, dy=-17, pitch=7, yaw=5 * side, chest_y=8 * side, neck1_x=20, neck2_x=6, head_x=8, jaw=34,
                    tail_x=-6, **{paw + "_y": 12, paw + "_x": -34, paw + "_z": 74, paw + "_p": -18}, **more)

    def through(paw, side, **more):
        return dict(dz=22, dy=-17, pitch=5, yaw=15 * side, chest_y=16 * side, roll=-3 * side, neck1_x=16, neck2_x=6,
                    head_x=6, head_y=-14 * side, jaw=16, tail_x=-4, tail_y=-16 * side,
                    **{paw + "_y": 14, paw + "_x": -92, paw + "_z": 44, paw + "_p": 6}, **more)

    keys = track(
        frame(0.0, wing), frame(0.19, flare, **drawn("fr", 1)), frame(0.25, flare, **dict(drawn("fr", 1), fr_y=80, dz=-15)),
        frame(0.32, brace, **raking("fr", 1)), frame(0.37, brace, **through("fr", 1)),
        frame(0.52, flare, **drawn("fl", -1, fr_z=16)), frame(0.57, flare, **dict(drawn("fl", -1, fr_z=16), fl_y=80, dz=-15)),
        frame(0.64, brace, **raking("fl", -1, fr_z=16)), frame(0.69, brace, **through("fl", -1, fr_z=16)),
        frame(0.85, wing, dz=5, dy=-4, neck1_x=6, fl_y=20, fl_z=8, fl_p=24, fl_x=-10, fr_z=10), frame(1.0, wing))

    def at(u):
        v = keys(u)
        sweep_tail(v, u, side=12 * bump(u, 0.1, 0.95), times=2.0)
        return v
    return at


def blended(first, second, share):
    return {k: first[k] + (second[k] - first[k]) * share for k in first}


def to_sky(v, share):
    """Throws the head right back, the neck under it straight so that the wide-open jaw is clear of it."""
    for name, value in (("pitch", -38), ("chest_x", -4), ("neck1_x", 12), ("neck2_x", -4), ("head_x", -123), ("jaw", 68)):
        v[name] += (value - v[name]) * share


def sky_roar():
    """The roar, at the sky."""
    whole = roar()

    def at(u):
        v = whole(u)
        loud = smooth(0.22, 0.36, u) * (1 - smooth(0.68, 0.80, u))
        to_sky(v, loud)
        v["head_x"] += 3 * loud * wave(u, 15)
        return v
    return at


# Laid out straight from the nose to the tail, the neck's bend taken out of it and all four legs streaming back.
STRETCHED = dict(chest_x=14, neck1_x=66, neck2_x=-48, tail_x=1, sway=42, air=1.0, a_tuck=1.0)


def fire_breath():
    """The breath with the head held up and out: its muzzle hangs well under the head's own level, so at none it
    would pour the fire down its own breast."""
    whole = breath()

    def at(u):
        v = whole(u)
        pour = smooth(0.34, 0.41, u) * (1 - smooth(0.80, 0.90, u))
        for name, value in (("neck1_x", 24), ("neck2_x", 2), ("head_x", -30), ("jaw", 58)):
            v[name] += (value - v[name]) * pour
        v["head_x"] += 2.0 * pour * wave(u, 23)
        return v
    return at


RISE_TIMES = (3.9, 2.5)  # seconds of the great roar and of the leap that comes out of it


def roar_and_rise():
    """Roars at the sky far harder than ever, its whole body shaking, crouches out of it and shoots straight
    up, stretched out from its nose to its tail with the wings laid back."""
    whole = sky_roar()
    first, second = RISE_TIMES
    total = first + second - 0.5
    arrow = dict(STRETCHED, pitch=-78, head_x=-126, jaw=8, wing_lean=-78)
    up = track(
        frame(0.0),
        frame(0.20, "up", dy=-36, pitch=-6, neck1_x=20, neck2_x=8, head_x=-24, tail_x=10, pivot=-8),
        frame(0.30, {"mid": 0.5, "down": 0.5}, dy=90, pitch=-52, neck1_x=36, neck2_x=-16, head_x=-92, jaw=10, tail_x=2,
              air=0.7, a_tuck=1.0, sway=20, wing_lean=-30),
        frame(0.42, "shut", dy=420, **arrow), frame(1.0, "shut", dy=420, **arrow))

    def at(u):
        t = u * total
        a = min(t / first, 1.0)
        v = whole(a)
        loud = smooth(0.30, 0.38, a) * (1 - smooth(0.70, 0.80, a))
        v["jaw"] += 6 * loud
        v["dy"] += 6 * loud
        v["head_x"] += 4 * loud * wave(t, 9)
        v["head_z"] += 6 * loud * wave(t, 7, 0.2)
        v["chest_z"] += 2.5 * loud * wave(t, 11)
        v["dx"] += 2.2 * loud * wave(t, 13)
        v["roll"] += 1.2 * loud * wave(t, 8)
        if t <= first - 0.5:
            return v
        b = (t - first + 0.5) / second
        return blended(v, up(b), smooth(0.0, 0.45, t - first + 0.5))
    return at, total


# Seconds of each clip that shoots the beam, and when in it each shot goes off.
AIR_SHOTS = (3.5, (1.2, 1.85, 2.5))
GROUND_SHOT = (3.7, (2.0,))


def shooting(air, wing="fold"):
    """The beam, shot straight out: before each shot it draws its head back a little, held high and well clear of its
    breast, then snaps it forward with the mouth wide open, and the shot kicks it back. Whoever plays it turns it to what it aims at."""
    whole, shots = AIR_SHOTS if air else GROUND_SHOT

    def at(u):
        t = u * whole
        v = hovering(u * 3) if air else frame(0.0, wing)[1]
        level, before = (-4.0, 0.0) if air else (-28.0, 0.1)
        ready = smooth(0.0, 0.45, t) * (1 - smooth(shots[-1] + 0.35, whole, t))
        for name, value in (("neck1_x", 34 if air else 14), ("neck2_x", -8), ("head_x", level), ("jaw", 18)):
            v[name] += (value - v[name]) * ready
        if not air:
            down = smooth(0.1, 0.9, t) * (1 - smooth(2.7, 3.6, t))
            v["dy"] -= 20 * down
            v["pitch"] += 3 * down
            v["tail_x"] += 10 * down
            for leg in ("fl", "fr"):
                v[leg + "_x"] += 12 * down
                v[leg + "_z"] += 8 * down
        for shot in shots:
            draw = smooth(before, shot - 0.14, t) * (1 - smooth(shot - 0.09, shot, t))
            snap = smooth(shot - 0.09, shot, t) * (1 - smooth(shot + 0.18, shot + 0.42, t))
            kick = smooth(shot, shot + 0.06, t) * (1 - smooth(shot + 0.08, shot + 0.42, t))
            v["neck1_x"] += -14 * draw + 14 * snap - 10 * kick
            v["head_x"] -= 8 * kick
            v["jaw"] += 8 * draw + 38 * snap
            v["dz"] += -8 * draw - (20 if air else 26) * kick
            v["pitch"] -= 5 * kick
            if not air:
                v["head_z"] += 1.5 * draw * wave(t, 12)
            before = shot + 0.2
        return v
    return at


# Seconds of the raking beam: it lights, reaches the far side, turns, is back, then the beast is spent until it
# draws breath again for the one great shot.
RAKE = dict(whole=12.4, lit=1.5, across=3.3, turn=3.6, back=5.4, spent=5.7, again=8.7, shot=11.0)


def raking_beam():
    """Rakes the beam slowly from one side to the other and back, hangs spent and panting, then gathers all it has
    left for a single shot that throws it back."""
    k = RAKE

    def at(u):
        t = u * k["whole"]
        v = frame(0.0, "shut")[1]
        first = smooth(0.0, 0.7, t) * (1 - smooth(k["back"] + 0.05, k["spent"] + 0.3, t))
        spent = smooth(k["back"] + 0.1, k["spent"] + 0.3, t) * (1 - smooth(k["again"], k["again"] + 0.8, t))
        last = smooth(k["again"], k["again"] + 0.9, t) * (1 - smooth(k["shot"] + 0.75, k["whole"], t))
        breath_in = 0.5 + 0.5 * wave(t, 1.25)
        for share, pose in (
                (first, dict(neck1_x=16, neck2_x=-8, head_x=-34, jaw=16, dy=-20, pitch=3, tail_x=10)),
                (spent, dict(neck1_x=44 - 5 * breath_in, neck2_x=6, head_x=-8 - 6 * breath_in, jaw=26 + 8 * breath_in,
                             dy=-34 + 6 * breath_in, pitch=5, chest_x=2 - 4 * breath_in, tail_x=-6)),
                (last, dict(neck1_x=8, neck2_x=-8, head_x=-30, jaw=20, dy=-24, pitch=1, tail_x=14))):
            for name, value in pose.items():
                v[name] += (value - v[name]) * share
        braced = max(first, spent, last)
        for leg in ("fl", "fr"):
            v[leg + "_x"] += 13 * braced
            v[leg + "_z"] += 9 * braced
        pour = smooth(k["lit"] - 0.1, k["lit"], t) * (1 - smooth(k["back"], k["back"] + 0.15, t))
        v["jaw"] += 40 * pour
        v["dz"] -= 9 * pour
        turn = (smooth(0.3, k["lit"] - 0.15, t) - 2 * smooth(k["lit"], k["across"], t) + 2 * smooth(k["turn"], k["back"], t)
                - smooth(k["back"] + 0.1, k["spent"] + 0.5, t))
        for name, value in (("head_y", 52), ("neck1_y", 13), ("neck2_y", 15), ("chest_y", 6)):
            v[name] += value * turn
        v["tail_y"] -= 24 * turn
        v["head_z"] += 2.2 * pour * wave(t, 11)
        v["chest_z"] += 1.4 * pour * wave(t, 9)
        shot = k["shot"]
        draw = smooth(k["again"] + 0.5, shot - 0.2, t) * (1 - smooth(shot - 0.09, shot, t))
        snap = smooth(shot - 0.09, shot, t) * (1 - smooth(shot + 0.6, shot + 1.0, t))
        kick = smooth(shot, shot + 0.09, t) * (1 - smooth(shot + 0.55, shot + 1.25, t))
        v["neck1_x"] += -20 * draw + 14 * snap - 12 * kick
        v["pitch"] += -7 * draw - 9 * kick
        v["dz"] += -14 * draw - 46 * kick
        v["jaw"] += 10 * draw + 46 * snap
        v["head_x"] -= 6 * kick
        v["head_z"] += 3.5 * draw * wave(t, 14)
        v["dx"] += 1.6 * draw * wave(t, 12)
        sweep_tail(v, u, side=5.0, times=6.0)
        return v
    return at


def dive():
    """From the hover: rears up, then drops like an arrow, stretched out from nose to tail, flattens out just
    above the ground, tears along it and climbs back. The wings never beat on the way: raised once, shut, and held so
    until it is well up again. Whoever plays it carries it forward."""
    swept = {"shut": 0.62, "mid": 0.38}
    flat = dict(STRETCHED, beat=0.1, dy=-14, pitch=2, head_x=-40, jaw=12, tail_x=6)
    keys = track(
        _air_key(0.0, 0.0),
        frame(0.15, "up", beat=0.1, dy=FLY_HIGH + 60, dz=-40, pitch=-40, neck1_x=0, neck2_x=0, head_x=-16, jaw=26, air=1.0,
              a_dangle=0.6, a_tuck=0.4, tail_x=-16, tail_curl=8, sway=10),
        frame(0.21, "up", beat=0.1, dy=FLY_HIGH + 66, dz=-30, pitch=0, chest_x=6, neck1_x=36, neck2_x=-20, head_x=4, jaw=20,
              air=1.0, a_tuck=1.0, sway=26),
        frame(0.267, swept, beat=0.1, dy=FLY_HIGH - 20, wing_lean=54, **dict(STRETCHED, pitch=54, head_x=14, jaw=10)),
        frame(0.31, swept, **flat), frame(0.50, swept, **dict(flat, pitch=0)),
        frame(0.625, swept, beat=0.1, dy=110, wing_lean=-40, **dict(STRETCHED, pitch=-44, head_x=-84)),
        frame(0.81, "up", beat=0.55, dy=FLY_HIGH - 10, pitch=-34, neck1_x=24, head_x=-14, air=1.0, a_tuck=0.5, a_dangle=0.5,
              tail_x=-10, tail_curl=6),
        _air_key(1.0, 1.0))

    def at(u):
        v = keys(u)
        skim = smooth(0.29, 0.33, u) * (1 - smooth(0.49, 0.55, u))
        sweep_tail(v, u, side=5 * skim, times=5.0)
        return v
    return at


DIVE = 2.4  # seconds


# ---------------------------------------------------------------- shot out of the sky
# Its changes of shape, played by levels/inferno/bosses/breaks/dragon_*.gd.
FALL = 1.1  # seconds of one flail on the way down
DOWNED_SECONDS = 2.4
RISE = 2.8
# Lying where it came down, on its breast with one side low and its neck along the ground.
DOWNED = dict(dy=-60, roll=11, pitch=1, hips_z=5, chest_z=4, neck1_x=46, neck2_x=24, head_x=10, jaw=18,
              tail_x=-4, tail_y=22, fl_x=26, fl_z=30, fr_x=30, fr_z=46, hl_x=24, hl_z=20, hr_x=30, hr_z=36)


def shot_fall(u):
    """Struck out of the sky: one wing beating at nothing while the other hangs, all four legs clawing at the
    air and the neck whipping. No height of its own: whoever plays it carries it down."""
    v = frame(0.0, "beat", air=1.0, a_dangle=0.5, a_seize=0.5)[1]
    v.update(beat=u, limp=1.0, pitch=-8 + 10 * wave(u), chest_z=6 * wave(u, 1, 0.3), neck1_x=4 + 22 * wave(u, 1, 0.2),
             neck1_y=16 * wave(u, 1, 0.05), neck2_x=-4 + 14 * wave(u, 1, 0.35), head_x=-12 + 16 * wave(u, 1, 0.5),
             head_y=18 * wave(u), jaw=34 + 10 * wave(u, 2), tail_x=-8 + 16 * wave(u, 1, 0.1), sway=26 * wave(u, 2),
             splay=12 + 8 * wave(u, 2, 0.25))
    sweep_tail(v, u, side=14.0, up=10.0)
    return v


def downed(wing):
    """Lies heaving: two hard breaths, the head trying to come up and dropping back, a hind paw scrabbling."""
    lie = "slack" if wing == "fold" else "shut"

    def at(u):
        v = frame(0.0, lie, **DOWNED)[1]
        ribs = wave(u, 2)
        v["chest_x"] -= 4.5 * ribs
        v["spine_x"] += 2.0 * ribs
        v["dy"] += 3.0 * ribs
        lift = bump(u, 0.18, 0.72)
        v["neck1_x"] -= 26 * lift
        v["neck2_x"] -= 14 * lift
        v["head_x"] -= 10 * lift
        v["jaw"] += 14 * lift + 5 * max(ribs, 0.0)
        v["head_y"] += 10 * wave(u)
        v["hl_y"] += 12 * bump(u, 0.40, 0.60)
        v["hl_z"] -= 14 * bump(u, 0.40, 0.66)
        if wing == "fold":
            twitch = bump(u, 0.55, 0.82)
            v["w_slack"], v["w_mid"] = 1 - 0.3 * twitch, 0.3 * twitch
        sweep_tail(v, u, side=9.0)
        return v
    return at


def rise():
    """Gets its fore paws under it, has one give and drops back, heaves up again breast first and haunches last,
    and shakes itself. Its wings are shut: the form it rises in."""
    keys = track(
        frame(0.0, "shut", **DOWNED),
        frame(0.20, "shut", **dict(DOWNED, dy=-44, roll=5, pitch=-9, neck1_x=30, neck2_x=10, head_x=20, jaw=28,
                                   fl_x=10, fl_z=16, fr_x=12, fr_z=22)),
        frame(0.34, "shut", **dict(DOWNED, dy=-56, roll=14, pitch=3, neck1_x=42, neck2_x=16, head_x=2, jaw=36,
                                   fl_x=26, fl_z=22, fr_x=12, fr_z=20)),
        frame(0.54, "shut", dy=-30, roll=3, pitch=-7, neck1_x=36, neck2_x=8, head_x=26, jaw=22, fl_x=8, fl_z=14,
              fr_x=8, fr_z=16, hl_x=12, hl_z=10, hr_x=12, hr_z=14, tail_x=8),
        frame(0.72, "shut", dy=-5, pitch=-3, neck1_x=14, head_x=10, jaw=8, fl_x=4, fl_z=8, fr_x=6, fr_z=10),
        frame(1.0, "shut"))

    def at(u):
        v = keys(u)
        shake = bump(u, 0.72, 0.98)
        v["roll"] += 6 * shake * wave(u, 11)
        v["chest_z"] += 6 * shake * wave(u, 11, 0.1)
        v["head_z"] += 16 * shake * wave(u, 11, 0.2)
        v["neck1_y"] += 8 * shake * wave(u, 11, -0.1)
        sweep_tail(v, u, side=12 * bump(u, 0.25, 0.95), times=2.0)
        return v
    return at


def air_roar():
    """A roar on the wing: it keeps itself up with two beats, the head thrown back and the breast filled."""
    def at(u):
        v = hovering(u * 2)
        loud = smooth(0.18, 0.34, u) * (1 - smooth(0.74, 0.92, u))
        for name, value in (("neck1_x", 2), ("neck2_x", -8), ("head_x", -52), ("jaw", 64)):
            v[name] += (value - v[name]) * loud
        v["chest_x"] -= 7 * loud
        v["head_z"] += 5 * loud * wave(u, 13)
        v["jaw"] += 4 * loud * wave(u, 17)
        return v
    return at


def boss_moves(model, legs, sealed=False):
    """The clips only the boss has, beside the ones above: not the enemy's, whose model is in the game. The
    first form has none of its own: it borrows the second's, as their bones are the same."""
    puppet = Puppet(model.glb, legs)

    def clip(name, seconds, numbers, loop=False):
        model.clip(name, seconds, lambda u: puppet(numbers(u)), None, loop)

    if sealed:
        clip("downed", DOWNED_SECONDS, downed("shut"), True)
        clip("rise", RISE, rise())
        clip("claw", 2.3, claw("shut"))
        clip("roar", 3.2, held_shut(sky_roar()))
        clip("laser", GROUND_SHOT[0], shooting(False, "shut"))
        clip("raking_beam", RAKE["whole"], raking_beam())
        return
    clip("claw", 2.3, claw("fold"))
    clip("shot_fall", FALL, shot_fall, True)
    clip("downed", DOWNED_SECONDS, downed("fold"), True)
    clip("air_roar", 2.6, air_roar())
    rising, seconds = roar_and_rise()
    clip("roar_rise", seconds, rising)
    clip("laser_air", AIR_SHOTS[0], shooting(True))
    clip("sky_roar", 3.2, sky_roar())
    clip("fire_breath", 3.4, fire_breath())
    clip("dive", DIVE, dive())

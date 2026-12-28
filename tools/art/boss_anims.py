"""The clips of the five bosses on two legs (tools/art/boss_drafts.py): idle, walk, attack, the
answer to a blow and death, each its own. The dragon's are dragon_anims.py's.

Turns are about the model's own axes (it looks down +Z, its left is +X): +x leans forward, or
swings a hanging limb back; +z raises the left arm outward, -z the right; +y turns towards its
left. Feet, and fists that bear weight, are placed rather than turned, so they stay where they
stand. A death is turned joint by joint and keeps its lowest point on the floor.
"""
import numpy as np

from build_inferno_bosses import track
from build_inferno_monsters import EASES, Legs, Model, between, keys, pose, rise, wave
from glb_tools import axis_quat, mat_quat, quat_mat, quat_mul, slerp

LEGS = (("thigh_L", "shin_L", "foot_L"), ("thigh_R", "shin_R", "foot_R"))
ARMS = (("upper_L", "fore_L", "hand_L"), ("upper_R", "fore_R", "hand_R"))


def turn(x=0.0, y=0.0, z=0.0, shift=None, grow=None):
    """One bone's change at a moment of a loop."""
    out = {"turn": [("x", x), ("y", y), ("z", z)]}
    if shift is not None:
        out["shift"] = shift
    if grow is not None:
        out["grow"] = grow
    return out


def both_sides(bone, x=0.0, y=0.0, z=0.0):
    """The same key for a left and a right bone, mirrored."""
    return {bone + "_L": pose(x, y, z), bone + "_R": pose(x, -y, -z)}


def landing(u, at, sharp=0.07):
    """1 at the moment `at` of a loop, gone a little way from it."""
    return float(np.exp(-((((u - at + 0.5) % 1.0) - 0.5) / sharp) ** 2))


def more(out, bone, x=0.0, y=0.0, z=0.0, grow=None):
    """Adds a tremor, or the like, to what a move's keys give a bone."""
    entry = out.setdefault(bone, {"turn": [("x", 0.0), ("y", 0.0), ("z", 0.0)], "shift": np.zeros(3),
                                  "grow": np.ones(3)})
    entry["turn"] = [(axis, degrees + add) for (axis, degrees), add in zip(entry["turn"], (x, y, z))]
    if grow is not None:
        entry["grow"] = entry["grow"] * np.array(grow, float)


def between_times(u, start, end, edge=0.04):
    """1 from start to end, eased in and out."""
    return rise(u, start, start + edge) * (1 - rise(u, end - edge, end))


def struck(move, *bones):
    """A blow taken: the keys' recoil, and the shock of it ringing through these bones."""
    def at(u):
        out = move(u)
        ring = rise(u, 0.02, 0.07) * np.exp(-max(u - 0.07, 0.0) / 0.09)
        for i, bone in enumerate(bones):
            more(out, bone, x=2.0 * ring * np.sin(u * 75 + i * 1.7), z=3.5 * ring * np.sin(u * 62 + i))
        return out
    return at


def spots(*frames):
    """Where a fist is through a move: (u, (x, y, z), flat) or (..., ease). flat 1: it lies the way
    it rests, knuckles to the floor; 0: it follows the forearm."""
    def at(u):
        i = 0
        while i < len(frames) - 2 and u > frames[i + 1][0]:
            i += 1
        a, b = frames[i], frames[i + 1]
        t = EASES[b[3] if len(b) > 3 else "smooth"](float(np.clip((u - a[0]) / max(b[0] - a[0], 1e-6), 0, 1)))
        here, there = np.array(a[1], float), np.array(b[1], float)
        return here + (there - here) * t, a[2] + (b[2] - a[2]) * t
    return at


def swept(*frames):
    """spots() that run on through their frames instead of stopping at each, for a fist in full swing."""
    along = track(*((u, dict(spot=spot, flat=flat), "flow") for u, spot, flat in frames))
    return lambda u: (along(u)["spot"], float(along(u)["flat"]))


class Body:
    """A rigged boss and what its clips need."""

    def __init__(self, glb):
        self.glb = glb
        self.model = Model(glb)
        self.legs = Legs(glb)
        self.rest = self.model.base()
        self.worlds = glb.worlds(glb.pose())
        self.short = 0.0  # how far the farthest placed limb was from reaching its spot
        self.missed = 0.0  # how far the worst meet() left a fist's end from its spot
        self.ends = {}

    def at(self, bone):
        return self.worlds[self.model.node(bone)][:3, 3].copy()

    def carried_by(self, *bones):
        """The corners of the fitted parts that go mostly with these bones."""
        attributes = self.glb.g["meshes"][0]["primitives"][1]["attributes"]
        joints = self.glb.acc(attributes["JOINTS_0"]).astype(int)
        lead = joints[np.arange(len(joints)), self.glb.floats(attributes["WEIGHTS_0"]).argmax(1)]
        return self.glb.floats(attributes["POSITION"])[np.isin(lead, [self.model.node(n) for n in bones])]

    def pole(self, chain):
        """The way the middle joint of a resting limb sticks out."""
        a, b, c = (self.at(n) for n in chain)
        along = (c - a) / np.linalg.norm(c - a)
        out = (b - a) - along * ((b - a) @ along)
        lean = np.array([0.0, 0, 1]) if chain[0].startswith("thigh") else \
            np.array([0.6 if chain[0].endswith("L") else -0.6, 0, -0.6])
        return out / max(np.linalg.norm(out), 1e-6) + lean * 0.5

    def hold(self, posed, chain, target, pole, facing=None):
        """Brings a limb's end onto a spot, its middle joint bending toward pole. The end keeps the
        way it rests, or takes `facing`."""
        root, mid, end = (self.model.node(n) for n in chain)
        here = self.legs.at(posed, root)
        length = (np.linalg.norm(self.legs.at(posed, mid) - here)
                  + np.linalg.norm(self.legs.at(posed, end) - self.legs.at(posed, mid)))
        self.short = max(self.short, np.linalg.norm(target - here) - length)
        self.legs.reach(posed, root, mid, end, target, pole)
        frame = self.glb.worlds(posed)[end][:3, :3]
        back = mat_quat(frame / np.linalg.norm(frame, axis=0)) * np.array([-1, -1, -1, 1])
        self.legs.turn(posed, end, back if facing is None else quat_mul(facing, back))

    def planted(self, *chains):
        def legs(u, posed, place):
            for chain in chains:
                self.hold(posed, chain, place(self.at(chain[2])), place(self.pole(chain), True))
        return legs

    def gait(self, *limbs, duty=0.6):
        """limbs: (chain, phase, stride, lift, the z its step is centred on)."""
        def legs(u, posed, place):
            for chain, phase, stride, lift, middle in limbs:
                home = self.at(chain[2])
                t = (u + phase) % 1.0
                if t < duty:  # on the ground, going back under the body
                    z, up = 0.5 - t / duty, 0.0
                else:
                    s = (t - duty) / (1 - duty)
                    z, up = s * s * (3 - 2 * s) - 0.5, np.sin(np.pi * s)
                spot = np.array([home[0], home[1] + lift * up, middle + stride * z])
                self.hold(posed, chain, place(spot), place(self.pole(chain), True))
        return legs

    def step(self, chain, ahead, lift, out, home, planted=()):
        """One foot put `ahead` (back, if less than 0) over `out` and brought home over `home`,
        while the limbs in `planted` stand."""
        stand = self.planted(*planted)

        def legs(u, posed, place):
            stand(u, posed, place)
            gone, returned = rise(u, *out), rise(u, *home)
            up = lift * (np.sin(np.pi * gone) + np.sin(np.pi * returned))
            spot = self.at(chain[2]) + np.array([0.0, up, ahead * (gone - returned)])
            self.hold(posed, chain, place(spot), place(self.pole(chain), True))
        return legs

    def carry(self, posed, chain, target, pole, flat):
        """Brings a fist to a spot; see spots() for flat."""
        root, mid, end = (self.model.node(n) for n in chain)
        here = self.legs.at(posed, root)
        length = (np.linalg.norm(self.legs.at(posed, mid) - here)
                  + np.linalg.norm(self.legs.at(posed, end) - self.legs.at(posed, mid)))
        self.short = max(self.short, np.linalg.norm(target - here) - length)
        self.legs.reach(posed, root, mid, end, target, pole)
        if flat > 0:
            frame = self.glb.worlds(posed)[end][:3, :3]
            back = mat_quat(frame / np.linalg.norm(frame, axis=0)) * np.array([-1, -1, -1, 1])
            self.legs.turn(posed, end, slerp(np.array([0.0, 0, 0, 1]), back, flat))

    def _fist_end(self, chain):
        """The corners at the striking end of a fist, as bound: (positions, joints, weights)."""
        if chain not in self.ends:
            skin = self.glb.g["skins"][0]
            position, joints, weights = [], [], []
            for primitive in self.glb.g["meshes"][0]["primitives"]:
                a = primitive["attributes"]
                position.append(self.glb.floats(a["POSITION"]))
                joints.append(self.glb.acc(a["JOINTS_0"]).astype(int))
                weights.append(self.glb.floats(a["WEIGHTS_0"]))
            position, joints, weights = np.vstack(position), np.vstack(joints), np.vstack(weights)
            weights = weights / weights.sum(1, keepdims=True)
            lead = np.array(skin["joints"])[joints[np.arange(len(joints)), weights.argmax(1)]]
            arm = np.isin(lead, [self.model.node(n) for n in chain[1:]])
            wrist = self.at(chain[2])
            along = (wrist - self.at(chain[1])) / np.linalg.norm(wrist - self.at(chain[1]))
            past = (position - wrist) @ along
            end = arm & (past >= np.percentile(past[arm], 88))
            self.ends[chain] = (np.c_[position[end], np.ones(end.sum())], joints[end], weights[end])
        return self.ends[chain]

    def knuckle(self, posed, chain):
        """The middle of a fist's striking end, as posed."""
        corners, joints, weights = self._fist_end(chain)
        skin = self.glb.g["skins"][0]
        binds = self.glb.floats(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
        worlds = self.glb.worlds(posed)
        frames = np.array([worlds[j] @ binds[i] for i, j in enumerate(skin["joints"])])
        blended = (frames[joints] * weights[:, :, None, None]).sum(1)
        return np.einsum("nij,nj->ni", blended, corners)[:, :3].mean(0)

    def meet(self, posed, chain, spot, pole):
        """Where the wrist has to go for a fist's striking end to land on a spot, its elbow toward
        pole. The pose is left as it was."""
        root, mid, end = (self.model.node(n) for n in chain)
        shoulder = self.legs.at(posed, root)
        wrist = spot + (shoulder - spot) * 0.35
        for _ in range(10):
            trial = list(posed)
            self.legs.reach(trial, root, mid, end, wrist, pole)
            off = spot - self.knuckle(trial, chain)
            wrist = self.legs.at(trial, end) + off * 0.8
        self.missed = max(self.missed, float(np.linalg.norm(off)))
        return wrist

    def arms(self, feet, path):
        """The legs of `feet`, and each arm as path(u, posed, place, chain, side) says it is carried:
        (wrist, elbow's pole, flat), in the body's frame. side is 1 for the left, -1 for the right."""
        def legs(u, posed, place):
            feet(u, posed, place)
            for side, chain in zip((1, -1), ARMS):
                wrist, pole, flat = path(u, posed, place, chain, side)
                self.carry(posed, chain, wrist, pole, flat)
        return legs

    def fists(self, left, right, feet):
        """The legs of `feet`, and the two arms along their spots() (None: left to the pose)."""
        def legs(u, posed, place):
            feet(u, posed, place)
            for chain, path in zip(ARMS, (left, right)):
                if path is not None:
                    spot, flat = path(u)
                    self.carry(posed, chain, place(spot), place(self.pole(chain), True), flat)
        return legs

    def strides(self, *moves):
        """(chain, way, lift, (out from, to), (home from, to)) for each foot: it goes `way` (x, z),
        stands there and comes home. A lift of 0 and equal times leave it planted."""
        def legs(u, posed, place):
            for chain, way, lift, out, home in moves:
                gone, returned = rise(u, *out), rise(u, *home)
                up = lift * (np.sin(np.pi * gone) + np.sin(np.pi * returned))
                spot = self.at(chain[2]) + np.array([way[0], 0.0, way[1]]) * (gone - returned)
                spot[1] += up
                self.hold(posed, chain, place(spot), place(self.pole(chain), True))
        return legs

    def resting(self, side):
        return tuple(self.at("hand_" + side))

    def trail_cloak(self, posed):
        """Keeps a long cloak on the floor rather than through it: swings it up behind until its
        hem is clear."""
        low = self.carried_by("cape2")
        cape1, cape2 = self.model.node("cape1"), self.model.node("cape2")
        bind = np.linalg.inv(self.worlds[cape2])
        for _ in range(8):
            now = self.glb.worlds(posed)[cape2] @ bind
            deficit = 0.03 - (low @ now[:3, :3].T + now[:3, 3])[:, 1].min()
            if deficit <= 0:
                break
            self.legs.turn(posed, cape1, axis_quat("x", min(2.0 + 40.0 * deficit, 14.0)))

    def middle(self, *chains):
        return float(np.mean([self.at(c[2])[2] for c in chains]))

    def walking(self, stride, lift, duty=0.6):
        z = self.middle(*LEGS)
        return self.gait((LEGS[0], 0.0, stride, lift, z), (LEGS[1], 0.5, stride, lift, z), duty=duty)

    def clip(self, name, seconds, move, loop=False, ground=False, legs=None):
        self.model.clip(name, seconds, self.rest, move, loop, ground=ground, legs=legs)


# ---------------------------------------------------------------- the three giants
def vac_lua(b):
    """A walking kiln: its belly works like bellows, it waddles, and it belches its fire."""
    stand = b.planted(*LEGS)
    b.clip("idle", 2.4, lambda u: {
        "hips": turn(shift=(0, -0.035 + 0.035 * wave(u), 0)),
        "spine": turn(grow=(1 + 0.03 * wave(u), 1 - 0.01 * wave(u), 1 + 0.045 * wave(u))),
        "head": turn(5 * wave(u, 1, -0.15), 7 * wave(u, 1, 0.3)),
        "upper_L": turn(z=4 * wave(u, 1, -0.1)), "upper_R": turn(z=-4 * wave(u, 1, -0.1))}, True, legs=stand)

    def waddle(u):
        side, lead = wave(u), wave(u, 1, 0.25)
        return {"hips": turn(0, -6 * lead, -7 * side, (0.09 * side, -0.07 + 0.07 * abs(side), 0)),
                "chest": turn(3, 9 * lead, 3 * side),
                "head": turn(3 * wave(u, 2), -3 * lead, 3 * side),
                "upper_L": turn(20 * lead, 0, 6), "upper_R": turn(-20 * lead, 0, -6),
                "fore_L": turn(-12), "fore_R": turn(-12)}

    b.clip("walk", 1.4, waddle, True, legs=b.walking(0.62, 0.2))
    # Stokes itself: braces, beats its belly twice so that it swells each time, overfills till it
    # shakes, stamps in and blows the furnace out, sweeping it across; then stands spent.
    brace = {"hips": pose(at=(0, -0.24, -0.04)), "spine": pose(x=8), "chest": pose(x=6), "head": pose(x=10),
             **both_sides("upper", -8, 0, 30), **both_sides("fore", -34)}
    slap = {"hips": pose(at=(0, -0.3, 0)), "spine": pose(x=6, size=(0.95, 0.98, 0.88)), "chest": pose(x=10),
            "head": pose(x=20), **both_sides("upper", -36, 0, -12), **both_sides("fore", -66)}
    swell = {"hips": pose(at=(0, -0.14, -0.1)), "spine": pose(x=-9, size=(1.1, 1.05, 1.16)), "chest": pose(x=-7),
             "head": pose(x=-12), **both_sides("upper", 6, 0, 36), **both_sides("fore", -28)}
    full = {"hips": pose(at=(0, -0.02, -0.18)), "spine": pose(x=-15, size=(1.22, 1.1, 1.32)), "chest": pose(x=-12),
            "head": pose(x=-26), **both_sides("upper", 26, 0, 48), **both_sides("fore", -24)}
    blast = {"hips": pose(x=-6, at=(0, -0.32, 0.3)), "spine": pose(x=-9, size=(1.12, 0.97, 1.1)),
             "chest": pose(x=-4), "head": pose(x=24), **both_sides("upper", 32, 0, 42), **both_sides("fore", -14)}
    pushed = {"hips": pose(x=-10, at=(0, -0.36, -0.08)), "spine": pose(x=-3, size=(1.02, 0.98, 1.0)),
              "head": pose(x=14), **both_sides("upper", 24, 0, 36), **both_sides("fore", -22)}
    spent = {"hips": pose(at=(0, -0.28, -0.08)), "spine": pose(x=18, size=(0.92, 0.96, 0.88)), "chest": pose(x=13),
             "head": pose(x=28), **both_sides("upper", -18, 0, 8), **both_sides("fore", -10)}
    stoke = keys(
        (0.0, {}), (0.11, brace), (0.19, slap, "in"), (0.27, swell, "out"), (0.35, slap, "in"),
        (0.46, full, "out"), (0.53, {**full, "spine": pose(x=-17, size=(1.26, 1.12, 1.38)), "head": pose(x=-30)}),
        (0.585, blast, "in"), (0.66, {**blast, "head": pose(x=18)}), (0.78, pushed), (0.87, spent), (1.0, {}))

    def belch(u):
        out = stoke(u)
        shaking = between_times(u, 0.43, 0.585)
        jitter = shaking * np.sin(u * 190)
        more(out, "spine", grow=(1 + 0.022 * jitter, 1 - 0.012 * jitter, 1 + 0.03 * jitter))
        more(out, "head", z=3.0 * jitter)
        blowing = between_times(u, 0.585, 0.81, 0.03)
        sweep_ = blowing * np.sin((u - 0.585) / 0.225 * 2 * np.pi)
        more(out, "hips", y=9 * sweep_)
        more(out, "chest", y=15 * sweep_, x=2.5 * blowing * np.sin(u * 170))
        more(out, "head", y=10 * sweep_, x=3.0 * blowing * np.sin(u * 140))
        flutter = blowing * np.sin(u * 120)
        more(out, "spine", grow=(1 + 0.04 * flutter, 1.0, 1 + 0.055 * flutter))
        more(out, "head", y=15 * between_times(u, 0.88, 0.98) * np.sin(u * 105))  # shakes the smoke off
        return out

    b.clip("attack", 3.2, belch, legs=b.step(LEGS[1], 0.42, 0.26, (0.49, 0.585), (0.86, 0.98), [LEGS[0]]))
    b.clip("hit", 0.9, struck(keys(
        (0.0, {}),
        (0.09, {"hips": pose(x=-6, at=(0, -0.05, -0.24)), "spine": pose(x=-10, y=10, size=(1.1, 0.95, 0.85)),
                "chest": pose(x=-11, y=14), "head": pose(x=-26, y=22, z=-8), "upper_L": pose(x=-32, z=40),
                "fore_L": pose(x=-36), "upper_R": pose(x=22, z=-26), "fore_R": pose(x=-18)}, "out"),
        (0.24, {"hips": pose(x=-4, at=(0, -0.18, -0.32)), "spine": pose(x=-3, size=(0.93, 1.03, 1.16)),
                "chest": pose(x=-5, y=8), "head": pose(x=11, y=8), "upper_L": pose(x=-18, z=24),
                "upper_R": pose(x=12, z=-14)}),
        (0.46, {"hips": pose(at=(0, -0.15, -0.17)), "spine": pose(x=11, size=(1.05, 0.98, 0.93)),
                "chest": pose(x=8, y=-5), "head": pose(x=19, y=-11), "upper_L": pose(x=10, z=6),
                "upper_R": pose(x=-10, z=-6)}),
        (0.7, {"hips": pose(at=(0, -0.05, -0.04)), "spine": pose(x=-3, size=(0.99, 1.01, 1.03)),
               "chest": pose(x=-3), "head": pose(x=-7, y=4)}),
        (1.0, {})), "head", "chest"), legs=b.step(LEGS[1], -0.42, 0.16, (0.03, 0.22), (0.58, 0.88), [LEGS[0]]))
    # Reels, drops to its knees, and goes over backwards, the furnace to the sky.
    knees = {"hips": pose(at=(0, -0.1, 0)), "spine": pose(x=16), "head": pose(x=20), **both_sides("thigh", -34),
             **both_sides("shin", 92), **both_sides("upper", -8, 0, 12)}
    over = {"hips": pose(x=-72), "spine": pose(x=-8), "head": pose(x=26), **both_sides("thigh", -30, 0, 14),
            **both_sides("shin", 48), **both_sides("upper", 16, 0, 46), **both_sides("fore", -20)}
    b.clip("death", 2.4, keys(
        (0.0, {}), (0.14, {"spine": pose(x=-18), "head": pose(x=-22), **both_sides("upper", -26, 0, 38)}, "out"),
        (0.42, knees, "in"), (0.56, {**knees, "head": pose(x=26)}), (0.82, over, "in"),
        (0.89, {**over, "hips": pose(x=-64)}, "out"), (1.0, {**over, "head": pose(x=34, y=14)}, "in")), ground=True)


def vac_lua_moves(b):
    """The kiln's three: feeding (nap_lo), the clay it flings (nung_dat), boiling over (no_lo)."""
    stand = b.planted(*LEGS)
    mouth = b.at("grate") - np.array([0.0, 0.31, 0.03])
    left, right = b.resting("L"), b.resting("R")

    def about(side, rest, *frames):
        return spots((0.0, rest, 1.0), *[(u, (side * x, y, z), 0.0, *e) for u, (x, y, z), *e in frames],
                     (1.0, rest, 1.0))

    def door(side, rest):
        low = (0.3, mouth[1] - 0.14, mouth[2] + 0.24)
        high = (0.52, mouth[1] + 0.5, mouth[2] + 0.42)
        wide = (1.4, 1.75, 0.65)
        return about(side, rest, (0.12, low), (0.22, high, "out"), (0.32, wide), (0.8, wide),
                     (0.86, high), (0.92, low, "in"))

    squat = {"hips": pose(at=(0, -0.34, -0.05)), "spine": pose(x=-7), "chest": pose(x=-5), "head": pose(x=-20)}
    feeding = keys((0.0, {}), (0.12, {"hips": pose(at=(0, -0.24, 0)), "spine": pose(x=12), "head": pose(x=16)}),
                   (0.24, squat, "out"), (0.8, squat), (0.92, {"hips": pose(at=(0, -0.2, 0)), "spine": pose(x=14)}, "in"),
                   (1.0, {}))

    def nap(u):
        out = feeding(u)
        open_ = between_times(u, 0.26, 0.82)
        breath = open_ * max(0.0, float(np.sin(u * 52)))
        more(out, "spine", grow=(1 + 0.1 * breath, 1 + 0.03 * breath, 1 + 0.14 * breath))
        for at in (0.45, 0.6, 0.75):  # each mouthful goes down
            gulp = landing(u, at, 0.022)
            more(out, "spine", x=10 * gulp, grow=(1 + 0.13 * gulp, 1 - 0.1 * gulp, 1 + 0.08 * gulp))
            more(out, "head", x=38 * gulp)
        more(out, "head", y=8 * open_ * np.sin(u * 17))
        swung = rise(u, 0.13, 0.22) * (1 - rise(u, 0.86, 0.92) ** 2)
        out["grate"] = {"turn": [("x", -102 * swung + 7 * landing(u, 0.945, 0.012))]}
        return out

    b.clip("nap_lo", 5.2, nap, legs=b.fists(door(1, left), door(-1, right), stand))

    # Scrapes wet clay off its flank with the big arm and flings it, stepping into the throw.
    scoop = {"hips": pose(at=(0, -0.22, 0)), "spine": pose(x=12, y=-6), "head": pose(x=14)}
    wound = {"hips": pose(y=22, at=(0, -0.2, -0.18)), "spine": pose(x=-10, y=14), "chest": pose(y=18),
             "head": pose(x=-6, y=-24)}
    flung = {"hips": pose(y=-16, at=(0, -0.26, 0.35)), "spine": pose(x=14, y=-16), "chest": pose(x=8, y=-20),
             "head": pose(x=8, y=14)}
    b.clip("nung_dat", 2.8, keys(
        (0.0, {}), (0.18, scoop), (0.26, scoop), (0.44, wound, "out"), (0.49, wound), (0.58, flung, "in"),
        (0.72, flung), (1.0, {})), legs=b.fists(
        spots((0.0, left, 1), (0.16, (0.62, 1.3, 0.92), 0), (0.26, (0.9, 1.2, 0.8), 0),
              (0.44, (1.45, 2.75, -0.35), 0, "out"), (0.49, (1.45, 2.75, -0.38), 0),
              (0.57, (0.35, 2.15, 1.78), 0, "in"), (0.69, (-0.2, 1.3, 1.35), 0, "out"), (1.0, left, 1)),
        spots((0.0, right, 1), (0.44, (-1.1, 1.9, 1.0), 0), (0.58, (-1.45, 1.45, -0.3), 0), (1.0, right, 1)),
        b.strides((LEGS[1], (0.0, 0.5), 0.22, (0.44, 0.57), (0.8, 0.95)),
                  (LEGS[0], (0, 0), 0.0, (0, 1), (0, 1)))))

    # The big arm up over its head and down, the weight going after it.
    heft = {"hips": pose(x=-10, at=(0, -0.08, -0.15)), "spine": pose(x=-14, y=14), "head": pose(x=-10, y=-12)}
    smash = {"hips": pose(x=10, at=(0, -0.38, 0.45)), "spine": pose(x=20, y=-14), "chest": pose(x=8),
             "head": pose(x=-6)}
    b.clip("nen", 2.0, keys(
        (0.0, {}), (0.36, heft, "out"), (0.44, heft), (0.53, smash, "in"), (0.7, smash), (1.0, {})), legs=b.fists(
        spots((0.0, left, 1), (0.36, (1.15, 3.05, 0.15), 0, "out"), (0.44, (1.05, 3.1, 0.2), 0),
              (0.53, (0.5, 0.65, 1.75), 1, "in"), (0.7, (0.5, 0.65, 1.75), 1), (1.0, left, 1)),
        spots((0.0, right, 1), (0.4, (-1.4, 1.8, 0.5), 0), (0.53, (-1.5, 1.3, -0.2), 0), (1.0, right, 1)),
        b.strides((LEGS[1], (0.0, 0.45), 0.2, (0.4, 0.53), (0.78, 0.94)),
                  (LEGS[0], (0, 0), 0.0, (0, 1), (0, 1)))))

    # Boils over: swells and whistles, spits everything forward, then stands coughing smoke.
    full = {"hips": pose(at=(0, -0.05, -0.2)), "spine": pose(x=-17, size=(1.3, 1.14, 1.42)), "chest": pose(x=-12),
            "head": pose(x=-30)}
    burst = {"hips": pose(x=8, at=(0, -0.34, 0.35)), "spine": pose(x=12, size=(1.06, 0.93, 1.02)),
             "head": pose(x=22)}
    recoil = {"hips": pose(x=-12, at=(0, -0.3, -0.3)), "spine": pose(x=-6), "head": pose(x=6)}
    cough = {"hips": pose(at=(0, -0.38, 0)), "spine": pose(x=22, size=(0.9, 0.95, 0.86)), "chest": pose(x=14),
             "head": pose(x=30)}
    boil = keys((0.0, {}), (0.08, {"hips": pose(at=(0, -0.2, 0)), "spine": pose(x=6)}), (0.35, full),
                (0.37, full), (0.41, burst, "in"), (0.52, recoil, "out"), (0.63, cough), (0.88, cough), (1.0, {}))

    def over(u):
        out = boil(u)
        rising = between_times(u, 0.07, 0.38) * rise(u, 0.05, 0.36)
        jitter = rising * np.sin(u * 330)
        more(out, "spine", grow=(1 + 0.03 * jitter, 1 - 0.02 * jitter, 1 + 0.04 * jitter))
        more(out, "head", z=7 * jitter)
        more(out, "hips", z=5 * between_times(u, 0.08, 0.35) * np.sin(u * 62))  # waddling after its mark
        hack = between_times(u, 0.62, 0.9) * max(0.0, float(np.sin(u * 112))) ** 2
        more(out, "chest", x=13 * hack)
        more(out, "head", x=16 * hack, y=9 * between_times(u, 0.62, 0.9) * np.sin(u * 37))
        more(out, "spine", grow=(1 + 0.06 * hack, 1 - 0.04 * hack, 1 + 0.08 * hack))
        return out

    def waddle(u, posed, place):
        going = between_times(u, 0.07, 0.34)
        back = rise(u, 0.4, 0.5) * (1 - rise(u, 0.9, 0.99))
        for chain, phase in zip(LEGS, (0.0, np.pi)):
            spot = b.at(chain[2]) + np.array([0.0, 0.2 * going * max(0.0, float(np.sin(u * 62 + phase))), 0.0])
            if chain == LEGS[1]:  # thrown back a step by its own blast
                spot += np.array([0.0, 0.18 * np.sin(np.pi * rise(u, 0.4, 0.5)), -0.45 * back])
            b.hold(posed, chain, place(spot), place(b.pole(chain), True))

    def thrown(side, rest):
        return about(side, rest, (0.1, (1.5, 1.7, 0.5)), (0.33, (1.62, 2.35, 0.3)), (0.37, (1.62, 2.35, 0.3)),
                     (0.42, (1.55, 1.55, -0.05), "out"), (0.53, (1.15, 0.95, 0.3)), (0.64, (0.85, 0.95, 0.6)),
                     (0.88, (0.85, 0.95, 0.6)))

    b.clip("no_lo", 5.8, over, legs=b.fists(thrown(1, left), thrown(-1, right), waddle))


# The talons in the fists' right hand: how small they are kept in it, and the ring they stand in.
TALONS = 4
TUCKED = 0.001


def talon_ways(down):
    """The ways the talons stand out from a forearm that points `down`."""
    ahead = np.cross([1.0, 0, 0], down)
    ahead = ahead / np.linalg.norm(ahead)
    aside = np.cross(down, ahead)
    return [aside * np.cos(a) + ahead * np.sin(a) for a in np.radians(45 + 90 * np.arange(TALONS))]


def about_axis(axis, degrees):
    half = np.radians(degrees) / 2
    return np.append(axis / np.linalg.norm(axis) * np.sin(half), np.cos(half))


# The slag brute's grab (build_inferno_bosses.py) on the fists: seconds, and what each part does.
# go: the whole body; sink: the hips' shift; claw: how far out the talons are, how wide and how bent.
# It closes at GRAB_HIT, burns its catch from 1.95 and lets go at 3.22. Who is caught cannot break free.
GRAB_TIME, MISS_TIME, GRAB_HIT = 4.3, 4.7, 1.06


def grab_lunge(left, right):
    """Up to GRAB_HIT the catch and the miss are the same, so the lunge does not tell which it will be."""
    return (
        (0.0, dict(go=(0, 0, 0), sink=(0, 0, 0), hips=(0, 0, 0), spine=(0, 0, 0), chest=(0, 0, 0), head=(0, 0, 0),
                   left=left, right=right, flat_L=1, flat_R=1, foot_L=(0, 0, 0), foot_R=(0, 0, 0), claw=(0, 0, 40))),
        # Winds up over its planted left fist, the right drawn back, and that cracks open into talons.
        (0.34, dict(sink=(0, -0.14, -0.15), spine=(-4, 0, 0), chest=(-4, -20, 0), head=(-8, 20, 0),
                    right=(-1.55, 1.4, 0.45), flat_R=0)),
        (0.4, dict(claw=(0.05, 0, 30))),
        (0.62, dict(claw=(1, 42, 28)), "out"),
        (0.8, dict(sink=(0, -0.24, -0.3), hips=(-4, -6, 0), spine=(-8, 0, 0), chest=(-6, -30, 0), head=(-10, 34, 0),
                   right=(-1.75, 1.6, -0.3), foot_L=(0, 0.08, -0.05))),
        # One long step, the whole side of the body thrown in behind the hand.
        (0.93, dict(go=(0, 0, 0.5), sink=(0, -0.2, 0), hips=(4, 4, 0), chest=(2, 0, 0), right=(-1.1, 1.5, 1.75),
                    left=(1.7, 1.0, 1.2), flat_L=0.4, foot_L=(0.05, 0.24, 0.6), foot_R=(0, 0.02, 0.1), claw=(1, 50, 22)), "in"),
        (GRAB_HIT, dict(go=(0, 0, 0.95), sink=(0, -0.34, 0.05), hips=(8, 8, 0), spine=(12, 0, 0), chest=(8, 24, 0),
                        head=(-24, -20, 0), right=(0.15, 1.2, 3.1), left=(1.95, 1.35, 0.7), flat_L=0,
                        foot_L=(0.05, 0, 1.15), foot_R=(0, 0.05, 0.4), claw=(1, 46, 24)), "linear"),
    )


def grab_catch(left, right):
    return (
        *grab_lunge(left, right),
        (1.14, dict(claw=(1, 27, 58), go=(0, 0, 1.0)), "out"),
        # Holds for a breath, then hauls the catch up in front of its face.
        (1.28, dict(right=(0.15, 1.25, 3.08))),
        (1.7, dict(go=(0, 0, 0.8), sink=(0, 0, 0), hips=(-10, 4, 0), spine=(-14, 0, 0), chest=(-8, 8, 0), head=(2, -12, 0),
                   right=(-0.05, 2.95, 2.75), left=(1.75, 1.15, 1.6), foot_R=(0, 0, 0.45))),
        # The heat runs up the arm: it squeezes, and the catch goes up in flames.
        (1.88, dict(right=(-0.05, 2.85, 2.6), spine=(-11, 0, 0))),
        (2.0, dict(right=(-0.05, 3.1, 2.75), spine=(-18, 0, 0), left=(2.0, 1.4, 1.2), claw=(1, 22, 64)), "out"),
        (2.75, dict(right=(-0.05, 3.18, 2.7), spine=(-20, 0, 0), head=(6, -10, 0))),
        # Swings it back over the shoulder and hurls it away.
        (3.02, dict(go=(0, 0, 0.65), hips=(-12, -8, 0), spine=(-22, 0, 0), chest=(-12, -20, 0), head=(8, 14, 0),
                    right=(-1.05, 3.5, 0.95), left=(1.6, 1.7, 2.2))),
        (3.14, dict(go=(0, 0, 0.85), sink=(0, -0.12, 0), hips=(0, 0, 0), spine=(-4, 0, 0), chest=(0, 4, 0), head=(-6, -4, 0),
                    right=(-0.7, 3.4, 2.3)), "in"),
        (3.22, dict(go=(0, 0, 1.0), sink=(0, -0.25, 0), hips=(8, 6, 0), spine=(12, 0, 0), chest=(8, 20, 0), head=(-22, -16, 0),
                    right=(-0.05, 2.35, 3.2), left=(2.0, 1.4, 0.8), claw=(1, 48, 20)), "linear"),
        (3.45, dict(sink=(0, -0.34, 0), spine=(18, 0, 0), chest=(10, 24, 0), right=(0.15, 1.3, 3.05)), "out"),
        # Closes the fist again and steps back onto its knuckles.
        (3.85, dict(go=(0, 0, 0.4), sink=(0, -0.16, 0), hips=(2, 0, 0), spine=(4, 0, 0), chest=(2, -4, 0), head=(-8, 4, 0),
                    right=(-0.95, 1.4, 2.1), left=(1.5, 0.85, 1.8), flat_L=0.7, foot_L=(0, 0.2, 0.5), foot_R=(0, 0.1, 0.2),
                    claw=(0.7, 0, 45))),
        (4.05, dict(claw=(0, 0, 40), foot_L=(0, 0, 0), foot_R=(0, 0, 0), left=left, flat_L=1)),
        (GRAB_TIME, grab_lunge(left, right)[0][1]),
    )


def grab_miss(left, right):
    """The same lunge closing on nothing: it pitches on over its own reach and goes down on both fists,
    all in one fall. It is open to blows from 1.4 to 3.3."""
    return (
        *grab_lunge(left, right),
        (1.38, dict(claw=(1, 6, 66), go=(0, 0, 1.35), sink=(0, -0.3, 0), hips=(12, 6, 0), spine=(20, 0, 0), chest=(10, 14, 0),
                    head=(-22, -10, 0), right=(0.05, 1.0, 3.5), flat_R=0.3, left=(1.9, 1.2, 1.9), foot_R=(0, 0.16, 0.9)), "flow"),
        (1.72, dict(go=(0, 0, 1.6), sink=(0, -0.46, 0), hips=(16, 2, 0), spine=(30, 0, 0), chest=(14, 4, 0), head=(-14, -2, 0),
                    right=(-0.3, right[1] + 0.16, 3.6), flat_R=1, left=(1.4, left[1], 3.2), flat_L=1, foot_R=(0, 0, 1.45),
                    claw=(1, 0, 70)), "flow"),
        # Stays down, heaving for breath.
        (2.2, dict(sink=(0, -0.54, 0), spine=(34, 0, 0), head=(6, 0, 0)), "flow"),
        (2.7, dict(sink=(0, -0.48, 0), spine=(30, 0, 0), head=(-2, 0, 0))),
        (3.3, dict(sink=(0, -0.53, 0), spine=(33, 0, 0), head=(4, 0, 0))),
        # Pushes itself up and backs away to where it stood.
        (3.8, dict(go=(0, 0, 1.0), sink=(0, -0.2, 0), hips=(4, 0, 0), spine=(8, 0, 0), chest=(2, 0, 0), head=(-10, 2, 0),
                   right=(-0.8, 1.2, 2.5), flat_R=0.6, left=(1.45, 0.95, 2.4), flat_L=0.7, foot_R=(0, 0.14, 0.75),
                   foot_L=(0.05, 0, 1.0), claw=(0.5, 0, 45)), "flow"),
        (4.1, dict(go=(0, 0, 0.5), foot_R=(0, 0, 0), claw=(0, 0, 40)), "flow"),
        (4.4, dict(go=(0, 0, 0.12), foot_L=(0, 0.1, 0.1), left=left, right=right, flat_L=1, flat_R=1), "flow"),
        (MISS_TIME, grab_lunge(left, right)[0][1], "flow"),
    )


def grabbing(b, name, seconds, frames, burning=None):
    """A clip from the frames above. burning: from when to when it and its catch shake."""
    at = track(*frames)
    hand = b.model.node("hand_R")
    down = b.at("hand_R") - b.at("fore_R")
    down = down / np.linalg.norm(down)
    ways = talon_ways(down)

    def heat(t):
        return 0.0 if burning is None else between_times(t, *burning, 0.1)

    def body(u):
        k = at(u * seconds)
        out = {part: turn(*k[part]) for part in ("spine", "chest", "head")}
        out["motion"] = turn(shift=k["go"])
        out["hips"] = turn(*k["hips"], shift=k["sink"])
        return out

    def limbs(u, posed, place):
        t = u * seconds
        k = at(t)
        for chain, foot in zip(LEGS, ("foot_L", "foot_R")):
            b.hold(posed, chain, place(b.at(chain[2]) + k[foot]), place(b.pole(chain), True))
        shake = 0.04 * heat(t) * np.array([np.sin(t * 61), 0.6 * np.sin(t * 47), np.sin(t * 53 + 1)])
        for chain, spot, flat in zip(ARMS, (k["left"], k["right"] + shake), (k["flat_L"], k["flat_R"])):
            b.carry(posed, chain, place(spot), place(b.pole(chain), True), float(flat))
        out, wide, bent = k["claw"]
        for i, way in enumerate(ways):
            hinge = np.cross(down, way)
            for joint, degrees, size in (("talon%d" % i, wide, max(out / TUCKED, 1.0)), ("talontip%d" % i, -bent, 1.0)):
                node = b.model.node(joint)
                shift, facing, grow = posed[node]
                posed[node] = (shift, quat_mul(about_axis(hinge, degrees), facing), grow * size)

    b.clip(name, seconds, body, legs=limbs)


def thiet_quyen_moves(b):
    """The fists' four: anvil and hammer (de_bua), the nail (dong_dinh, and dong_dinh_trung for
    when nothing stops the second blow), the white punch (quyen_trang) and the burning grab (tom_thieu,
    and tom_hut when it closes on nothing)."""
    left, right = b.resting("L"), b.resting("R")
    grabbing(b, "tom_thieu", GRAB_TIME, grab_catch(left, right), (1.95, 2.8))
    grabbing(b, "tom_hut", MISS_TIME, grab_miss(left, right))

    # Anvil and hammer: the big fist over and down behind its mark, the other sweeping into it.
    coil = {"hips": pose(x=-10, at=(0, -0.12, -0.25)), "spine": pose(x=-12), "chest": pose(y=16),
            "head": pose(x=-8)}
    slam = {"motion": pose(at=(0, 0, 0.9)), "hips": pose(x=8, at=(0, -0.34, 0)), "spine": pose(x=14),
            "chest": pose(x=8, y=-18), "head": pose(x=-24)}
    draw = {"motion": pose(at=(0, 0, 0.9)), "hips": pose(x=6, at=(0, -0.38, 0)), "spine": pose(x=8),
            "chest": pose(x=4, y=-32), "head": pose(x=-18, y=20)}
    meet = {"motion": pose(at=(0, 0, 0.95)), "hips": pose(x=8, at=(0, -0.34, 0)), "spine": pose(x=12),
            "chest": pose(x=10, y=26), "head": pose(x=-20, y=-10)}
    held = {"motion": pose(at=(0, 0, 0.9)), "hips": pose(x=6, at=(0, -0.34, 0)), "chest": pose(x=4, y=6),
            "head": pose(x=-6)}
    crush = keys((0.0, {}), (0.24, coil, "out"), (0.31, coil), (0.38, slam, "in"), (0.52, draw, "out"),
                 (0.55, draw), (0.63, meet, "in"), (0.7, meet), (0.77, held), (0.86, held),
                 (0.93, {"motion": pose(at=(0, 0, 0.35)), "chest": pose(x=-14), "head": pose(x=-10)}, "out"),
                 (1.0, {}))

    def tug(u):
        return between_times(u, 0.71, 0.87, 0.03) * max(0.0, float(np.sin((u - 0.71) * 118)))

    def anvil(u):
        out = crush(u)
        pull = tug(u)  # the fist is wedged: it heaves at it, again and again
        more(out, "chest", x=-9 * pull, y=6 * pull)
        more(out, "hips", x=-3 * pull)
        more(out, "head", x=-12 * pull, z=5 * pull)
        return out

    wedged = (0.5, 0.65, 3.2)
    b.clip("de_bua", 5.6, anvil, legs=b.fists(
        spots((0.0, left, 1), (0.1, (1.35, 1.6, 1.3), 0.3), (0.24, (1.15, 3.1, 0.35), 0),
              (0.31, (1.1, 3.35, 0.75), 0), (0.38, wedged, 1, "in"), (0.86, wedged, 1),
              (0.92, (1.25, 1.9, 2.3), 0.3, "out"), (1.0, left, 1)),
        spots((0.0, right, 1), (0.24, (-1.3, 1.15, 1.5), 0.6), (0.4, (-1.35, 1.2, 2.0), 0.5),
              (0.53, (-2.35, 1.75, 0.6), 0, "out"), (0.58, (-1.9, 1.15, 2.75), 0, "in"),
              (0.63, (-0.3, 1.0, 3.05), 0.3, "linear"), (0.71, (-0.42, 1.05, 2.98), 0.3),
              (0.86, (-1.25, 0.8, 2.3), 1), (1.0, right, 1)),
        b.strides((LEGS[0], (0.1, 0.85), 0.3, (0.3, 0.38), (0.88, 0.97)),
                  (LEGS[1], (-0.1, 0.7), 0.26, (0.33, 0.42), (0.9, 0.99)))))

    # The nail: straight down on the head, then the other fist up, slowly, for the second blow.
    reared = {"hips": pose(x=-16, at=(0, 0.1, -0.15)), "spine": pose(x=-14), "chest": pose(y=-12),
              "head": pose(x=-6)}
    drive = {"motion": pose(at=(0, 0, 0.35)), "hips": pose(x=8, at=(0, -0.36, 0)), "spine": pose(x=14),
             "head": pose(x=-24)}
    wind = {"motion": pose(at=(0, 0, 0.15)), "hips": pose(x=-7, at=(0, -0.16, 0)), "chest": pose(x=-10, y=22),
            "head": pose(x=-12)}
    reel = {"motion": pose(at=(0, 0, -0.45)), "hips": pose(x=-13, at=(0, -0.1, 0)), "spine": pose(x=-15),
            "chest": pose(x=-10, y=14), "head": pose(x=-30, y=-22)}
    sag = {"motion": pose(at=(0, 0, -0.3)), "hips": pose(at=(0, -0.42, 0)), "spine": pose(x=14),
           "head": pose(x=18, y=8)}
    landed = {"motion": pose(at=(0, 0, 0.45)), "hips": pose(x=10, at=(0, -0.44, 0)), "spine": pose(x=17),
              "chest": pose(y=-16), "head": pose(x=-20)}
    opening = ((0.0, {}), (0.22, reared, "out"), (0.27, reared), (0.33, drive, "in"), (0.42, drive), (0.6, wind))
    nail = (-0.12, 1.45, 2.65)
    raised = (0.95, 3.45, 0.85)
    first_left = ((0.0, left, 1), (0.23, (1.45, 1.35, 1.4), 0.3), (0.33, (1.3, 0.6, 1.85), 1, "in"),
                  (0.42, (1.7, 1.7, 1.5), 0.3),
                  (0.62, raised, 0))
    first_right = ((0.0, right, 1), (0.13, (-1.15, 2.6, 1.2), 0), (0.24, (-0.3, 3.65, 1.25), 0, "out"),
                   (0.28, (-0.3, 3.7, 1.2), 0), (0.33, nail, 1, "in"), (0.62, (-0.45, 1.6, 2.15), 0.6))
    strain = lambda u: between_times(u, 0.45, 0.62) * np.sin(u * 190)

    def nailed(after):
        body = keys(*opening, *after)

        def move(u):
            out = body(u)
            more(out, "chest", z=2.5 * strain(u))
            more(out, "head", z=4 * strain(u))
            return out
        return move

    cut = nailed(((0.66, reel, "out"), (0.8, sag), (0.9, sag), (1.0, {})))

    def reeling(u):
        out = cut(u)
        more(out, "head", y=16 * between_times(u, 0.72, 0.92) * np.sin(u * 60))  # shakes its head clear
        return out

    b.clip("dong_dinh", 5.6, reeling, legs=b.fists(
        spots(*first_left, (0.67, (2.15, 2.35, -0.25), 0, "out"), (0.8, (1.6, 0.6, 1.0), 1, "in"),
              (0.9, (1.55, 0.6, 1.1), 1), (1.0, left, 1)),
        spots(*first_right, (0.68, (-1.7, 1.7, 1.2), 0, "out"), (0.82, (-1.5, 0.8, 1.3), 1, "in"),
              (0.9, (-1.5, 0.8, 1.4), 1), (1.0, right, 1)),
        b.strides((LEGS[0], (0.0, 0.3), 0.16, (0.27, 0.33), (0.86, 0.95)),
                  (LEGS[1], (0.0, -0.55), 0.24, (0.62, 0.72), (0.88, 0.98)))))
    b.clip("dong_dinh_trung", 5.6, nailed(((0.69, landed, "in"), (0.8, landed), (0.9, {
        "hips": pose(at=(0, -0.12, 0)), "chest": pose(x=-6)}), (1.0, {}))), legs=b.fists(
        spots(*first_left, (0.69, (0.15, 1.15, 2.6), 1, "in"), (0.8, (0.15, 1.1, 2.6), 1),
              (0.9, (1.25, 1.4, 2.1), 0.5), (1.0, left, 1)),
        spots(*first_right, (0.69, (-1.35, 0.9, 2.2), 1), (0.88, (-1.3, 0.8, 1.9), 1), (1.0, right, 1)),
        b.strides((LEGS[0], (0.0, 0.3), 0.16, (0.27, 0.33), (0.86, 0.95)),
                  (LEGS[1], (0, 0), 0.0, (0, 1), (0, 1)))))

    # The white punch: coils round, then throws itself after its own fist and digs it in.
    cocked = {"hips": pose(x=4, at=(0, -0.42, -0.2)), "spine": pose(x=6, y=-14), "chest": pose(x=6, y=-30),
              "head": pose(x=-10, y=34)}
    flight = {"motion": pose(at=(0, 0.45, 0.2)), "hips": pose(x=22), "spine": pose(x=14, y=10),
              "chest": pose(x=8, y=28), "head": pose(x=-36, y=-16)}
    dug = {"hips": pose(x=14, at=(0, -0.46, 0.25)), "spine": pose(x=14), "chest": pose(x=10, y=18),
           "head": pose(x=-28)}
    winded = {"hips": pose(at=(0, -0.26, 0)), "spine": pose(x=10), "chest": pose(x=10), "head": pose(x=14)}
    punch = keys((0.0, {}), (0.21, cocked, "out"), (0.27, cocked), (0.33, flight, "in"), (0.41, flight),
                 (0.47, dug, "in"), (0.6, dug), (0.69, winded), (0.9, winded), (1.0, {}))

    def white(u):
        out = punch(u)
        shake = between_times(u, 0.14, 0.28) * np.sin(u * 300)
        more(out, "chest", z=3.5 * shake)
        pant = between_times(u, 0.66, 0.92) * np.sin(u * 55)
        more(out, "chest", x=7 * pant, grow=(1 + 0.035 * pant,) * 3)
        more(out, "head", x=8 * pant)
        return out

    def leap(u, posed, place):
        air = between_times(u, 0.28, 0.47, 0.07)
        for chain in LEGS:
            spot = b.at(chain[2]) + np.array([0.0, 0.55 * air, -0.45 * air])
            b.hold(posed, chain, place(spot), place(b.pole(chain), True))

    b.clip("quyen_trang", 5.2, white, legs=b.fists(
        spots((0.0, left, 1), (0.22, (1.2, 0.6, 2.0), 1), (0.27, (1.2, 0.6, 2.0), 1),
              (0.33, (1.65, 1.7, -0.35), 0, "in"), (0.41, (1.65, 1.6, -0.3), 0), (0.48, (1.35, 0.6, 1.7), 1),
              (0.9, (1.35, 0.6, 1.7), 1), (1.0, left, 1)),
        spots((0.0, right, 1), (0.1, (-1.5, 1.5, 0.6), 0), (0.22, (-1.75, 1.75, -0.55), 0, "out"),
              (0.27, (-1.78, 1.75, -0.6), 0), (0.33, (-0.3, 1.5, 2.75), 0, "in"), (0.41, (-0.3, 1.45, 2.75), 0),
              (0.47, (-0.35, 0.72, 2.65), 1, "in"), (0.6, (-0.35, 0.72, 2.65), 1), (0.67, (-1.1, 1.45, 2.2), 0.3),
              (0.74, right, 1), (1.0, right, 1)), leap))


def hoa_son_moves(b):
    """The mountain's four: the eruption (phun_trao), the lit fuse (ngoi_no) and its plain blows up
    close, two sweeps of its arms (quat_tay) and both fists brought down as one hammer (gia_dat)."""
    left, right = b.resting("L"), b.resting("R")
    feet = b.strides((LEGS[0], (0.25, 0.15), 0.3, (0.03, 0.12), (0.9, 0.99)),
                     (LEGS[1], (-0.25, -0.15), 0.3, (0.06, 0.15), (0.91, 1.0)))

    brace = {"hips": pose(x=12, at=(0, -0.85, 0.05)), "spine": pose(x=26), "chest": pose(x=14),
             "head": pose(x=-36), "crater": pose(x=6)}
    full = {**brace, "crater": pose(x=10, size=(1.2, 1.14, 1.2))}
    kick = {"hips": pose(x=2, at=(0, -0.76, -0.14)), "spine": pose(x=18), "chest": pose(x=-4),
            "head": pose(x=-38), "crater": pose(x=-8, size=(1.14, 1.36, 1.14))}
    slump = {"hips": pose(x=8, at=(0, -0.45, 0)), "spine": pose(x=19), "chest": pose(x=14), "head": pose(x=28),
             "crater": pose(size=(0.92, 0.82, 0.92))}
    blow = keys((0.0, {}), (0.15, brace, "in"), (0.39, full), (0.43, kick, "out"), (0.47, full),
                (0.5, kick, "out"), (0.54, full), (0.57, kick, "out"), (0.62, brace), (0.7, slump),
                (0.9, slump), (1.0, {}))

    def erupt(u):
        out = blow(u)
        press = rise(u, 0.16, 0.4) * (1 - rise(u, 0.41, 0.43))
        beat = press * np.sin(u * u * 620)  # the pressure beats faster and faster
        more(out, "crater", grow=(1 + 0.08 * beat, 1 - 0.07 * beat, 1 + 0.08 * beat))
        more(out, "head", z=4 * beat)
        pant = between_times(u, 0.68, 0.92) * np.sin(u * 52)
        more(out, "chest", x=6 * pant)
        more(out, "crater", grow=(1 + 0.03 * pant, 1 + 0.05 * pant, 1 + 0.03 * pant))
        more(out, "head", x=7 * pant)
        return out

    def braced(side, rest):
        return spots((0.0, rest, 1), (0.08, (side * 1.85, 2.6, 1.5), 0), (0.15, (side * 1.2, 0.6, 1.55), 1, "in"),
                     (0.61, (side * 1.2, 0.6, 1.55), 1), (0.7, (side * 0.95, 1.45, 0.55), 0.3),
                     (0.9, (side * 0.95, 1.45, 0.55), 0.3), (1.0, rest, 1))

    b.clip("phun_trao", 7.0, erupt, legs=b.fists(braced(1, left), braced(-1, right), feet))

    up = {"hips": pose(x=-6, at=(0, 0, -0.1)), "spine": pose(x=-12), "chest": pose(x=-10), "head": pose(x=-10),
          "crater": pose(size=(1.05, 1.1, 1.05))}
    driven = {"hips": pose(x=16, at=(0, -0.8, 0.1)), "spine": pose(x=28), "chest": pose(x=14), "head": pose(x=-44),
              "crater": pose(x=-12, size=(1.1, 0.86, 1.1))}
    plunge = keys((0.0, {}), (0.2, up, "out"), (0.25, up), (0.34, driven, "in"), (0.76, driven),
                  (0.86, {"spine": pose(x=-10), "head": pose(x=-8)}, "out"), (1.0, {}))

    def fuse(u):
        out = plunge(u)
        feed = between_times(u, 0.36, 0.76)
        more(out, "chest", z=3 * feed * np.sin(u * 140))
        more(out, "crater", grow=(1 + 0.05 * feed * np.sin(u * 90),) * 3)
        more(out, "head", y=6 * feed * np.sin(u * 26))
        return out

    def dug(side, rest):
        return spots((0.0, rest, 1), (0.2, (side * 1.6, 3.95, 1.0), 0, "out"), (0.25, (side * 1.6, 4.0, 0.95), 0),
                     (0.34, (side * 1.05, 0.55, 2.0), 1, "in"), (0.76, (side * 1.05, 0.55, 2.0), 1),
                     (0.87, (side * 1.45, 2.0, 1.15), 0.3, "out"), (1.0, rest, 1))

    b.clip("ngoi_no", 3.6, fuse, legs=b.fists(dug(1, left), dug(-1, right), feet))

    # One arm right across in front of it, and as that carries it round, a step in and the other arm
    # back the other way. The arms pass their middle at 0.385 and 0.615.
    def ahead(z, **rest):
        return {"motion": pose(at=(0, 0, z)), **rest}

    wound = ahead(-0.1, hips=pose(y=-14, at=(0, -0.2, 0)), spine=pose(x=-4, y=-10), chest=pose(y=-26, z=-5),
                  head=pose(x=-4, y=40), crater=pose(x=-4, z=-4))
    crossing = ahead(0.4, hips=pose(x=5, y=2, at=(0, -0.42, 0)), spine=pose(x=14), chest=pose(x=8, y=4),
                     head=pose(x=-18), crater=pose(x=4, z=5))
    past = ahead(0.45, hips=pose(y=16, at=(0, -0.3, 0)), spine=pose(x=6, y=10), chest=pose(y=28, z=5),
                 head=pose(x=-8, y=-38), crater=pose(z=7))
    again = ahead(1.0, hips=pose(x=5, y=-2, at=(0, -0.45, 0)), spine=pose(x=15), chest=pose(x=9, y=-4),
                  head=pose(x=-20), crater=pose(x=4, z=-5))
    spent = ahead(1.05, hips=pose(y=-14, at=(0, -0.34, 0)), spine=pose(x=10, y=-8), chest=pose(x=6, y=-26, z=-4),
                  head=pose(x=-4, y=24), crater=pose(z=-7))
    b.clip("quat_tay", 3.4, keys(
        (0.0, {}), (0.27, wound, "out"), (0.32, wound), (0.385, crossing, "in"), (0.45, past, "out"), (0.54, past),
        (0.615, again, "in"), (0.68, spent, "out"), (0.8, spent), (1.0, {})), legs=b.fists(
            swept((0.0, left, 1), (0.27, (1.35, 1.75, 1.35), 0.4), (0.385, (1.75, 1.7, 1.0), 0.2),
                  (0.49, (2.3, 2.3, 0.3), 0), (0.54, (2.3, 2.3, 0.25), 0), (0.585, (1.85, 1.5, 2.1), 0),
                  (0.615, (0.55, 1.2, 3.05), 0), (0.645, (-0.6, 1.25, 2.95), 0), (0.7, (-1.0, 1.6, 2.5), 0.2),
                  (0.8, (-0.7, 1.5, 2.45), 0.4), (0.9, (1.0, 1.7, 1.9), 0.8), (1.0, left, 1)),
            swept((0.0, right, 1), (0.25, (-2.5, 2.4, -0.7), 0), (0.32, (-2.5, 2.4, -0.8), 0),
                  (0.355, (-2.2, 1.6, 1.3), 0), (0.385, (-0.7, 1.15, 2.55), 0), (0.415, (0.7, 1.2, 2.5), 0),
                  (0.47, (1.1, 1.6, 2.1), 0.2), (0.54, (0.6, 1.6, 2.2), 0.3), (0.62, (-1.5, 1.7, 1.6), 0.5),
                  (0.7, (-2.0, 1.9, 0.6), 0.6), (0.85, (-1.95, 1.9, 0.5), 1), (1.0, right, 1)),
            b.strides((LEGS[1], (-0.1, 0.55), 0.3, (0.3, 0.385), (0.8, 0.9)),
                      (LEGS[0], (0.1, 1.05), 0.32, (0.52, 0.61), (0.88, 0.98)))))

    # The hammer: it lands at half way, sticks a while, and is pulled out.
    sunk = {"hips": pose(at=(0, -0.3, -0.05)), "spine": pose(x=10), "chest": pose(x=6), "head": pose(x=-4),
            "crater": pose(size=(1.06, 0.9, 1.06))}
    tall = {"motion": pose(at=(0, 0, 0.1)), "hips": pose(x=-6, at=(0, 0.05, -0.1)), "spine": pose(x=-15),
            "chest": pose(x=-14), "head": pose(x=-4), "crater": pose(x=4, size=(1.06, 1.12, 1.06))}
    struck_ = ahead(0.6, hips=pose(x=14, at=(0, -0.72, 0)), spine=pose(x=26), chest=pose(x=14), head=pose(x=-42),
                    crater=pose(x=8, size=(1.14, 0.82, 1.14)))
    b.clip("gia_dat", 3.0, keys(
        (0.0, {}), (0.14, sunk), (0.34, tall, "out"), (0.43, tall), (0.5, struck_, "in"),
        (0.56, {**struck_, "crater": pose(x=-6, size=(0.95, 1.12, 0.95))}, "out"), (0.72, struck_),
        (0.84, ahead(0.4, hips=pose(at=(0, -0.3, 0)), spine=pose(x=4), head=pose(x=-8))), (1.0, {})),
        legs=b.fists(*(spots((0.0, rest, 1), (0.14, (side * 1.3, 1.3, 1.5), 0.5), (0.24, (side * 1.0, 3.2, 1.9), 0),
                             (0.34, (side * 0.42, 4.6, 0.7), 0, "out"), (0.43, (side * 0.42, 4.65, 0.55), 0),
                             (0.465, (side * 0.42, 3.4, 2.5), 0, "in"), (0.5, (side * 0.45, 0.62, 2.75), 0.4, "linear"),
                             (0.72, (side * 0.45, 0.62, 2.75), 0.4), (0.84, (side * 1.2, 1.7, 1.8), 0.4), (1.0, rest, 1))
                       for side, rest in ((1, left), (-1, right))),
                     b.strides((LEGS[0], (0.12, 0.6), 0.3, (0.4, 0.5), (0.8, 0.92)),
                               (LEGS[1], (-0.12, 0.3), 0.18, (0.43, 0.53), (0.85, 0.97)))))


def hoa_son(b):
    """The waking mountain: slow to breathe, every step a blow to the ground, and it erupts."""
    stand = b.planted(*LEGS)

    def heave(size):
        return (1 + 0.6 * size, 1 - size, 1 + 0.6 * size)

    b.clip("idle", 3.2, lambda u: {
        "hips": turn(shift=(0, -0.06 + 0.05 * wave(u), 0)),
        "chest": turn(2.5 * wave(u, 1, -0.1)),
        "crater": turn(grow=heave(0.05 * wave(u, 1, -0.22))),
        "head": turn(3 * wave(u, 2), 9 * wave(u, 1, 0.3)),
        "upper_L": turn(z=3 * wave(u)), "upper_R": turn(z=-3 * wave(u))}, True, legs=stand)

    def stomp(u):
        side, lead = wave(u), wave(u, 1, 0.25)
        hit = max(landing(u, 0.0), landing(u, 0.5))
        return {"hips": turn(0, -4 * lead, -5 * side, (0.1 * side, -0.14 - 0.13 * hit + 0.08 * abs(side), 0)),
                "chest": turn(4 + 4 * hit, 6 * lead, 4 * side),
                "crater": turn(0, 0, -3 * wave(u, 1, -0.12), grow=heave(0.08 * hit)),
                "head": turn(6 * hit),
                "upper_L": turn(14 * lead, 0, 3), "upper_R": turn(-14 * lead, 0, -3)}

    b.clip("walk", 2.4, stomp, True, legs=b.walking(0.85, 0.32, 0.64))
    crouch = {"hips": pose(at=(0, -0.36, 0)), "spine": pose(x=14), "chest": pose(x=8), "head": pose(x=10),
              **both_sides("upper", -10, 0, -8), "crater": pose(size=(0.92, 0.82, 0.92))}
    reared = {"hips": pose(at=(0, -0.02, -0.12)), "spine": pose(x=-14), "chest": pose(x=-12), "head": pose(x=-14),
              **both_sides("upper", -104, 0, 22), **both_sides("fore", -30), "crater": pose(size=(1.1, 1.24, 1.1))}
    slam = {"hips": pose(at=(0, -0.5, 0.2)), "spine": pose(x=24), "chest": pose(x=16), "head": pose(x=-14),
            **both_sides("upper", -52, 0, 6), **both_sides("fore", -6), "crater": pose(size=(1.18, 0.82, 1.18))}
    b.clip("attack", 2.6, keys(
        (0.0, {}), (0.24, crouch), (0.44, reared, "out"),
        (0.53, {**reared, "crater": pose(size=(1.15, 1.34, 1.15))}), (0.62, slam, "in"),
        (0.7, {**slam, "crater": pose(size=(0.94, 1.12, 0.94))}), (0.8, {**slam, "crater": pose(size=(1.06, 0.95, 1.06))}),
        (1.0, {})), legs=stand)
    b.clip("hit", 1.05, struck(keys(
        (0.0, {}),
        (0.09, {"hips": pose(at=(0, -0.06, -0.18)), "spine": pose(x=-7, y=6), "chest": pose(x=-11, y=13, z=4),
                "head": pose(x=-19, y=19), "upper_L": pose(x=-20, z=18), "upper_R": pose(x=14, z=-11),
                "crater": pose(x=-8, z=-4, size=(1.11, 0.87, 1.11))}, "out"),
        (0.25, {"hips": pose(at=(0, -0.2, -0.24)), "chest": pose(x=-3, y=6), "head": pose(x=9, y=6),
                "crater": pose(x=6, size=(0.91, 1.18, 0.91))}),
        (0.5, {"hips": pose(at=(0, -0.11, -0.09)), "spine": pose(x=5), "chest": pose(x=8, y=-4),
               "head": pose(x=13, y=-9), "crater": pose(x=-3, size=(1.05, 0.94, 1.05))}),
        (0.74, {"chest": pose(x=-2), "head": pose(x=-5), "crater": pose(size=(0.99, 1.03, 0.99))}),
        (1.0, {})), "crater", "head"), legs=b.step(LEGS[1], -0.4, 0.18, (0.04, 0.27), (0.6, 0.92), [LEGS[0]]))
    knees = {"spine": pose(x=10), "head": pose(x=18), **both_sides("thigh", -30), **both_sides("shin", 96),
             **both_sides("upper", -6, 0, 10), "crater": pose(size=(1.02, 0.95, 1.02))}
    down = {"hips": pose(x=46), "spine": pose(x=22), "chest": pose(x=12), "head": pose(x=-34),
            **both_sides("thigh", -74, 0, 8), **both_sides("shin", 112), **both_sides("upper", -102, 0, 30),
            **both_sides("fore", -14), "crater": pose(x=10, size=(1.08, 0.76, 1.08))}
    b.clip("death", 3.0, keys(
        (0.0, {}), (0.12, {"chest": pose(x=-12), "head": pose(x=-18), "crater": pose(size=(1.12, 1.2, 1.12))}, "out"),
        (0.42, knees, "in"), (0.56, {**knees, "head": pose(x=26)}), (0.82, down, "in"),
        (0.89, {**down, "hips": pose(x=40)}, "out"), (1.0, down, "in")), ground=True)


def thiet_quyen(b):
    """The knuckle-walker: its weight on its fists, which walk, and fall together."""
    stand = b.planted(*LEGS, *ARMS)
    b.clip("idle", 2.4, lambda u: {
        "hips": turn(shift=(0, -0.05 + 0.05 * wave(u), 0)),
        "chest": turn(4 * wave(u, 1, -0.15), grow=(1 + 0.02 * wave(u),) * 3),
        "head": turn(5 * wave(u, 2), 12 * wave(u, 1, 0.3))}, True, legs=stand)
    fists, feet = b.middle(*ARMS), b.middle(*LEGS)

    def lope(u):
        side, lead = wave(u), wave(u, 1, 0.25)
        return {"hips": turn(0, -5 * lead, -4 * side, (0.06 * side, -0.14 + 0.07 * abs(side), 0)),
                "chest": turn(3 * wave(u, 2), 8 * lead, 5 * side),
                "head": turn(4 * wave(u, 2, 0.2), -7 * lead)}

    b.clip("walk", 1.5, lope, True, legs=b.gait(
        (ARMS[0], 0.0, 0.7, 0.42, fists), (LEGS[1], 0.0, 0.62, 0.2, feet),
        (ARMS[1], 0.5, 0.7, 0.42, fists), (LEGS[0], 0.5, 0.62, 0.2, feet)))
    reared = {"hips": pose(x=-20, at=(0, 0.08, -0.2)), "spine": pose(x=-20), "head": pose(x=-6),
              **both_sides("upper", -96, 0, 26), **both_sides("fore", -34)}
    hammer = {"hips": pose(x=6, at=(0, -0.3, 0.22)), "spine": pose(x=10), "head": pose(x=-22),
              **both_sides("upper", -36, 0, 0), **both_sides("fore", -16)}
    b.clip("attack", 1.9, keys(
        (0.0, {}), (0.34, reared, "out"), (0.45, {**reared, "spine": pose(x=-25)}), (0.54, hammer, "in"),
        (0.63, {**hammer, "hips": pose(x=2, at=(0, -0.22, 0.18))}, "out"), (0.74, hammer), (1.0, {})),
        legs=b.planted(*LEGS))
    catch = b.step(LEGS[1], -0.34, 0.14, (0.05, 0.26), (0.62, 0.9), [LEGS[0], ARMS[1]])

    def fist(u, posed, place):
        catch(u, posed, place)
        flung = rise(u, 0.0, 0.08) * (1 - np.clip((u - 0.36) / 0.13, 0, 1) ** 3)  # thrown, and slammed down
        # Off the ground it goes with the body, out and up.
        free = b.legs.at(posed, b.model.node(ARMS[0][2])) + place(np.array([0.2, 0.34, -0.05]), True)
        home = place(b.at(ARMS[0][2]))
        b.hold(posed, ARMS[0], home + (free - home) * flung, place(b.pole(ARMS[0]), True))

    b.clip("hit", 1.0, struck(keys(
        (0.0, {}),
        (0.09, {"hips": pose(x=-6, at=(0, -0.02, -0.18)), "spine": pose(x=-8, y=10), "chest": pose(x=-13, y=17, z=7),
                "head": pose(x=-22, y=-22, z=11)}, "out"),
        (0.28, {"hips": pose(x=-5, at=(0, -0.05, -0.24)), "chest": pose(x=-13, y=11), "head": pose(x=5, y=-9)}),
        (0.49, {"hips": pose(at=(0, -0.22, -0.05)), "spine": pose(x=6), "chest": pose(x=13, y=-6),
                "head": pose(x=-20, y=4)}, "in"),
        (0.68, {"hips": pose(at=(0, -0.08, 0)), "chest": pose(x=-4), "head": pose(x=-12, y=9)}),
        (0.82, {"head": pose(x=-4, y=-8)}), (1.0, {})), "chest", "head"), legs=fist)
    # The fists slide out from under it and its chest comes down between them.
    spread = {"hips": pose(at=(0, -0.2, 0)), "head": pose(x=12), **both_sides("thigh", -20), **both_sides("shin", 40),
              **both_sides("upper", -30, 0, 46), **both_sides("fore", -10)}
    flat = {"hips": pose(x=14, z=58, at=(-0.2, -0.7, 0.1)), "spine": pose(x=10, z=12), "head": pose(x=20, z=24),
            **both_sides("thigh", -44, 0, 6), **both_sides("shin", 70), "upper_L": pose(x=-20, z=-30),
            "upper_R": pose(x=-58, z=-24), "fore_L": pose(x=-30), "fore_R": pose(x=-10)}
    b.clip("death", 2.6, keys(
        (0.0, {}), (0.18, {"spine": pose(x=-18), "head": pose(x=-20)}, "out"), (0.48, spread, "in"),
        (0.58, spread), (0.84, flat, "in"), (0.91, {**flat, "hips": pose(x=14, z=50, at=(-0.2, -0.66, 0.1))}, "out"),
        (1.0, {**flat, "upper_L": pose(x=-10, z=-52)}, "in")),
        ground=True)


# ---------------------------------------------------------------- the two knights
def xich_kiem(b):
    """The swordsman: quick on his feet, and one great cleave from over his shoulder."""
    stand = b.planted(*LEGS)
    b.clip("idle", 2.6, lambda u: {
        "hips": turn(shift=(0, -0.05 + 0.025 * wave(u), 0)),
        "chest": turn(1.8 * wave(u, 1, -0.1), 3 * wave(u)),
        "head": turn(0, 10 * wave(u, 1, 0.3)),
        "upper_R": turn(3 * wave(u, 1, -0.2)), "fore_R": turn(4 * wave(u, 1, -0.3)),
        "upper_L": turn(z=3 * wave(u)),
        "tabard": turn(-3 + 2 * wave(u)),
        "cape1": turn(5 + 4 * wave(u)), "cape2": turn(3 + 6 * wave(u, 1, -0.2))}, True, legs=stand)

    def stride(u):
        side, lead = wave(u), wave(u, 1, 0.25)
        return {"hips": turn(0, -7 * lead, 0, (0.04 * side, -0.13 + 0.07 * abs(side), 0)),
                "chest": turn(6, 11 * lead), "head": turn(-3, -4 * lead),
                "upper_L": turn(28 * lead, 0, 4), "fore_L": turn(-14),
                "upper_R": turn(-9 * lead - 6),
                "tabard": turn(-16 * abs(side)),
                "cape1": turn(6 + 3 * wave(u, 2)), "cape2": turn(2 + 7 * wave(u, 2, -0.2))}

    b.clip("walk", 1.1, stride, True, legs=b.walking(1.1, 0.3, 0.58))
    wound = {"hips": pose(y=-18, at=(0, -0.1, -0.15)), "chest": pose(x=-10, y=-28), "head": pose(y=30),
             "upper_R": pose(x=-132, z=-32), "fore_R": pose(x=-30), "hand_R": pose(x=-14), "upper_L": pose(x=-36, z=20),
             "cape1": pose(x=12)}
    cleft = {"hips": pose(y=14, at=(0, -0.28, 0.4)), "chest": pose(x=20, y=26), "head": pose(x=-10, y=-22),
             "upper_R": pose(x=-42, z=14), "fore_R": pose(x=4), "hand_R": pose(x=66), "upper_L": pose(x=34, z=26),
             "cape1": pose(x=26), "cape2": pose(x=16), "tabard": pose(x=-24)}
    b.clip("attack", 1.6, keys(
        (0.0, {}), (0.36, wound, "out"), (0.47, {**wound, "chest": pose(x=-12, y=-33)}), (0.56, cleft, "in"),
        (0.72, {**cleft, "cape1": pose(x=24), "cape2": pose(x=30)}), (1.0, {})), legs=stand)
    b.clip("hit", 0.85, struck(keys(
        (0.0, {}),
        (0.09, {"hips": pose(y=14, at=(0, -0.06, -0.24)), "chest": pose(x=-19, y=27, z=8),
                "head": pose(x=-22, y=-25, z=-9), "upper_L": pose(x=-15, z=46), "fore_L": pose(x=-38),
                "upper_R": pose(x=19, z=-32), "fore_R": pose(x=-10), "cape1": pose(x=-2), "tabard": pose(x=-18)}, "out"),
        (0.25, {"hips": pose(y=12, at=(0, -0.22, -0.36)), "chest": pose(x=-6, y=19), "head": pose(x=13, y=-11),
                "upper_L": pose(z=25), "upper_R": pose(x=-4, z=-16), "cape1": pose(x=23), "cape2": pose(x=30),
                "tabard": pose(x=-6)}),
        (0.48, {"hips": pose(y=-2, at=(0, -0.2, -0.17)), "chest": pose(x=14, y=-6), "head": pose(x=-3, y=4),
                "upper_R": pose(x=-17, z=4), "cape1": pose(x=6), "cape2": pose(x=-2)}),
        (0.74, {"chest": pose(x=-2), "cape1": pose(x=9), "cape2": pose(x=11)}),
        (1.0, {})), "chest", "head"), legs=b.step(LEGS[1], -0.58, 0.16, (0.02, 0.2), (0.56, 0.86), [LEGS[0]]))
    knelt = {"chest": pose(x=18), "head": pose(x=24), **both_sides("thigh", -24), **both_sides("shin", 96),
             "upper_R": pose(x=-20, z=-8), "upper_L": pose(x=8, z=10), "cape1": pose(x=8), "cape2": pose(x=16),
             "tabard": pose(x=-22)}
    fallen = {"hips": pose(x=72), "chest": pose(x=12), "head": pose(x=-36), **both_sides("thigh", -80, 0, 6),
              **both_sides("shin", 94), "upper_R": pose(x=-128, z=-34), "upper_L": pose(x=-116, z=30),
              "cape1": pose(x=-42, z=8), "cape2": pose(x=-14), "tabard": pose(x=14)}
    b.clip("death", 2.4, keys(
        (0.0, {}), (0.18, {"chest": pose(x=-16, y=-12), "head": pose(x=-16), "upper_L": pose(x=-40, z=36),
                           "upper_R": pose(x=8, z=-28), "cape1": pose(x=16)}, "out"),
        (0.46, knelt, "in"), (0.6, {**knelt, "head": pose(x=32)}), (0.84, fallen, "in"),
        (0.91, {**fallen, "hips": pose(x=66)}, "out"), (1.0, fallen, "in")), ground=True)


# What the swordsman's fist holds and the way the sabre points from it, as boss_drafts.xich_kiem()
# models them, and the way the sabre's back faces.
SABRE_GRIP = np.array([-0.806, 1.186, 0.18])
SABRE = np.array([-0.5, 0.4, 0.77]) / np.linalg.norm([-0.5, 0.4, 0.77])
SABRE_BACK = np.cross(SABRE, [0.0, 0, 1]) / np.linalg.norm(np.cross(SABRE, [0.0, 0, 1]))


class Stroke(tuple):
    """The (point, edge) of a key inside a cut: there the edge is exactly where it is asked to be."""


def cut(way, degrees):
    """The sabre part of the way through a cut that crosses the front going `way`: at 0 it points
    straight ahead, before that it is still behind, at 90 it points along `way`. (point, edge)"""
    way, ahead = np.array(way, float) / np.linalg.norm(way), np.array([0.0, 0, 1])
    a = np.radians(degrees)
    return Stroke((np.sin(a) * way + np.cos(a) * ahead, np.cos(a) * way - np.sin(a) * ahead))


def turned_over(stroke):
    """The same place with the edge the other way about, for the cut back."""
    return Stroke((stroke[0], -stroke[1]))


def aimed(point, edge, way=SABRE, up=SABRE_BACK):
    """The turn that takes the sabre, or what is modelled pointing `way` with its back `up`, to this
    point and edge."""
    point = np.array(point, float) / np.linalg.norm(point)
    back = -np.array(edge, float)
    back = back - point * (back @ point)
    back /= np.linalg.norm(back)
    frame = lambda w, v: np.stack([w, v, np.cross(w, v)], 1)
    return mat_quat(frame(point, back) @ frame(way, up).T)


def sabre(b, *frames, held=(1, SABRE_GRIP, SABRE, SABRE_BACK)):
    """The right arm through a move, posed from the sabre it holds: (u, grip, (point, edge), ease).
    The grip is an offset from the shoulder, or ("floor", spot) for one that stays where it is, and
    None for both is the arm as the pose leaves it. held: another arm and what it holds, as (which
    arm, its grip, the way it points, its back).

    The sabre has one edge, the outer curve, so through a cut() it must go first: the roll that eases
    the wrist, which would turn the flat into the way of the blow, is let off there."""
    which, grip_at, points, up = held
    one_edged = up is SABRE_BACK
    arm, out = ARMS[which], 1.0 if which else -1.0
    root, fore_, end = (b.model.node(n) for n in arm)
    to_grip = grip_at - b.at(arm[2])
    turns = [None if f[2] is None else aimed(*f[2], points, up) for f in frames]

    def spot(posed, place, grip):
        if isinstance(grip[0], str):
            return place(np.array(grip[1], float))
        return b.legs.at(posed, root) + np.array(grip, float)

    def run(u, posed, place):
        i = 0
        while i < len(frames) - 2 and u > frames[i + 1][0]:
            i += 1
        first, second = frames[i], frames[i + 1]
        t = EASES[second[3] if len(second) > 3 else "smooth"](
            float(np.clip((u - first[0]) / max(second[0] - first[0], 1e-6), 0, 1)))
        if first[1] is None and second[1] is None:
            return
        free = b.glb.worlds(posed)[end]
        own = mat_quat(free[:3, :3] / np.linalg.norm(free[:3, :3], axis=0))
        rest = b.worlds[end][:3, :3]
        own = quat_mul(own, mat_quat(rest) * np.array([-1, -1, -1, 1]))
        loose = free[:3, 3] + quat_mat(own) @ to_grip
        ends = [(loose, own) if f[1] is None else (spot(posed, place, f[1]), q)
                for f, q in ((first, turns[i]), (second, turns[i + 1]))]
        facing = slerp(ends[0][1], ends[1][1], t)
        grip = ends[0][0] + (ends[1][0] - ends[0][0]) * t
        shoulder = b.legs.at(posed, root)
        # The elbow hangs out and down, away from the ribs, and goes out as the hand goes over.
        over = rise(grip[1] - shoulder[1], 0.0, 0.8)
        elbow = np.array([(-0.8 - 0.2 * over) * out, -0.7 + 0.6 * over, -0.35])
        used = 1.0 - t if second[1] is None else t if first[1] is None else 1.0
        if one_edged:
            used *= 1.0 - (1.0 - t) * isinstance(first[2], Stroke) - t * isinstance(second[2], Stroke)
        point = quat_mat(facing) @ points
        for _ in range(3):  # the fist rolls about the grip, so the wrist bends less
            b.hold(posed, arm, grip - quat_mat(facing) @ to_grip, elbow, facing)
            fore, fist = b.legs.at(posed, end) - b.legs.at(posed, fore_), quat_mat(facing) @ to_grip
            fore, fist = fore - point * (point @ fore), fist - point * (point @ fist)
            off = np.arctan2(point @ np.cross(fist, fore), fist @ fore)
            half = np.radians(32) * np.sin(off) * used / 2
            facing = quat_mul(np.array([*point * np.sin(half), np.cos(half)]), facing)
        b.hold(posed, arm, grip - quat_mat(facing) @ to_grip, elbow, facing)
    return run


def xich_kiem_moves(b):
    """The swordsman's: two plain blows, the flat cut (chem_kiem) and the overhead one (bo_kiem),
    and two great ones, the stamp (dam_dat) and the sabre driven into the ground (cam_kiem)."""
    stand = b.planted(*LEGS)

    def with_sabre(feet, *frames):
        arm = sabre(b, *frames)

        def legs(u, posed, place):
            feet(u, posed, place)
            arm(u, posed, place)
            b.trail_cloak(posed)
        return legs

    loose = (None, None)
    flat, down = (1.0, -0.1, 0), (0.0, -1, 0)

    # The flat cut: wound back past its right side, a stride in, and the blade right across.
    wound = {"hips": pose(y=-24, at=(0, -0.2, -0.16)), "chest": pose(x=4, y=-34), "head": pose(y=46),
             "upper_L": pose(x=-46, z=24), "fore_L": pose(x=-34), "cape1": pose(x=10, y=10), "tabard": pose(x=-8)}
    across = {"hips": pose(y=8, at=(0, -0.32, 0.36)), "chest": pose(x=12, y=6), "head": pose(x=-6, y=-8),
              "upper_L": pose(x=16, z=34), "fore_L": pose(x=-20), "cape1": pose(x=30, y=-12), "cape2": pose(x=16),
              "tabard": pose(x=-26)}
    past = {"hips": pose(y=20, at=(0, -0.3, 0.42)), "chest": pose(x=10, y=36), "head": pose(x=-4, y=-34),
            "upper_L": pose(x=38, z=30), "fore_L": pose(x=-24), "cape1": pose(x=24, y=-26), "cape2": pose(x=26),
            "tabard": pose(x=-20)}
    b.clip("chem_kiem", 1.5, keys(
        (0.0, {}), (0.3, wound, "out"), (0.4, {**wound, "chest": pose(x=3, y=-39)}), (0.49, across, "in"),
        (0.56, past, "out"), (0.68, {**past, "cape1": pose(x=12, y=-10), "cape2": pose(x=8)}), (1.0, {})),
        legs=with_sabre(b.step(LEGS[1], 0.62, 0.16, (0.38, 0.48), (0.74, 0.94), [LEGS[0]]),
                        (0.0, *loose), (0.3, (-0.75, -0.42, -0.55), cut(flat, -128), "out"),
                        (0.4, (-0.72, -0.4, -0.62), cut(flat, -136)), (0.45, (-0.86, -0.42, 0.45), cut(flat, -62), "in"),
                        (0.49, (-0.25, -0.45, 1.15), cut(flat, 8), "linear"),
                        (0.53, (0.5, -0.5, 0.95), cut(flat, 72), "linear"),
                        (0.58, (0.78, -0.55, 0.62), cut(flat, 112), "out"),
                        (0.68, (0.78, -0.58, 0.6), cut(flat, 116)), (0.96, *loose), (1.0, *loose)))

    # The overhead cut: up on its toes, the sabre hanging down its back, then down to the floor.
    reared = {"hips": pose(x=-8, at=(0, 0.02, -0.12)), "chest": pose(x=-17, y=-8), "head": pose(x=14, y=6),
              "upper_L": pose(x=-78, z=16), "fore_L": pose(x=-34), "cape1": pose(x=-4), "tabard": pose(x=4)}
    hewn = {"hips": pose(x=12, at=(0, -0.5, 0.42)), "chest": pose(x=28, y=8), "head": pose(x=-26, y=-6),
            "upper_L": pose(x=40, z=34), "fore_L": pose(x=-16), "cape1": pose(x=34), "cape2": pose(x=22),
            "tabard": pose(x=-62)}
    b.clip("bo_kiem", 2.0, keys(
        (0.0, {}), (0.32, reared, "out"), (0.42, {**reared, "chest": pose(x=-21, y=-9)}), (0.5, hewn, "in"),
        (0.54, {**hewn, "hips": pose(x=10, at=(0, -0.46, 0.42))}, "out"),
        (0.72, {**hewn, "cape1": pose(x=14), "cape2": pose(x=6)}), (1.0, {})),
        legs=with_sabre(b.step(LEGS[0], 0.72, 0.24, (0.36, 0.49), (0.78, 0.94), [LEGS[1]]),
                        (0.0, *loose), (0.16, (-0.35, 0.1, 0.95), cut(down, -70)),
                        (0.32, (0.12, 1.12, 0.12), cut(down, -142), "out"),
                        (0.42, (0.12, 1.12, 0.02), cut(down, -152)), (0.455, (0.16, 1.05, 0.6), cut(down, -85), "in"),
                        (0.48, (0.22, 0.2, 1.28), cut(down, -20), "linear"),
                        (0.5, (0.26, -0.62, 1.12), cut(down, 36), "linear"),
                        (0.54, (0.26, -0.58, 1.12), cut(down, 33)), (0.72, (0.26, -0.6, 1.12), cut(down, 35)),
                        (0.96, *loose), (1.0, *loose)))

    # The stamp: one knee up to its chest, the sabre held clear, and the whole of it down on that foot.
    lifted = {"hips": pose(x=-7, at=(-0.08, -0.02, -0.2)), "chest": pose(x=-13, y=10), "head": pose(x=8, y=-8),
              "upper_L": pose(x=-62, z=48), "fore_L": pose(x=-58), "cape1": pose(x=2), "tabard": pose(x=-58)}
    stamped = {"hips": pose(x=10, at=(0, -0.56, 0.32)), "chest": pose(x=25, y=-10), "head": pose(x=-28, y=8),
               "upper_L": pose(x=28, z=52), "fore_L": pose(x=-30), "cape1": pose(x=40), "cape2": pose(x=26),
               "tabard": pose(x=-66)}
    stamp = keys((0.0, {}), (0.32, lifted, "out"), (0.4, {**lifted, "chest": pose(x=-16, y=11)}),
                 (0.46, stamped, "in"), (0.52, {**stamped, "hips": pose(x=8, at=(0, -0.5, 0.32))}, "out"),
                 (0.74, {**stamped, "cape1": pose(x=16), "cape2": pose(x=8)}), (1.0, {}))

    def shaken(u):
        out = stamp(u)
        ring_ = rise(u, 0.45, 0.47) * np.exp(-max(u - 0.47, 0) / 0.05)
        more(out, "chest", x=4 * ring_ * np.sin(u * 230))
        more(out, "head", x=5 * ring_ * np.sin(u * 210))
        return out

    def stamping(u, posed, place):
        b.hold(posed, LEGS[1], place(b.at("foot_R")), place(b.pole(LEGS[1]), True))
        up, fell, home = rise(u, 0.06, 0.32), rise(u, 0.4, 0.46) ** 2, rise(u, 0.78, 0.96)
        high = 1.25 * up * (1 - fell) + 0.18 * np.sin(np.pi * home)
        spot = b.at("foot_L") + np.array([0.0, high, 0.5 * up + 0.28 * fell - 0.78 * home])
        b.hold(posed, LEGS[0], place(spot), place(b.pole(LEGS[0]), True))

    b.clip("dam_dat", 2.6, shaken, legs=with_sabre(
        stamping, (0.0, *loose), (0.32, (-0.95, 0.35, -0.1), cut((-0.8, 0.6, 0), 62), "out"),
        (0.4, (-0.95, 0.4, -0.15), cut((-0.8, 0.6, 0), 68)), (0.46, (-0.95, -0.62, -0.25), cut((-0.9, -0.1, 0), 100), "in"),
        (0.74, (-0.95, -0.6, -0.22), cut((-0.9, -0.1, 0), 98)), (0.96, *loose), (1.0, *loose)))

    # The sabre driven into the ground: raised point down, sunk to a third, and wrung as the fire turns.
    under = ((0.0, -1, 0.04), (0.1, 0, 1))
    raised = {"hips": pose(x=-6, at=(0, 0.0, -0.08)), "chest": pose(x=-15, y=-6), "head": pose(x=10),
              "upper_L": pose(x=-50, z=42), "fore_L": pose(x=-46), "cape1": pose(x=0)}
    driven = {"hips": pose(x=10, at=(0, -0.62, 0.22)), "chest": pose(x=22, y=10), "head": pose(x=-20, y=-6),
              "upper_L": pose(x=44, z=40), "fore_L": pose(x=-22), "cape1": pose(x=32), "cape2": pose(x=18),
              "tabard": pose(x=-66)}
    sunk = ("floor", (-0.3, 1.52, 1.5))
    plunge = keys((0.0, {}), (0.26, raised, "out"), (0.33, {**raised, "chest": pose(x=-19, y=-7)}),
                  (0.39, driven, "in"), (0.76, driven), (0.86, {"chest": pose(x=4), "cape1": pose(x=10)}), (1.0, {}))

    def wrung(u):
        out = plunge(u)
        roar = between_times(u, 0.4, 0.76)
        more(out, "chest", x=1.6 * roar * np.sin(u * 150), z=1.2 * roar * np.sin(u * 118))
        more(out, "cape1", x=(16 + 9 * np.sin(u * 70)) * roar)
        more(out, "cape2", x=(12 + 14 * np.sin(u * 70 - 1.1)) * roar)
        more(out, "upper_L", z=22 * roar)
        return out

    b.clip("cam_kiem", 3.4, wrung, legs=with_sabre(
        b.step(LEGS[0], 0.6, 0.2, (0.29, 0.385), (0.82, 0.96), [LEGS[1]]),
        (0.0, *loose), (0.14, (-0.35, -0.1, 0.95), cut(down, -20)), (0.26, (0.12, 0.72, 0.85), under, "out"),
        (0.33, (0.12, 0.82, 0.8), under), (0.39, sunk, under, "in"), (0.76, sunk, under),
        (0.83, (0.1, 0.1, 1.05), under, "in"), (0.96, *loose), (1.0, *loose)))


class Standard:
    """The standard-bearer's standard and the hands on it, for its clips."""
    MAST = np.array([0.196, 0.981, 0.0])  # the way the pole runs from the grip
    FIST = 0.33  # from a wrist to what its fingers hold

    def __init__(self, b):
        self.b = b
        self.node = b.model.node("standard")
        self.rest_at = b.at("standard")
        self.grip = b.at("hand_L") - b.at("standard")
        self.pole = b.pole(ARMS[0])

    def carried(self, posed, weight=1.0):
        """The left hand on the standard; with less than 1, part of the way back to hanging free."""
        b = self.b
        frame = b.glb.worlds(posed)[self.node]
        way = frame[:3, :3]
        free = b.legs.at(posed, b.model.node("hand_L"))
        wrist = free + (frame[:3, 3] + way @ self.grip - free) * weight
        if weight > 0:
            b.hold(posed, ARMS[0], wrist, self.pole, mat_quat(way) if weight > 0.5 else None)

    def turned(self, x=0.0, y=0.0, z=0.0, grip=None):
        """The standard turned (first tipped, then swung round, then leant) with its grip at a spot."""
        return pose(x, y, z, at=(0, 0, 0) if grip is None else np.array(grip) - self.rest_at)

    def gripping(self, posed, arm, spot, weight):
        """Takes hold of a spot: the wrist on the shoulder's side of it, the fist toward it. With
        less than 1, part of the way from where the arm hangs."""
        if weight <= 1e-3:
            return
        b = self.b
        root, end = b.model.node(arm[0]), b.model.node(arm[2])
        shoulder, free = b.legs.at(posed, root), b.legs.at(posed, end)
        wrist = spot + (shoulder - spot) / max(np.linalg.norm(shoulder - spot), 1e-6) * self.FIST
        target = free + (wrist - free) * weight
        b.legs.reach(posed, root, b.model.node(arm[1]), end, target, b.pole(arm))
        frame = b.glb.worlds(posed)[end][:3, :3]
        now = mat_quat(frame / np.linalg.norm(frame, axis=0))
        rest = b.worlds[end][:3, :3]
        rest = mat_quat(rest / np.linalg.norm(rest, axis=0))
        held = quat_mul(between(np.array([0.0, -1, 0]), spot - wrist), rest)
        b.legs.turn(posed, end, quat_mul(slerp(now, held, weight), now * np.array([-1, -1, -1, 1])))

    def wielding(self, feet, hands, second=-0.5):
        """The legs of a clip held in both hands. hands(u): how far both are on it, 0 for the left
        alone; second: how far along the pole from the left hand the right one is, or a function of u."""
        def legs(u, posed, place):
            feet(u, posed, place)
            both = hands(u)
            frame = self.b.glb.worlds(posed)[self.node]
            along = frame[:3, :3] @ self.MAST
            self.carried(posed, 1.0 - both)
            self.gripping(posed, ARMS[0], frame[:3, 3], both)
            self.gripping(posed, ARMS[1], frame[:3, 3] + along * (second(u) if callable(second) else second), both)
            self.b.trail_cloak(posed)
        return legs


def tan_ky(b):
    """The standard-bearer: its standard planted beside it, carried at the march, and struck into the
    ground to call."""
    standard = Standard(b)
    carried, turned_staff, gripping = standard.carried, standard.turned, standard.gripping
    wielding, staff, mast = standard.wielding, standard.node, Standard.MAST
    fist_long = Standard.FIST
    arm, right = ARMS

    def with_standard(legs, weight=lambda u: 1.0):
        def run(u, posed, place):
            legs(u, posed, place)
            carried(posed, weight(u))
        return run

    stand = with_standard(b.planted(*LEGS))

    def banner(x1, x2, y1=0.0, y2=0.0):
        return {"banner1": turn(x1, y1), "banner2": turn(x2, y2)}

    b.clip("idle", 2.8, lambda u: {
        "hips": turn(shift=(0, -0.05 + 0.02 * wave(u), 0)),
        "chest": turn(1.5 * wave(u, 1, -0.1)), "head": turn(0, 9 * wave(u, 1, 0.3)),
        "upper_R": turn(z=-3 * wave(u)),
        "cape1": turn(3 + 3 * wave(u)), "cape2": turn(2 + 4 * wave(u, 1, -0.2)),
        **banner(-6 - 4 * wave(u), -3 - 7 * wave(u, 1, -0.25), 4 * wave(u, 1, -0.2), 7 * wave(u, 1, -0.45))},
        True, legs=stand)

    def march(u):
        side, lead = wave(u), wave(u, 1, 0.25)
        return {"hips": turn(0, -4 * lead, 0, (0.04 * side, -0.11 + 0.06 * abs(side), 0)),
                "chest": turn(4, 6 * lead), "head": turn(-3, -3 * lead),
                "upper_R": turn(-24 * lead, 0, -5), "fore_R": turn(-12),
                "standard": turn(4 + 4 * wave(u, 2), shift=(0, 0.2 + 0.07 * abs(side), 0.06)),
                "cape1": turn(7 + 3 * wave(u, 2)), "cape2": turn(4 + 6 * wave(u, 2, -0.2)),
                **banner(6 + 5 * wave(u, 2), 8 + 9 * wave(u, 2, -0.2), 5 * side, 9 * wave(u, 1, -0.2))}

    b.clip("walk", 1.5, march, True, legs=with_standard(b.walking(0.8, 0.24, 0.6)))
    def trailing(legs):
        def run(u, posed, place):
            legs(u, posed, place)
            b.trail_cloak(posed)
        return run

    # Takes the standard in both hands, winds it back, sweeps it flat across the field with its
    # cloth streaming, raises it high, drives its butt into the ground and roars beside it.
    stepped = b.step(LEGS[1], 0.52, 0.22, (0.26, 0.37), (0.86, 0.98), [LEGS[0]])

    def two_handed(u, posed, place):
        stepped(u, posed, place)
        frame = b.glb.worlds(posed)[staff]
        turn_ = frame[:3, :3]
        along = turn_ @ mast
        both = rise(u, 0.02, 0.13) * (1 - rise(u, 0.84, 0.97))
        carried(posed, 1.0 - both)
        gripping(posed, arm, frame[:3, 3], both)
        # The right hand holds below the left in the sweep and above it to drive the pole down.
        above = rise(u, 0.42, 0.52)
        gripping(posed, right, frame[:3, 3] + along * (-0.5 + 1.0 * above),
                 rise(u, 0.05, 0.16) * (1 - rise(u, 0.62, 0.69)))
        b.trail_cloak(posed)

    gather = {"standard": turned_staff(x=12, y=-20, grip=(0.25, 1.55, 0.82)), "hips": pose(y=-6, at=(0, -0.22, 0)),
              "skirt": pose(size=(1.08, 0.82, 1.08)), "chest": pose(x=10, y=20), "head": pose(x=6, y=-14)}
    cocked = {"standard": turned_staff(x=88, y=-112, grip=(-0.28, 1.9, 0.72)), "hips": pose(y=-18, at=(0, -0.2, -0.14)),
              "skirt": pose(size=(1.08, 0.84, 1.08)), "chest": pose(x=-4, y=-30), "head": pose(y=34), "cape1": pose(x=10, y=10),
              "banner1": pose(x=-30, y=10), "banner2": pose(x=-20, y=8)}
    across = {"standard": turned_staff(x=94, y=0, grip=(-0.05, 1.72, 1.12)), "hips": pose(y=2, at=(0, -0.34, 0.16)),
              "skirt": pose(size=(1.08, 0.72, 1.08)), "chest": pose(x=16, y=2), "head": pose(x=2), "cape1": pose(x=22), "cape2": pose(x=18),
              "banner1": pose(x=-30, y=-36), "banner2": pose(x=-16, y=-42)}
    through = {"standard": turned_staff(x=88, y=104, grip=(0.36, 1.8, 0.84)), "hips": pose(y=16, at=(0, -0.28, 0.16)),
               "skirt": pose(size=(1.08, 0.76, 1.08)), "chest": pose(x=8, y=28), "head": pose(y=-20), "cape1": pose(x=12, y=-16), "cape2": pose(x=14, y=-18),
               "banner1": pose(x=-34, y=-24), "banner2": pose(x=-24, y=-30)}
    high = {"standard": turned_staff(x=-7, grip=(0.15, 2.42, 0.6)), "hips": pose(at=(0, -0.16, 0.14)), "chest": pose(x=-14),
            "head": pose(x=-22), "cape1": pose(x=8), "cape2": pose(x=6), "banner1": pose(x=18),
            "banner2": pose(x=24)}
    driven = {"standard": turned_staff(x=5, grip=(0.22, 0.95, 0.88)), "hips": pose(at=(0, -0.28, 0.18)),
              "chest": pose(x=24), "head": pose(x=10), "cape1": pose(x=36), "cape2": pose(x=26),
              "skirt": pose(size=(1.1, 0.74, 1.1)), "banner1": pose(x=-34), "banner2": pose(x=-30)}
    cry = {"standard": turned_staff(z=-4, grip=(0.82, 0.96, 0.56)), "hips": pose(at=(0, -0.08, 0.04)),
           "chest": pose(x=-15, y=-8), "head": pose(x=-30), "upper_R": pose(x=-150, z=-26), "fore_R": pose(x=-26),
           "cape1": pose(x=14), "cape2": pose(x=12)}
    wielded = keys(
        (0.0, {}), (0.12, gather), (0.24, cocked, "out"), (0.29, cocked), (0.345, across, "in"),
        (0.41, through, "out"), (0.515, high), (0.545, {**high, "chest": pose(x=-18), "head": pose(x=-24)}),
        (0.6, driven, "in"), (0.66, {**driven, "banner1": pose(x=16), "banner2": pose(x=26),
                                     "skirt": pose(size=(1.06, 0.8, 1.06))}),
        (0.73, cry, "out"), (0.84, {**cry, "upper_R": pose(x=-160, z=-20), "head": pose(x=-34)}), (1.0, {}))

    def call(u):
        out = wielded(u)
        flying = between_times(u, 0.64, 0.95, 0.06)
        more(out, "banner1", x=7 * flying * np.sin(u * 68), y=9 * flying * np.sin(u * 55))
        more(out, "banner2", x=12 * flying * np.sin(u * 68 - 1.3), y=17 * flying * np.sin(u * 55 - 1.4))
        roar = between_times(u, 0.72, 0.86)
        more(out, "head", y=7 * roar * np.sin(u * 80))
        more(out, "upper_R", x=8 * roar * np.sin(u * 62))
        more(out, "chest", z=2.0 * roar * np.sin(u * 90))
        return out

    b.clip("attack", 3.3, call, legs=two_handed)
    b.clip("hit", 0.95, struck(keys(
        (0.0, {}),
        (0.09, {"hips": pose(y=-10, at=(0, -0.06, -0.2)), "chest": pose(x=-17, y=-23, z=-6),
                "head": pose(x=-23, y=19, z=8), "upper_R": pose(x=15, z=-46), "fore_R": pose(x=-28),
                "standard": pose(x=-11, z=-4, at=(0, 0, -0.1)), "banner1": pose(x=-18), "banner2": pose(x=-8)}, "out"),
        (0.25, {"skirt": pose(size=(1.05, 0.84, 1.05)), "hips": pose(y=-8, at=(0, -0.2, -0.26)), "chest": pose(x=-6, y=-14), "head": pose(x=13, y=6),
                "upper_R": pose(x=-4, z=-25), "standard": pose(x=-7, at=(0, 0, -0.16)), "banner1": pose(x=18),
                "banner2": pose(x=27), "cape1": pose(x=21), "cape2": pose(x=28)}),
        (0.5, {"skirt": pose(size=(1.05, 0.84, 1.05)), "hips": pose(at=(0, -0.22, -0.1)), "chest": pose(x=15, y=4), "head": pose(x=9, y=-7),
               "standard": pose(x=7), "banner1": pose(x=-13), "banner2": pose(x=-20), "cape1": pose(x=4),
               "upper_R": pose(x=-8, z=-6)}),
        (0.74, {"chest": pose(x=-2), "banner1": pose(x=7), "banner2": pose(x=11), "cape1": pose(x=7)}),
        (1.0, {})), "chest", "head"),
        legs=trailing(with_standard(b.step(LEGS[1], -0.46, 0.15, (0.03, 0.22), (0.58, 0.88), [LEGS[0]]))))

    # It holds to its standard as long as it can: down on its knees with it, then over, and the
    # standard after it.
    home = [b.at(chain[2]) for chain in LEGS]

    def knees(u, posed, place):
        back = rise(u, 0.16, 0.5)
        for chain, spot in zip(LEGS, home):
            b.hold(posed, chain, place(spot + np.array([0, 0.0, -0.34 * back])), place(np.array([0.0, -0.2, 1]), True))
        carried(posed, 1.0 - rise(u, 0.62, 0.74))

    butt = -b.at("standard")
    butt[0] += -0.2 * b.at("standard")[1]
    flag = b.carried_by("standard", "banner1", "banner2")

    def fall(u):
        """The standard going over on its butt, which stays where it stood until the crossbar or
        the cloth reaches the ground and it comes to rest on that."""
        angle = np.radians(-76 * rise(u, 0.62, 0.92) ** 1.7)
        way = np.array([[np.cos(angle), -np.sin(angle), 0], [np.sin(angle), np.cos(angle), 0], [0, 0, 1]])
        shift = butt - way @ butt
        lowest = ((flag - b.at("standard")) @ way.T + b.at("standard") + shift)[:, 1].min()
        shift[1] -= min(lowest, 0.0)
        return {"standard": turn(z=float(np.degrees(angle)), shift=shift)}

    drop = keys(
        (0.0, {}), (0.16, {"chest": pose(x=-14), "head": pose(x=-18), "upper_R": pose(x=-20, z=-30)}, "out"),
        (0.5, {"hips": pose(at=(0, -0.62, -0.05)), "chest": pose(x=14), "head": pose(x=26), "skirt": pose(size=(1.14, 0.58, 1.14)),
               "cape1": pose(x=14), "cape2": pose(x=42), "upper_R": pose(x=-10, z=-10)}, "in"),
        (0.66, {"hips": pose(at=(0, -0.62, -0.05)), "chest": pose(x=18), "head": pose(x=34),
                "skirt": pose(size=(1.14, 0.58, 1.14)), "cape1": pose(x=15), "cape2": pose(x=42)}),
        (0.92, {"hips": pose(x=34, at=(0, -0.74, 0.04)), "chest": pose(x=30), "head": pose(x=14),
                "skirt": pose(x=-30, size=(1.2, 0.5, 1.2)), "cape1": pose(x=-20), "cape2": pose(x=-4),
                "upper_L": pose(x=-70, z=20), "upper_R": pose(x=-66, z=-24)}, "in"),
        (1.0, {"hips": pose(x=36, at=(0, -0.76, 0.05)), "chest": pose(x=31), "head": pose(x=16),
               "skirt": pose(x=-32, size=(1.2, 0.48, 1.2)), "cape1": pose(x=-22), "cape2": pose(x=-6),
               "upper_L": pose(x=-72, z=20), "upper_R": pose(x=-68, z=-24)}))
    b.clip("death", 2.8, lambda u: {**drop(u), **fall(u)}, legs=knees)

    # The great moves, with the standard in the same two hands.
    def flying(out, u, amount, pace):
        """The cloth whipping in a wind of its own."""
        more(out, "banner1", x=8 * amount * np.sin(u * pace), y=10 * amount * np.sin(u * pace * 0.8))
        more(out, "banner2", x=13 * amount * np.sin(u * pace - 1.3), y=18 * amount * np.sin(u * pace * 0.8 - 1.4))
        return out

    both_from = lambda start, end: lambda u: rise(u, 0.02, start) * (1 - rise(u, end, min(end + 0.16, 0.99)))

    # The sweep: wound back past its right side and right across, at the length of the pole.
    b.clip("quet_co", 1.9, keys(
        (0.0, {}), (0.18, gather), (0.36, cocked, "out"), (0.45, cocked), (0.54, across, "in"), (0.64, through, "out"),
        (0.74, through), (1.0, {})),
        legs=wielding(b.step(LEGS[1], 0.52, 0.2, (0.42, 0.54), (0.8, 0.96), [LEGS[0]]), both_from(0.18, 0.78)))

    # The thrust: levelled and drawn back to the hip, then the whole length of it forward.
    drawn = {"standard": turned_staff(x=88, y=-8, grip=(0.05, 1.5, 0.42)), "hips": pose(y=-20, at=(0, -0.24, -0.22)),
             "skirt": pose(size=(1.08, 0.8, 1.08)), "chest": pose(x=4, y=-26), "head": pose(y=40), "cape1": pose(x=8),
             "banner1": pose(x=-62), "banner2": pose(x=-10)}
    thrust = {"standard": turned_staff(x=91, y=-2, grip=(-0.05, 1.62, 1.55)), "hips": pose(y=8, at=(0, -0.34, 0.5)),
              "skirt": pose(size=(1.1, 0.72, 1.1)), "chest": pose(x=20, y=14), "head": pose(x=-12, y=-14),
              "cape1": pose(x=34), "cape2": pose(x=26), "banner1": pose(x=-20), "banner2": pose(x=16)}
    b.clip("dam_co", 1.5, keys(
        (0.0, {}), (0.36, drawn, "out"), (0.46, {**drawn, "chest": pose(x=3, y=-31)}), (0.53, thrust, "in"),
        (0.68, {**thrust, "banner1": pose(x=-66), "banner2": pose(x=-14)}), (1.0, {})),
        legs=wielding(b.step(LEGS[0], 0.75, 0.18, (0.43, 0.53), (0.76, 0.95), [LEGS[1]]), both_from(0.3, 0.72), -0.62))

    # The muster: lifted high, driven into the ground, and a cry that calls its dead up.
    muster = keys(
        (0.0, {}), (0.2, high), (0.26, {**high, "chest": pose(x=-18), "head": pose(x=-26)}), (0.32, driven, "in"),
        (0.38, {**driven, "banner1": pose(x=16), "banner2": pose(x=26), "skirt": pose(size=(1.06, 0.8, 1.06))}),
        (0.47, cry, "out"), (0.8, {**cry, "upper_R": pose(x=-160, z=-20), "head": pose(x=-34)}), (1.0, {}))

    def mustering(u):
        out = flying(muster(u), u, between_times(u, 0.34, 0.94, 0.06), 88)
        roar = between_times(u, 0.45, 0.82)
        more(out, "head", y=7 * roar * np.sin(u * 100))
        more(out, "upper_R", x=8 * roar * np.sin(u * 70))
        more(out, "chest", z=2.0 * roar * np.sin(u * 110))
        return out

    b.clip("trieu_quan", 4.0, mustering, legs=wielding(
        b.planted(*LEGS), lambda u: rise(u, 0.03, 0.15) * (1 - rise(u, 0.36, 0.44)), 0.5))

    # The three winds: held up before its face in both hands while they gather, then tipped at whoever
    # they are for.
    held_up = {"standard": turned_staff(x=9, z=11, grip=(0.0, 2.3, 1.02)), "hips": pose(at=(0, -0.1, 0.05)),
               "chest": pose(x=-10), "head": pose(x=-16), "cape1": pose(x=16), "cape2": pose(x=14)}
    sent = {"standard": turned_staff(x=58, z=0, grip=(0.02, 1.85, 1.25)), "hips": pose(at=(0, -0.3, 0.34)),
            "skirt": pose(size=(1.08, 0.76, 1.08)), "chest": pose(x=20), "head": pose(x=-14), "cape1": pose(x=30),
            "cape2": pose(x=24), "banner1": pose(x=-20), "banner2": pose(x=20)}
    winds = keys((0.0, {}), (0.22, held_up, "out"), (0.46, {**held_up, "chest": pose(x=-15), "head": pose(x=-21)}),
                 (0.53, sent, "in"), (0.72, sent), (1.0, {}))

    def calling(u):
        out = flying(winds(u), u, between_times(u, 0.14, 0.9, 0.08), 84)
        strain = between_times(u, 0.24, 0.46)
        more(out, "standard", z=2.2 * strain * np.sin(u * 120))
        more(out, "chest", z=1.6 * strain * np.sin(u * 120))
        more(out, "cape1", x=10 * strain * (1 + np.sin(u * 60)))
        more(out, "cape2", x=10 * strain * (1 + np.sin(u * 60 - 1.0)))
        return out

    b.clip("goi_loc", 3.4, calling, legs=wielding(
        b.step(LEGS[0], 0.5, 0.18, (0.44, 0.53), (0.78, 0.95), [LEGS[1]]), both_from(0.17, 0.76), -0.45))

    # The ragged standard: alone, it bows over the cloth until that burns, tears off its helmet by the
    # horn and throws it away, roars with the fire that is its head, and leaps to bring the burning standard
    # down like an axe. Whoever plays the clip carries it forward, and keeps the helmet off afterwards
    # (helm small), since every other clip has it on. The fire itself is particles, not in the model.
    bowed = {"standard": turned_staff(x=14, z=6, grip=(0.2, 1.35, 0.85)), "hips": pose(at=(0, -0.3, 0)),
             "skirt": pose(size=(1.08, 0.78, 1.08)), "chest": pose(x=30), "head": pose(x=30), "cape1": pose(x=10),
             "cape2": pose(x=14)}
    raging = {"standard": turned_staff(x=-6, z=8, grip=(0.1, 2.45, 0.75)), "hips": pose(at=(0, -0.12, 0.05)), "chest": pose(x=-20),
              "head": pose(x=-34), "cape1": pose(x=24), "cape2": pose(x=20)}
    sprung = {"standard": turned_staff(x=-28, grip=(0.0, 2.2, 0.55)), "hips": pose(x=8, at=(0, -0.46, -0.1)),
              "skirt": pose(size=(1.12, 0.66, 1.12)), "chest": pose(x=14), "head": pose(x=-20), "cape1": pose(x=12)}
    leapt = {"motion": pose(at=(0, 1.25, 0)), "standard": turned_staff(x=-52, grip=(0.0, 2.75, 0.3)), "hips": pose(x=6),
             "chest": pose(x=-20), "head": pose(x=6), "cape1": pose(x=6), "cape2": pose(x=-6), "banner1": pose(x=26),
             "banner2": pose(x=22)}
    felled = {"standard": turned_staff(x=88, grip=(0.0, 0.86, 1.25)), "hips": pose(x=10, at=(0, -0.5, 0.34)),
              "skirt": pose(size=(1.14, 0.62, 1.14)), "chest": pose(x=36), "head": pose(x=-30), "cape1": pose(x=48),
              "cape2": pose(x=34), "banner1": pose(x=-14), "banner2": pose(x=2)}
    rage = keys((0.0, {}), (0.14, bowed, "out"), (0.26, bowed), (0.34, raging, "out"), (0.5, raging), (0.57, sprung),
                (0.6, sprung), (0.66, leapt, "out"), (0.7, leapt), (0.75, felled, "in"),
                (0.87, {**felled, "cape1": pose(x=26), "cape2": pose(x=20)}), (1.0, {}))

    before, tearing, after = 1.144, 1.5, 3.256  # seconds: up to the helmet, at it, and from the roar on
    whole = before + tearing + after

    def without(u):
        """The moment of the rest of the move, which waits while the helmet comes off."""
        t = u * whole
        return (min(t, before) + max(t - before - tearing, 0.0)) / (before + after)

    def at_helm(u):
        return float(np.clip((u * whole - before) / tearing, 0, 1))

    # 0 to 1 through the tearing: it takes hold by HOLD, has it off at POP and lets go of it at TOSS.
    HOLD, POP, TOSS = 0.27, 0.52, 0.8
    horn = np.array([-0.5, 2.92, 0.28])
    lifted = keys((0.0, {}), (0.25, {"chest": pose(x=-22, y=10), "head": pose(x=-22, z=-8)}),
                  (0.46, {"chest": pose(x=-16, y=14), "head": pose(x=-10, z=-15)}),
                  (0.6, {"chest": pose(x=-44, y=-12, z=4), "head": pose(x=-44, z=5)}, "out"),
                  (0.72, {"chest": pose(x=-44, y=-18, z=4), "head": pose(x=-42)}),
                  (0.82, {"chest": pose(x=-30, y=-4), "head": pose(x=-34, y=10)}, "in"),
                  (1.0, {"chest": pose(x=-26), "head": pose(x=-24)}))
    carried_off = track(
        (POP, dict(spot=(0, 0, 0), tip=0.0)), (0.62, dict(spot=(-1.15, 3.35, 0.35), tip=22.0), "out"),
        (0.7, dict(spot=(-1.2, 3.3, 0.2), tip=30.0)), (TOSS, dict(spot=(-1.65, 2.45, 0.65), tip=75.0), "in"),
        (1.0, dict(spot=(-1.2, 1.9, 0.7), tip=75.0)))

    def raged(u):
        v, h = without(u), at_helm(u)
        out = flying(rage(v), u, between_times(v, 0.26, 0.6, 0.04), 146)
        shake = between_times(v, 0.12, 0.28) * (h == 0) + 1.4 * between_times(v, 0.34, 0.5)
        more(out, "chest", z=1.6 * shake * np.sin(v * 230))
        more(out, "head", y=5 * shake * np.sin(v * 150))
        for part, change in lifted(h).items():
            # It stares ahead with its new face until the roar.
            more(out, part, *(degrees * (1 - rise(v, 0.26, 0.34)) for _, degrees in change["turn"]))
        wrench = between_times(h, HOLD, POP - 0.03, 0.05)
        more(out, "head", y=5 * wrench * np.sin(h * 75), z=6 * wrench * np.sin(h * 75 + 1))
        more(out, "chest", z=1.5 * wrench * np.sin(h * 75))
        return out

    helm, skull = b.model.node("helm"), b.model.node("head")

    def leaping(u, posed, place):
        v = without(u)
        air = between_times(v, 0.6, 0.75, 0.04)
        ahead = 0.55 * rise(v, 0.64, 0.75) * (1 - rise(v, 0.89, 0.98))
        for chain, share in zip(LEGS, (1.0, -0.4)):
            spot = b.at(chain[2]) + np.array([0.0, 0.9 * air + 0.16 * np.sin(np.pi * rise(v, 0.89, 0.98)) * (share > 0),
                                              ahead * share - 0.35 * air])
            b.hold(posed, chain, place(spot), place(b.pole(chain), True))

    held = wielding(leaping, lambda u: both_from(0.12, 0.86)(without(u)), -0.5)

    def tearing_off(u, posed, place):
        held(u, posed, place)
        h = at_helm(u)
        if h <= 0:
            return
        frame = b.glb.worlds(posed)[skull]
        off = carried_off(h)
        away = rise(h, POP, 0.62)
        on_head = frame[:3, 3] + frame[:3, :3] @ (horn - b.at("head"))
        spot = on_head + (off["spot"] - on_head) * away
        gripping(posed, right, spot, rise(h, 0.02, HOLD) * (1 - rise(h, 0.86, 1.0)))
        # The helmet goes where the fist really is, which may fall short of the spot.
        wrist = b.legs.at(posed, b.model.node(right[2]))
        fist = wrist + (spot - wrist) / max(np.linalg.norm(spot - wrist), 1e-6) * fist_long
        spot = spot + (fist - spot) * away
        shift, facing, grow = posed[helm]
        if h >= TOSS:
            posed[helm] = (shift, facing, grow * TUCKED)
        elif h > POP:
            # It hangs from the horn in its fist.
            tip = quat_mat(axis_quat("z", float(off["tip"]))) @ frame[:3, :3]
            at = spot - tip @ (horn - b.at("helm"))
            inverse = np.linalg.inv(frame)
            posed[helm] = (inverse[:3, :3] @ at + inverse[:3, 3], mat_quat(inverse[:3, :3] @ tip), grow)

    b.clip("co_tan", whole, raged, legs=tearing_off)


# What a fallen knight holds: (which arm, where from, the way it points, its back).
FALLEN_SWORD = (1, np.array([-0.93, 0.78, 0.18]), SABRE, SABRE_BACK)
FALLEN_SHIELD = (0, np.array([0.93, 0.78, 0.18]), np.array([1.0, 0, 0]), np.array([0.0, 1, 0]))


def fallen(b, shielded):
    """The standard-bearer's two dead: one that keeps its shield up and shoves with it, and one that
    swings a long sword. Both climb out of the ground."""
    stand = b.planted(*LEGS)
    loose = (None, None)
    front = ((0.12, 0.0, 1), (-1.0, 0.15, 0))
    guard = ((-0.2, -0.42, 0.78), front)
    down = (0.0, -1, 0)

    def armed(feet, sword=None, shield=None):
        arms = [sabre(b, *sword, held=FALLEN_SWORD)] if sword else []
        if shielded:
            arms.append(sabre(b, *(shield or ((0.0, *guard), (1.0, *guard))), held=FALLEN_SHIELD))

        def legs(u, posed, place):
            feet(u, posed, place)
            for arm in arms:
                arm(u, posed, place)
        return legs

    crouch = -0.16 if shielded else -0.08
    b.clip("idle", 2.4, lambda u: {
        "hips": turn(shift=(0, crouch + 0.025 * wave(u), 0)), "chest": turn(6 + 2 * wave(u, 1, -0.1), 3 * wave(u)),
        "head": turn(-2, 9 * wave(u, 1, 0.3), 3 * wave(u)), "upper_R": turn(3 * wave(u, 1, -0.2)),
        "upper_L": turn(z=3 * wave(u)), "tabard": turn(-8 + 3 * wave(u))}, True, legs=armed(stand))

    def stride(u):
        side, lead = wave(u), wave(u, 1, 0.25)
        return {"hips": turn(0, -6 * lead, 0, (0.04 * side, crouch - 0.06 + 0.06 * abs(side), 0)),
                "chest": turn(11, 9 * lead), "head": turn(-7, -4 * lead), "upper_L": turn(24 * lead, 0, 4),
                "fore_L": turn(-12), "upper_R": turn(-10 * lead - 4), "tabard": turn(-18 * abs(side) - 6)}

    b.clip("walk", 1.2, stride, True, legs=armed(b.walking(0.9, 0.24, 0.6)))

    if shielded:
        drawn = {"hips": pose(y=14, at=(0, -0.26, -0.16)), "chest": pose(x=6, y=22), "head": pose(y=-28), "tabard": pose(x=-14)}
        shoved = {"hips": pose(y=-12, at=(0, -0.3, 0.42)), "chest": pose(x=16, y=-22), "head": pose(x=-10, y=18),
                  "upper_R": pose(x=34, z=-20), "tabard": pose(x=-40)}
        b.clip("attack", 1.3, keys((0.0, {}), (0.34, drawn, "out"), (0.42, drawn), (0.5, shoved, "in"), (0.66, shoved), (1.0, {})),
               legs=armed(b.step(LEGS[0], 0.6, 0.16, (0.4, 0.5), (0.72, 0.94), [LEGS[1]]), None, (
                   (0.0, *guard), (0.34, (0.05, -0.42, 0.74), front), (0.42, (0.05, -0.42, 0.72), front),
                   (0.5, (-0.3, -0.3, 1.2), front, "in"), (0.66, (-0.3, -0.3, 1.18), front), (0.95, *guard), (1.0, *guard))))
    else:
        reared = {"hips": pose(x=-7, at=(0, 0.0, -0.1)), "chest": pose(x=-15, y=-8), "head": pose(x=10),
                  "upper_L": pose(x=-66, z=16), "fore_L": pose(x=-30)}
        hewn = {"hips": pose(x=10, at=(0, -0.34, 0.34)), "chest": pose(x=26, y=8), "head": pose(x=-24),
                "upper_L": pose(x=36, z=30), "tabard": pose(x=-50)}
        b.clip("attack", 1.5, keys((0.0, {}), (0.36, reared, "out"), (0.45, reared), (0.54, hewn, "in"), (0.72, hewn), (1.0, {})),
               legs=armed(b.step(LEGS[0], 0.6, 0.18, (0.4, 0.53), (0.76, 0.95), [LEGS[1]]), (
                   (0.0, *loose), (0.18, (-0.3, 0.1, 0.85), cut(down, -70)), (0.36, (0.1, 0.95, 0.1), cut(down, -140), "out"),
                   (0.45, (0.1, 0.95, 0.05), cut(down, -148)), (0.49, (0.14, 0.85, 0.55), cut(down, -85), "in"),
                   (0.52, (0.18, 0.15, 1.1), cut(down, -15), "linear"), (0.55, (0.2, -0.5, 1.0), cut(down, 30), "linear"),
                   (0.72, (0.2, -0.5, 1.0), cut(down, 29)), (0.95, *loose), (1.0, *loose))))

    # Up out of the ground, bowed over; the preview brings it up through the floor meanwhile.
    bowed = {"hips": pose(x=14, at=(0, -0.5, 0)), "chest": pose(x=38), "head": pose(x=34), "upper_L": pose(x=-20, z=14),
             "tabard": pose(x=-50)}
    b.clip("rise", 1.8, keys((0.0, bowed), (0.55, bowed), (0.78, {"chest": pose(x=-12), "head": pose(x=-20)}), (1.0, {})),
           legs=armed(stand, None, ((0.0, *loose), (0.7, *loose), (1.0, *guard)) if shielded else None))
    b.clip("hit", 0.6, struck(keys(
        (0.0, {}), (0.12, {"hips": pose(at=(0, -0.08, -0.18)), "chest": pose(x=-16, y=14), "head": pose(x=-18, y=-12),
                           "upper_L": pose(z=22)}, "out"),
        (0.45, {"chest": pose(x=8), "hips": pose(at=(0, -0.14, -0.08))}), (1.0, {})), "chest", "head"), legs=stand)
    knelt = {"chest": pose(x=20), "head": pose(x=26), **both_sides("thigh", -24), **both_sides("shin", 96),
             "tabard": pose(x=-22)}
    felled = {"hips": pose(x=72), "chest": pose(x=12), "head": pose(x=-30), **both_sides("thigh", -80, 0, 6),
              **both_sides("shin", 94), "upper_R": pose(x=-120, z=-34), "upper_L": pose(x=-100, z=40), "tabard": pose(x=14)}
    b.clip("death", 1.7, keys((0.0, {}), (0.16, {"chest": pose(x=-16, y=-12), "head": pose(x=-18)}, "out"),
                              (0.48, knelt, "in"), (0.58, knelt), (0.88, felled, "in"), (1.0, felled)), ground=True)


CLIPS = {"vac_lua": vac_lua, "xich_kiem": xich_kiem, "thiet_quyen": thiet_quyen, "tan_ky": tan_ky,
         "hon_khien": lambda b: fallen(b, True), "hon_kiem": lambda b: fallen(b, False), "hoa_son": hoa_son}
## The signature moves, for the preview's demonstrations.
MOVES = {"vac_lua": vac_lua_moves, "xich_kiem": xich_kiem_moves, "thiet_quyen": thiet_quyen_moves, "hoa_son": hoa_son_moves}


def animate(name, glb, rig):
    """Gives a bound boss its clips, and stands it over the model's origin."""
    body = Body(glb)
    CLIPS[name](body)
    if name in MOVES:
        MOVES[name](body)
    import boss_breaks  # here, as it takes its helpers from this file
    if name in boss_breaks.BREAKS:
        boss_breaks.BREAKS[name](body)
    body.model.build(centre=rig.centre)
    if body.short > 0.02:
        print("  a placed limb falls %.2f short" % body.short)
    return body.model.glb

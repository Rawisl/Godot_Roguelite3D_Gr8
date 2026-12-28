"""Adds boss clips to the Inferno's spare models. Works on the finished .glb files in the project, so
neither the downloaded originals nor ffmpeg are needed. The slag brute keeps its clips and gains more;
the rock dragon gets a new skeleton and a whole new set.

Needs numpy. Run from anywhere:
    python tools/art/build_inferno_bosses.py contents/assets/characters/inferno_bosses [slag_brute] [rock_dragon]
"""
import os
import sys

import numpy as np

from build_inferno_monsters import EASES, OUT, Legs, Model, between, loose_parts, rig, rise, smooth, wave
from glb_tools import Glb, axis_quat, mat_quat, quat_mat, quat_mul


def unwrap(glb):
    """Takes off the Fit and Motion nodes of an earlier build, which build() puts back. Returns the turn
    from metres of the finished model to the units its bones are in."""
    nodes = glb.g["nodes"]
    fit, motion = len(nodes) - 2, len(nodes) - 1
    assert nodes[fit]["name"] == "Fit" and nodes[motion]["name"] == "Motion"
    scale, at = nodes[fit]["scale"][0], np.array(nodes[fit]["translation"])
    glb.g["scenes"], glb.g["scene"] = [{"nodes": nodes[fit]["children"]}], 0
    del nodes[fit:]
    for a in glb.g["animations"]:
        a["channels"] = [c for c in a["channels"] if c["target"]["node"] < fit]
    return lambda point: (np.asarray(point, float) - at) / scale


def track(*frames):
    """Keyframes of named numbers and vectors: (seconds, {name: value}[, ease into it]). A name a
    frame leaves out holds its last value. Eases come to a stop at the frame; "flow" runs on through it
    into the next, for one long move with several frames in it."""
    full, last = [], {}
    for frame in frames:
        last = {**last, **{k: np.array(v, float) for k, v in frame[1].items()}}
        full.append((frame[0], last, frame[2] if len(frame) > 2 else "smooth"))

    def speed(i, k):
        """How fast k passes through frame i: not at all where it turns round or the flow ends."""
        if i == 0 or i == len(full) - 1 or full[i + 1][2] != "flow":
            return 0.0 * full[i][1][k]
        before = (full[i][1][k] - full[i - 1][1][k]) / (full[i][0] - full[i - 1][0])
        after = (full[i + 1][1][k] - full[i][1][k]) / (full[i + 1][0] - full[i][0])
        both = np.abs(before) + np.abs(after)
        return np.where(before * after > 0, 2 * before * after / np.where(both > 0, before + after, 1), 0.0)

    def at(t):
        for i, ((t0, a, _), (t1, b, ease)) in enumerate(zip(full, full[1:])):
            if t <= t1:
                f = np.clip((t - t0) / (t1 - t0), 0.0, 1.0)
                if ease == "flow":
                    return {k: a[k] + (b[k] - a[k]) * f * f * (3 - 2 * f)
                            + (t1 - t0) * f * (1 - f) * (speed(i, k) * (1 - f) - speed(i + 1, k) * f) for k in b}
                f = EASES[ease](f)
                return {k: a[k] + (b[k] - a[k]) * f for k in b}
        return full[-1][1]
    return at


# From the ankle to the tip of the foot, in metres.
BALL = np.array([0.0, -0.34, 0.62])


UPPER_TWIST, ELBOW_TWIST = 0.4, 0.3
TWIST_FROM = -90.0


class Brute:
    """Poses the slag brute from its hips, back, hands and feet, in metres of the finished model."""

    def __init__(self, model, place):
        self.place = place
        self.legs = Legs(model.glb)
        n = model.node
        self.hips = n("Bip001 Pelvis")
        self.back = [n("Bip001 Spine_"), n("Bip001 Spine1"), n("Bip001 Spine2")]
        self.head = n("Bip001 Neck")
        self.arms = {s: [n("Bip001 %s %s" % (s, part)) for part in ("UpperArm", "Forearm", "Hand")] for s in "LR"}
        self.collar = n("Bip001 R Clavicle")
        self.talons = [(n("Talon%d" % i), n("TalonTip%d" % i)) for i in range(TALONS)]
        self.feet = {s: [n("Bip001 %s %s" % (s, part)) for part in ("Thigh", "Calf", "Foot")] for s in "LR"}
        self.rags = [(n("Bip001 Xtra01_"), n("Bip001 Xtra01Nub")), (n("Bip001 Xtra02_"), n("Bip001 Xtra02Nub"))]
        rest = model.clips["idle"][1](0.0)
        worlds = model.glb.worlds(rest)
        # The hammer arm as it hangs: its hinge is square to both bones there, and stays so in every pose.
        upper, fore, hand = [worlds[i] for i in self.arms["R"]]
        along, below = fore[:3, 3] - upper[:3, 3], hand[:3, 3] - fore[:3, 3]
        self.hang = {i: (self.facing(w).copy(), self.frame(way, np.cross(along, below)))
                     for i, w, way in ((self.arms["R"][0], upper, along), (self.arms["R"][1], fore, below))}
        self.sole = {s: self.facing(worlds[self.feet[s][2]]) for s in "LR"}

    @staticmethod
    def facing(world):
        return mat_quat(world[:3, :3] / np.linalg.norm(world[:3, :3], axis=0))

    @staticmethod
    def frame(way, hinge):
        """Axes along a bone and along its hinge."""
        x = way / np.linalg.norm(way)
        z = hinge - x * (hinge @ x)
        z = z / np.linalg.norm(z)
        return np.stack([x, np.cross(z, x), z], 1)

    def swing(self, pose, goal, hinge):
        """Brings the hammer hand to goal. The elbow folds about hinge, and both bones turn with it, so
        the arm bends like an arm and its skin does not wring."""
        upper, fore, hand = self.arms["R"]
        here = self.legs.at(pose, upper)
        a = np.linalg.norm(self.legs.at(pose, fore) - here)
        b = np.linalg.norm(self.legs.at(pose, hand) - self.legs.at(pose, fore))
        to = goal - here
        away = np.clip(np.linalg.norm(to), abs(a - b) + 1e-3, (a + b) * 0.995)
        along = to / np.linalg.norm(to)
        elbow = np.cross(along, hinge)
        elbow = elbow / np.linalg.norm(elbow)
        cos = np.clip((a * a + away * away - b * b) / (2 * a * away), -1, 1)
        first = along * cos + elbow * np.sqrt(1 - cos * cos)
        second = along * away - first * a
        fold = np.cross(first, second)
        # The rock of its hump is one piece with the upper arm, so that takes only UPPER_TWIST of the turn about
        # its own length. The turn is measured one way round, from TWIST_FROM, as the short way flips over
        # when it passes half a circle.
        self.legs.aim(pose, upper, fore, first)
        left = quat_mul(self.square(upper, first, fold), self.now(pose, upper) * np.array([-1, -1, -1, 1]))
        axis = first / np.linalg.norm(first)
        angle = (np.degrees(2 * np.arctan2(left[:3] @ axis, left[3])) - TWIST_FROM) % 360 + TWIST_FROM
        self.legs.turn(pose, upper, self.about(axis, angle * UPPER_TWIST))
        # The forearm sits square to the elbow, but for ELBOW_TWIST of what the upper arm did not take.
        want = quat_mul(self.about(second / np.linalg.norm(second), -angle * (1 - UPPER_TWIST) * ELBOW_TWIST),
                        self.square(fore, second, fold))
        self.legs.turn(pose, fore, quat_mul(want, self.now(pose, fore) * np.array([-1, -1, -1, 1])))

    def now(self, pose, bone):
        return self.facing(self.legs.glb.worlds(pose)[bone])

    def square(self, bone, way, fold):
        """How the bone faces when it runs along way and its hinge along fold."""
        was, axes = self.hang[bone]
        return quat_mul(mat_quat(self.frame(way, fold) @ axes.T), was)

    @staticmethod
    def about(axis, degrees):
        half = np.radians(degrees) / 2
        return np.append(axis * np.sin(half), np.cos(half))

    def turn(self, pose, node, degrees):
        for axis, angle in zip("yxz", (degrees[1], degrees[0], degrees[2])):
            if abs(angle) > 1e-6:
                self.legs.turn(pose, node, axis_quat(axis, angle))

    def apply(self, pose, k):
        """k: hips (shift), hips_turn, back, head (degrees about x, y, z), hand_R, hand_L (where the hands
        go), collar (the hammer shoulder, degrees), blend_R, blend_L (0 leaves the arm as it was), hinge (the
        axis the hammer elbow folds about), pole_L (where the other elbow points),
        foot_R, foot_L (ankles of a flat foot), heel_R, heel_L (degrees the foot is tipped onto its toes),
        claw (how far the talons are out of the fist, 0 to 1, and how many degrees they spread and curl)."""
        place = self.place
        t, q, s = pose[self.hips]
        worlds = self.legs.glb.worlds(pose)
        frame = worlds[self.legs.parents[self.hips]]
        here = worlds[self.hips][:3, 3]
        shift = place(k["hips"]) - place(np.zeros(3))
        pose[self.hips] = (t + np.linalg.inv(frame[:3, :3]) @ shift, q, s)
        assert np.allclose(self.legs.at(pose, self.hips) - here, shift, atol=1e-3)
        self.turn(pose, self.hips, k["hips_turn"])
        for bone in self.back:
            self.turn(pose, bone, k["back"] / 3.0)
        self.turn(pose, self.head, k["head"])
        self.turn(pose, self.collar, k["collar"])
        for side, sign in (("L", 1.0), ("R", -1.0)):
            thigh, calf, foot = self.feet[side]
            # Tipped about the tip of the foot, which stays on the ground.
            tip = quat_mat(axis_quat("x", float(k["heel_" + side])))
            ankle = k["foot_" + side] + BALL - tip @ BALL
            self.legs.reach(pose, thigh, calf, foot, place(ankle), np.array([0.25 * sign, 0.0, 1.0]))
            now = self.facing(self.legs.glb.worlds(pose)[foot])
            want = quat_mul(axis_quat("x", float(k["heel_" + side])), self.sole[side])
            self.legs.turn(pose, foot, quat_mul(want, now * np.array([-1, -1, -1, 1])))
            if k["blend_" + side] > 0.001:
                upper, fore, hand = self.arms[side]
                before = self.legs.at(pose, hand)
                goal = before + (place(k["hand_" + side]) - before) * k["blend_" + side]
                if side == "R":
                    self.swing(pose, goal, k["hinge"])
                else:
                    self.legs.reach(pose, upper, fore, hand, goal, k["pole_L"])
        out, spread, curl = k["claw"]
        for base, tip in self.talons:
            for node, degrees in ((base, -spread), (tip, curl)):
                t, q, s = pose[node]
                pose[node] = (t, quat_mul(q, axis_quat("z", float(degrees))), s)
            t, q, s = pose[base]
            pose[base] = (t, q, s * max(out, 0.001) / TUCKED)
        # The rags on its shoulder hang down whichever way the arm goes.
        for rag, tip in self.rags:
            way = self.legs.at(pose, tip) - self.legs.at(pose, rag)
            way = way / np.linalg.norm(way) + np.array([0.0, -2.5, 0.0]) * k["blend_R"]
            self.legs.aim(pose, rag, tip, way)


# The brute's right arm is the hammer. Both blows go the same way: the forearm turns up in front of it,
# then the shoulder and the whole arm lift it behind its head, and then it comes over the top and down.
STILL = dict(hips=(0, 0, 0), hips_turn=(0, 0, 0), back=(0, 0, 0), head=(0, 0, 0), blend_R=0, blend_L=0,
             hand_R=(-1.11, 1.32, -0.27), hand_L=(1.16, 1.45, 0.33), hinge=(0, 0, 1), collar=(0, 0, 0), pole_L=(1, 0, -0.4),
             foot_R=(-0.13, 0.34, 0.17), foot_L=(0.53, 0.34, -0.50), heel_R=0, heel_L=0,
             claw=(0, 0, 0))
# Where the elbow folds: out to the side with the fist in front, forward of the head with it raised, and high
# over the blow.
IN_FRONT, RAISED, OVER, DOWN = (-0.6, 0.8, 0.1), (-0.8, 0.1, -0.5), (-0.5, 0.8, 0.0), (0.1, 0.8, 0.6)

# The blow lands at SLAM_HIT seconds.
SLAM_TIME = 2.6
SLAM_HIT = 1.5


def ground_slam(brute):
    ahead = (0.62, 0.34, 0.55)
    at = track(
        (0.0, STILL),
        # Sinks, and turns the forearm up in front of it.
        (0.48, dict(hips=(-0.05, -0.24, -0.06), hips_turn=(4, -8, 0), back=(12, -16, 0), head=(-8, 14, 0),
                    blend_R=1, blend_L=1, hand_R=(-0.95, 2.0, 0.95), hand_L=(1.15, 1.6, 0.9), hinge=IN_FRONT)),
        # The shoulder and the arm lift it over and behind the head, the front foot coming off the ground.
        (0.8, dict(foot_L=(0.6, 0.58, 0.0), hand_R=(-0.95, 3.15, 0.55), collar=(0, 0, -14), back=(-6, -14, 0))),
        (1.08, dict(hips=(0.0, 0.02, -0.04), hips_turn=(-5, -8, 0), back=(-22, -12, 0), head=(12, 12, 0),
                    hand_R=(-0.68, 4.1, -0.7), hinge=RAISED, hand_L=(1.3, 2.2, 1.0), collar=(0, 0, -34),
                    foot_L=(0.62, 0.64, 0.35), heel_R=12), "out"),
        (1.3, dict(hips=(0.0, 0.05, -0.08), back=(-28, -14, 0), hand_R=(-0.66, 4.05, -0.92), foot_L=(0.62, 0.6, 0.42)), "linear"),
        # Down, all of it at once.
        (1.41, dict(hips=(0.05, -0.12, 0.30), hips_turn=(8, 4, 0), back=(14, 4, 0), head=(-6, 0, 0), collar=(0, 0, -14),
                    hand_R=(-0.45, 3.5, 1.55), hinge=OVER, hand_L=(1.5, 1.7, 0.3), foot_L=ahead, heel_L=0, heel_R=22), "in"),
        (SLAM_HIT, dict(hips=(0.08, -0.52, 0.55), hips_turn=(16, 10, 0), back=(44, 12, 0), head=(-34, -8, 0),
                        hand_R=(-0.2, 0.42, 1.95), hinge=DOWN, hand_L=(1.65, 1.75, -0.65), collar=(0, 0, 0), heel_R=30), "linear"),
        # The ground gives it back a little, then it leans on the hammer.
        (1.58, dict(hips=(0.08, -0.58, 0.55), back=(48, 12, 0), hand_L=(1.7, 2.0, -0.7)), "out"),
        (1.72, dict(hips=(0.08, -0.48, 0.52), back=(42, 11, 0), hand_L=(1.55, 1.5, -0.45))),
        (1.95, dict(hips=(0.08, -0.52, 0.52), back=(45, 11, 0), head=(-26, -4, 0), hand_L=(1.5, 1.35, -0.2))),
        # Drags it free and steps back to where it stood.
        (2.22, dict(hips=(0.0, -0.22, 0.18), hips_turn=(6, -4, 0), back=(18, -10, 0), head=(-10, 6, 0),
                    hand_R=(-1.05, 1.35, 0.75), hand_L=(1.35, 1.4, 0.2), hinge=(0, 0.5, 0.8), foot_L=(0.58, 0.55, 0.05), heel_R=8)),
        (SLAM_TIME, STILL),
    )
    return lambda u, pose, place: brute.apply(pose, at(u * SLAM_TIME))


# The same blow after its armour breaks: held up far longer while the arm heats, then it stamps a foot
# down and drops all of its weight behind the hammer. The arm starts to glow at CHARGE_FROM and is hottest at CHARGE_FULL.
CHARGED_TIME = 4.5
CHARGED_HIT = 2.92
CHARGE_FROM = 0.6
CHARGE_FULL = 2.4


def charged_slam(brute):
    wide_r, wide_l = (-0.38, 0.34, 0.12), (0.85, 0.34, 0.12)
    stamp = (0.82, 0.34, 0.45)
    at = track(
        (0.0, STILL),
        # Plants its feet wide and turns the forearm up in front of it, looking at the fist.
        (0.3, dict(foot_L=(0.75, 0.62, -0.15))),
        (0.65, dict(hips=(-0.03, -0.32, -0.05), hips_turn=(4, -6, 0), back=(16, -14, 0), head=(-4, 24, 0),
                    blend_R=1, blend_L=1, hand_R=(-0.95, 1.95, 0.95), hand_L=(1.2, 1.4, 0.75), hinge=IN_FRONT,
                    foot_L=wide_l)),
        (0.8, dict(hand_R=(-0.95, 2.02, 0.95))),
        # Shoulder and arm heave it up behind the head. It is heavy, so it comes slowly.
        (1.12, dict(hand_R=(-0.98, 3.05, 0.6), collar=(0, 0, -15), back=(-2, -12, 0), head=(0, 16, 0))),
        (1.45, dict(hips=(0.05, -0.14, -0.04), hips_turn=(-4, -5, 0), back=(-20, -8, 0), head=(6, 8, 0),
                    hand_R=(-0.7, 3.98, -0.65), hinge=RAISED, hand_L=(1.7, 1.45, 0.75), collar=(0, 0, -34))),
        # Holds it there and arches back as the heat builds.
        (2.4, dict(hips=(0.05, -0.22, -0.06), back=(-29, -10, 0), head=(-4, 8, 0), hand_R=(-0.68, 3.88, -0.9),
                   hand_L=(1.85, 1.9, 0.35))),
        # Rears back as far as it goes, the front foot coming up, and hangs there for a moment.
        (2.62, dict(hips=(-0.04, -0.12, -0.2), hips_turn=(-7, -8, 0), back=(-34, -14, 0), head=(8, 12, 0),
                    hand_R=(-0.7, 3.8, -1.12), hand_L=(1.6, 2.35, 0.75), foot_L=(0.82, 0.78, 0.3)), "out"),
        (2.74, dict(hips=(-0.04, -0.12, -0.22), back=(-36, -14, 0), hand_R=(-0.7, 3.74, -1.18), foot_L=(0.82, 0.8, 0.36)), "linear"),
        # The foot stamps down first, then hips, back and hammer all fall in behind it.
        (2.83, dict(hips=(0.05, -0.26, 0.2), hips_turn=(6, 2, 0), back=(2, 0, 0), head=(-6, 0, 0), collar=(0, 0, -20),
                    hand_R=(-0.45, 3.6, 1.2), hand_L=(1.75, 2.1, 0.1), foot_L=stamp, hinge=OVER), "in"),
        (CHARGED_HIT, dict(hips=(0.05, -0.68, 0.46), hips_turn=(18, 10, 0), back=(52, 12, 0), head=(-38, -8, 0),
                           hand_R=(-0.18, 0.4, 1.86), hinge=DOWN, hand_L=(1.8, 1.6, -0.85), collar=(0, 0, 0),
                           heel_R=18), "linear"),
        (3.0, dict(hips=(0.05, -0.74, 0.36), back=(54, 10, 0), hand_L=(1.85, 2.0, -0.85)), "out"),
        # Spent: it hangs on the hammer and heaves for breath.
        (3.2, dict(hips=(0.05, -0.62, 0.34), back=(47, 9, 0), head=(-20, -4, 0), hand_L=(1.6, 1.3, -0.4))),
        (3.45, dict(hips=(0.05, -0.69, 0.34), back=(52, 9, 0), head=(-10, -2, 0), hand_L=(1.5, 1.15, -0.1))),
        (3.7, dict(hips=(0.05, -0.62, 0.34), back=(47, 9, 0), head=(-18, -2, 0), hand_L=(1.5, 1.25, -0.1))),
        (4.08, dict(hips=(0.0, -0.22, 0.12), hips_turn=(6, -4, 0), back=(18, -10, 0), head=(-10, 6, 0),
                    hand_R=(-1.1, 1.35, 0.6), hand_L=(1.35, 1.4, 0.2), hinge=(0, 0.5, 0.8), heel_R=0, foot_R=(-0.25, 0.5, 0.15))),
        (4.28, dict(foot_R=STILL["foot_R"], foot_L=(0.65, 0.55, -0.2))),
        (CHARGED_TIME, STILL),
    )

    def move(u, pose, place):
        t = u * CHARGED_TIME
        k = dict(at(t))
        # The arm shakes harder the hotter it is.
        heat = np.clip((t - 1.2) / (CHARGE_FULL - 1.2), 0, 1) ** 2 * np.clip((2.74 - t) / 0.1, 0, 1)
        k["hand_R"] = k["hand_R"] + 0.045 * heat * np.array([np.sin(t * 61), 0.4 * np.sin(t * 47), np.sin(t * 53 + 1)])
        k["back"] = k["back"] + heat * np.array([1.6 * np.sin(t * 57), 0, 1.4 * np.sin(t * 49)])
        brute.apply(pose, k)
    return move


# It lunges and closes its talons at GRAB_HIT, burns what it holds from GRAB_BURN and lets go at GRAB_THROW.
# Whoever is caught cannot break free, and hangs GRIP metres past the hand bone, along the forearm.
GRAB_TIME = 4.3
GRAB_HIT = 1.06
GRAB_BURN = 1.95
GRAB_THROW = 3.22
GRIP = 0.8


# Up to GRAB_HIT the catch and the miss are the same, so the lunge does not give away which it will be.
LUNGE = (
    (0.0, STILL),
    # Winds up low, the arm drawn back, and the fist cracks open into talons.
    (0.34, dict(hips=(-0.05, -0.2, -0.12), hips_turn=(4, -14, 0), back=(14, -22, 0), head=(-10, 32, 0), blend_R=1,
                blend_L=1, hand_R=(-1.45, 1.55, -0.85), hand_L=(0.95, 1.9, 0.95), hinge=(0, 0.3, 0.9))),
    (0.4, dict(claw=(0.05, 0, 30))),
    (0.62, dict(claw=(1, 42, 28)), "out"),
    (0.8, dict(hips=(-0.05, -0.3, -0.2), hips_turn=(6, -18, 0), back=(18, -28, 0), head=(-14, 42, 0),
               hand_R=(-1.5, 1.65, -1.0), hand_L=(0.8, 1.95, 1.05), foot_L=(0.55, 0.42, -0.3))),
    # One long step, the whole side of the body thrown in behind the hand.
    (0.93, dict(foot_L=(0.6, 0.55, 0.75), hips=(0.0, -0.22, 0.5), hand_R=(-1.15, 1.75, 0.9), hinge=OVER,
                claw=(1, 50, 22)), "in"),
    (GRAB_HIT, dict(hips=(0.05, -0.42, 0.95), hips_turn=(12, 18, 0), back=(26, 26, 0), head=(-26, -34, 0),
                    hand_R=(-0.3, 1.35, 2.4), hand_L=(1.6, 1.7, -0.1), foot_L=(0.6, 0.34, 1.25), heel_R=34,
                    claw=(1, 46, 24)), "linear"),
)


def grab(brute):
    at = track(
        *LUNGE,
        (1.14, dict(claw=(1, 27, 58), hips=(0.05, -0.46, 1.0)), "out"),
        # Holds for a breath, then hauls the catch up in front of its face.
        (1.28, dict(hand_R=(-0.3, 1.38, 2.35))),
        (1.7, dict(hips=(0.05, -0.12, 0.6), hips_turn=(-2, 8, 0), back=(-10, 10, 0), head=(4, -14, 0), collar=(0, 0, -14),
                   hand_R=(-0.35, 2.95, 1.95), hand_L=(1.5, 1.5, 0.5), foot_L=(0.6, 0.34, 1.25), heel_R=12)),
        # The heat runs up the arm: it squeezes, and the catch goes up in flames.
        (1.88, dict(hand_R=(-0.35, 2.85, 1.8), back=(-6, 8, 0), claw=(1, 27, 58))),
        (GRAB_BURN + 0.05, dict(hand_R=(-0.35, 3.08, 2.0), back=(-16, 10, 0), hand_L=(1.75, 1.75, 0.3), claw=(1, 22, 64)), "out"),
        (2.75, dict(hips=(0.05, -0.08, 0.58), hand_R=(-0.35, 3.15, 1.95), back=(-19, 10, 0), head=(8, -12, 0))),
        # Swings it back over the shoulder and hurls it away.
        (3.02, dict(hips=(0.0, -0.18, 0.4), hips_turn=(-6, -12, 0), back=(-24, -18, 0), head=(6, 14, 0),
                    hand_R=(-0.95, 3.55, 0.35), hand_L=(1.3, 2.1, 1.3), hinge=RAISED, collar=(0, 0, -26))),
        (3.14, dict(hips=(0.05, -0.24, 0.8), hips_turn=(6, 4, 0), back=(4, 6, 0), head=(-4, -6, 0), hand_R=(-0.6, 3.5, 1.7),
                    hinge=OVER, collar=(0, 0, -12)), "in"),
        (GRAB_THROW, dict(hips=(0.05, -0.36, 1.0), hips_turn=(14, 18, 0), back=(26, 22, 0), head=(-26, -26, 0),
                          hand_R=(-0.25, 2.35, 2.5), hand_L=(1.65, 1.7, -0.3), collar=(0, 0, 0), heel_R=30,
                          claw=(1, 48, 20)), "linear"),
        (3.45, dict(hips=(0.05, -0.44, 0.98), back=(34, 26, 0), hand_R=(-0.05, 1.35, 2.1)), "out"),
        # Closes the fist again and steps back.
        (3.85, dict(hips=(0.0, -0.2, 0.4), hips_turn=(6, -2, 0), back=(16, -4, 0), head=(-10, 4, 0), hand_R=(-0.95, 1.4, 0.9),
                    hand_L=(1.35, 1.4, 0.2), hinge=(0, 0.5, 0.8), foot_L=(0.58, 0.55, 0.35), heel_R=6, claw=(0.7, 0, 45))),
        (4.05, dict(claw=(0, 0, 40), foot_L=(0.55, 0.42, -0.35))),
        (GRAB_TIME, STILL),
    )

    def move(u, pose, place):
        t = u * GRAB_TIME
        k = dict(at(t))
        # Both of them shake while it burns.
        burn = np.clip((t - GRAB_BURN) / 0.1, 0, 1) * np.clip((2.8 - t) / 0.2, 0, 1)
        k["hand_R"] = k["hand_R"] + 0.04 * burn * np.array([np.sin(t * 61), 0.6 * np.sin(t * 47), np.sin(t * 53 + 1)])
        brute.apply(pose, k)
    return move


# The same lunge closing on nothing: it pitches on over its own reach and goes down on the fist, all in one
# fall. It is open to blows from MISS_OPEN to MISS_CLOSE.
MISS_TIME = 4.7
MISS_OPEN = 1.4
MISS_CLOSE = 3.3


def grab_miss(brute):
    at = track(
        *LUNGE,
        # Nothing stops the arm, so it goes on down and forward and pulls the body after it.
        (1.38, dict(claw=(1, 6, 66), hips=(0.08, -0.4, 1.35), hips_turn=(20, 14, 0), back=(38, 18, 0), head=(-26, -14, 0),
                    hinge=DOWN, hand_R=(-0.15, 1.0, 2.95), hand_L=(1.65, 2.0, 0.0), foot_R=(-0.3, 0.52, 0.8), heel_R=24), "flow"),
        # The back foot comes through and it sinks over it, down onto the fist.
        (1.72, dict(hips=(0.08, -0.62, 1.62), hips_turn=(24, 8, 0), back=(52, 8, 0), head=(-20, -4, 0), foot_R=(-0.38, 0.34, 1.5),
                    heel_R=0, heel_L=24, hand_R=(-0.2, 0.82, 3.05), hand_L=(1.6, 1.6, 0.9)), "flow"),
        # Stays down, heaving for breath.
        (2.2, dict(hips=(0.08, -0.7, 1.64), back=(56, 6, 0), head=(-2, 0, 0), hand_R=(-0.2, 0.8, 3.03), hand_L=(1.35, 1.2, 1.5)), "flow"),
        (2.7, dict(hips=(0.08, -0.65, 1.62), back=(52, 6, 0), head=(-8, 0, 0))),
        (MISS_CLOSE, dict(hips=(0.08, -0.69, 1.62), back=(55, 6, 0), head=(-4, 0, 0))),
        # Pushes itself up and backs away to where it stood.
        (3.8, dict(hips=(0.05, -0.25, 1.0), hips_turn=(6, 0, 0), back=(18, 0, 0), head=(-10, 2, 0), hand_R=(-0.95, 1.35, 1.5),
                   hand_L=(1.35, 1.4, 1.0), hinge=(0, 0.5, 0.8), foot_R=(-0.28, 0.5, 0.95), heel_L=8, claw=(0.6, 0, 40)), "flow"),
        (4.08, dict(hips=(0.02, -0.14, 0.5), foot_R=STILL["foot_R"], heel_L=0, claw=(0, 0, 40)), "flow"),
        (4.34, dict(hips=(0, -0.05, 0.12), foot_L=(0.63, 0.55, 0.0)), "flow"),
        (MISS_TIME, STILL, "flow"),
    )
    return lambda u, pose, place: brute.apply(pose, at(u * MISS_TIME))


# Four talons of rock sit in a ring about the end of the hammer. They are kept inside it, TUCKED to nothing.
TALONS = 4
TUCKED = 0.001


def add_talons(glb, place):
    """Gives the hammer the talons it grabs with: two stiff pieces each, on bones of their own."""
    nodes = glb.g["nodes"]
    body = next(n for n in nodes if "mesh" in n and "skin" in n)
    skin = glb.g["skins"][body["skin"]]
    joints = skin["joints"]
    clip = next(i for i, a in enumerate(glb.g["animations"]) if a["name"].startswith("idle"))
    worlds = glb.worlds(glb.pose(glb.channels(clip), 0.0))
    find = lambda name: next(i for i, n in enumerate(nodes) if n.get("name", "").startswith(name))
    hand, fore = find("Bip001 R Hand"), find("Bip001 R Forearm")
    unit = np.linalg.norm(place((1, 0, 0)) - place((0, 0, 0)))
    down = worlds[hand][:3, 3] - worlds[fore][:3, 3]
    down = down / np.linalg.norm(down)
    ahead = np.cross(np.array([1.0, 0, 0]), down)
    ahead = ahead / np.linalg.norm(ahead)
    aside = np.cross(down, ahead)

    primitive = glb.g["meshes"][body["mesh"]]["primitives"][0]
    old = primitive["attributes"]
    picks = glb.acc(old["JOINTS_0"]).astype(int)
    weights = glb.floats(old["WEIGHTS_0"])
    arm = joints.index(fore)
    # The skin of the talons is cut from the largest facet of the forearm, short of its worn, pale end.
    faces = glb.acc(primitive["indices"]).reshape(-1, 3).astype(int)
    owned = (np.where(picks == arm, weights, 0).sum(1) > 0.9 * weights.sum(1))[faces].all(1)
    uv = glb.floats(old["TEXCOORD_0"])
    a, b, c = (uv[faces[:, i]] for i in range(3))
    area = np.abs((b - a)[:, 0] * (c - a)[:, 1] - (b - a)[:, 1] * (c - a)[:, 0]) * owned
    posed = glb.points(glb.pose(glb.channels(clip), 0.0))[0][2][faces].mean(1)
    area = area * ((posed - worlds[hand][:3, 3]) @ down < 0)
    patch = faces[area.argmax()]

    rng = np.random.default_rng(7)
    points, normals, bones, cloth = [], [], [], []

    def horn(joint, rings):
        """A tapering five-sided spike through (height, lean, radius) rings, in metres of its bone."""
        turn = np.arange(5) * 2 * np.pi / 5
        loops = [np.stack([lean + r * np.cos(turn), np.full(5, y), 1.15 * r * np.sin(turn)], 1)
                 + rng.uniform(-0.1, 0.1, (5, 3)) * r for y, lean, r in rings]
        middle = np.vstack(loops).mean(0)
        triangles = []
        for low, high in zip(loops, loops[1:]):
            for i in range(5):
                j = (i + 1) % 5
                triangles += [(low[i], low[j], high[j]), (low[i], high[j], high[i])]
        for loop in (loops[0], loops[-1]):
            triangles += [(loop.mean(0), loop[i], loop[(i + 1) % 5]) for i in range(5)]
        for t in triangles:
            t = np.array(t)
            n = np.cross(t[1] - t[0], t[2] - t[0])
            if n @ (t.mean(0) - [0, middle[1], 0] * np.array([1, 1, 1])) < 0 and abs(n[1]) < np.linalg.norm(n) * 0.9:
                t, n = t[::-1], -n
            points.extend(t)
            normals.extend([n / max(np.linalg.norm(n), 1e-9)] * 3)
            bones.extend([joint] * 3)
            cloth.extend(patch)

    def bone(name, parent, matrix):
        nodes.append({"name": name, "matrix": matrix.T.ravel().tolist()})
        t, q, s = glb.trs(len(nodes) - 1)
        nodes[-1] = {"name": name, "translation": t.tolist(), "rotation": q.tolist(), "scale": s.tolist()}
        nodes[parent].setdefault("children", []).append(len(nodes) - 1)
        joints.append(len(nodes) - 1)
        return len(nodes) - 1

    for i in range(TALONS):
        angle = np.radians(45 + 90 * i)
        away = aside * np.cos(angle) + ahead * np.sin(angle)
        world = np.eye(4)
        world[:3, :3] = np.stack([away, down, np.cross(away, down)], 1) * unit
        world[:3, 3] = worlds[hand][:3, 3] + (down * 0.16 + away * 0.2) * unit
        base = bone("Talon%d" % i, hand, np.linalg.inv(worlds[hand]) @ world)
        nodes[base]["scale"] = (np.array(nodes[base]["scale"]) * TUCKED).tolist()
        horn(len(joints) - 1, [(-0.05, 0, 0.12), (0.2, 0.03, 0.17), (0.5, 0.03, 0.15), (0.66, 0, 0.1)])
        joint = np.eye(4)
        joint[1, 3] = 0.6
        bone("TalonTip%d" % i, base, joint)
        horn(len(joints) - 1, [(-0.08, 0, 0.1), (0.1, 0.02, 0.135), (0.36, -0.03, 0.085), (0.62, -0.13, 0.012)])

    count = len(points)
    cloth = np.array(cloth)
    # Stored as large as the rest of the skin, so a shader that works on its positions treats them alike.
    new = {"POSITION": np.array(points) * unit, "NORMAL": np.array(normals), "JOINTS_0": np.c_[bones, np.zeros((count, 3))],
           "WEIGHTS_0": np.tile([1.0, 0, 0, 0], (count, 1))}
    # Tangents square to the normals, or Godot packs the two into nonsense.
    level = np.cross(new["NORMAL"], np.array([0.31, 0.17, 0.93]))
    new["TANGENT"] = np.c_[level / np.linalg.norm(level, axis=1, keepdims=True), np.ones(count)]
    for name, index in list(old.items()):
        have = glb.acc(index) if name == "JOINTS_0" else glb.floats(index)
        if name == "WEIGHTS_0":
            have = have / have.sum(1, keepdims=True)
        more = new.get(name, have[cloth])
        if name == "TEXCOORD_0":
            # Drawn in from the edges of the facet, where its molten seams run.
            more = have[patch].mean(0) + (more - have[patch].mean(0)) * 0.6
        old[name] = glb.add(np.vstack([have, more]), 5123 if name == "JOINTS_0" else 5126,
                            glb.g["accessors"][index]["type"], name == "POSITION")
    start = len(picks)
    primitive["indices"] = glb.add(np.r_[faces.ravel(), np.arange(start, start + count)], 5125, "SCALAR")
    binds = glb.floats(skin["inverseBindMatrices"])
    skin["inverseBindMatrices"] = glb.add(np.vstack([binds, np.tile(np.diag([1 / unit] * 3 + [1]).ravel(), (2 * TALONS, 1))]), 5126, "MAT4")


def mark_arm(glb, side):
    """Writes how far each point belongs to one arm, elbow to fist, into the second UVs, for the shader
    that heats it."""
    node = next(n for n in glb.g["nodes"] if "mesh" in n and "skin" in n)
    names = [glb.g["nodes"][j]["name"] for j in glb.g["skins"][node["skin"]]["joints"]]
    hot = {"UpperArm": 0.35, "Forearm": 0.85, "Hand": 1.0, "Finger": 1.0, "Talon": 1.0}
    share = np.array([next((v for part, v in hot.items() if name.startswith(part) or " %s %s" % (side, part) in name), 0.0)
                      for name in names])
    for primitive in glb.g["meshes"][node["mesh"]]["primitives"]:
        attributes = primitive["attributes"]
        weights = glb.floats(attributes["WEIGHTS_0"])
        amount = (share[glb.acc(attributes["JOINTS_0"]).astype(int)] * weights).sum(1) / weights.sum(1)
        attributes["TEXCOORD_1"] = glb.add(np.c_[amount, np.zeros(len(amount))], 5126, "VEC2")


def slag_brute():
    glb = Glb(os.path.join(OUT, "slag_brute.glb"))
    place = unwrap(glb)
    add_talons(glb, place)
    model = Model(glb)
    for name, clip, loop in (("idle", "idle-loop", True), ("walk", "walk-loop", True), ("attack", "attack", False),
                             ("death", "death", False)):
        base, seconds = model.own(clip)
        model.clip(name, seconds, base, loop=loop)
    stand = model.clips["idle"][1](0.0)
    model.clip("slam", SLAM_TIME, lambda u: stand, legs=ground_slam(Brute(model, place)))
    model.clip("slam_charged", CHARGED_TIME, lambda u: stand, legs=charged_slam(Brute(model, place)))
    model.clip("grab", GRAB_TIME, lambda u: stand, legs=grab(Brute(model, place)))
    model.clip("grab_miss", MISS_TIME, lambda u: stand, legs=grab_miss(Brute(model, place)))
    mark_arm(glb, "R")
    model.build(height=3.4)
    return model.glb


# ---------------------------------------------------------------- the dragon
# Lengths here are in the units of the dragon's own skin: a hundred of them make DRAGON_SIZE metres.
DRAGON_SIZE = 1.7
DRAGON_MIDDLE = np.array([-95.0, 0.0, 45.0])
DRAGON_BONES = {
    "body": (None, (-75, 50, 15)), "neck": ("body", (-95, 72, 90)), "nape": ("neck", (-100, 125, 98)),
    "head": ("nape", (-100, 150, 132)), "jaw": ("head", (-92, 127, 143)),
    "wing_L": ("body", (-78, 63, 66)), "wing_R": ("body", (-103, 63, 58)),
    "wingtip_L": ("wing_L", (-30, 175, 25)), "wingtip_R": ("wing_R", (-130, 175, 10)),
    "tail1": ("body", (-60, 25, -10)), "tail2": ("tail1", (0, 20, -70)),
    "tail3": ("tail2", (125, 12, -65)), "tail4": ("tail3", (205, 8, -10)),
    "fl1": ("body", (-58, 58, 96)), "fl2": ("fl1", (-40, 30, 88)), "fl3": ("fl2", (-45, 13, 124)),
    "fr1": ("body", (-130, 56, 84)), "fr2": ("fr1", (-160, 28, 60)), "fr3": ("fr2", (-190, 13, 84)),
    "hl1": ("body", (-45, 58, 36)), "hl2": ("hl1", (-38, 10, 58)), "hl3": ("hl2", (-12, 38, 18)),
    "hr1": ("body", (-108, 58, 2)), "hr2": ("hr1", (-122, 10, 24)), "hr3": ("hr2", (-92, 38, -50)),
}
DRAGON_TOES = {"fl": (-50, 3, 165), "fr": (-210, 3, 115), "hl": (-25, 3, 30), "hr": (-95, 4, -35)}


def along(points, line):
    """How far along a bent line each point lies, in stretches of it, by the nearest stretch."""
    line = np.array(line, float)
    best, out = np.full(len(points), 1e9), np.zeros(len(points))
    for i, (a, b) in enumerate(zip(line, line[1:])):
        t = np.clip((points - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        far = np.linalg.norm(points - (a + t[:, None] * (b - a)), axis=1)
        out = np.where(far < best, i + t, out)
        best = np.minimum(best, far)
    return out


def rig_dragon(glb):
    """Gives the dragon a new skeleton. The one it came with had no legs and no jaw, and took the front of its
    chest for its head. The tail keeps its old weights."""
    nodes = glb.g["nodes"]
    mesh = next(n for n in nodes if "mesh" in n)
    names = [nodes[j]["name"] for j in glb.g["skins"][mesh["skin"]]["joints"]]
    had = glb.g["meshes"][mesh["mesh"]]["primitives"][0]["attributes"]
    picks, amounts = glb.acc(had["JOINTS_0"]).astype(int), glb.floats(had["WEIGHTS_0"])
    amounts = amounts / amounts.sum(1, keepdims=True)
    tail = {t: ((picks == names.index(t)) * amounts).sum(1) for t in ("tail1", "tail2", "tail3", "tail4")}
    spot = {n: np.array(at, float) for n, (_, at) in DRAGON_BONES.items()}

    def limb(out, p, leg, mask):
        far = along(p, [spot[leg + "1"], spot[leg + "2"], spot[leg + "3"], DRAGON_TOES[leg]])
        low, high = smooth(0.8, 1.2, far), smooth(1.8, 2.15, far)
        out[leg + "1"], out[leg + "2"], out[leg + "3"] = mask * (1 - low), mask * low * (1 - high), mask * high

    def weigh(p, parts, name):
        x, y, z = p.T
        out, left = {}, np.ones(len(p))
        sizes = {label: int((parts == label).sum()) for label in np.unique(parts)}
        trunk = parts == max(sizes, key=sizes.get)
        for label in sizes:
            mask = (parts == label) * 1.0
            if mask @ trunk or p[parts == label, 2].min() > 130:
                continue
            side = "L" if x[parts == label].mean() > -75 else "R"
            if y[parts == label].max() > 200:
                bend = smooth(90, 170, np.linalg.norm(p - spot["wing_" + side], axis=1))
                out["wing_" + side], out["wingtip_" + side] = mask * (1 - bend), mask * bend
            else:
                leg = "h" + side.lower()
                limb(out, p, leg, mask)
                # The toes reach back under the knee, so only the skin tells one from the other.
                low = np.arange(len(p)).reshape(-1, 3)
                low = low[(y[low] < 14).all(1) & (parts[low[:, 0]] == label)]
                piece, inside = loose_parts(p, low), np.unique(low)
                sole = piece == piece[inside[np.linalg.norm(p[inside] - DRAGON_TOES[leg], axis=1).argmin()]]
                out[leg + "3"] = np.where(sole, 1.0, out[leg + "3"])
                for upper in (leg + "1", leg + "2"):
                    out[upper] = np.where(sole, 0.0, out[upper])
            left -= mask
        right = smooth(-118, -134, x) * (y < 82) * (z > 38) * trunk
        paw = (z > 118) & (y < 30) & (x > -76)
        near = np.where(paw, 1.0, np.where(y > 34, smooth(-70, -54, x), smooth(-60, -52, x)) * (z > 72) * (y < 92)) * trunk
        limb(out, p, "fr", right)
        limb(out, p, "fl", near)
        left -= right + near
        for t in tail:
            out[t] = tail[t] * left
        left = left * (1 - sum(tail.values()))
        fins = smooth(15, 20, np.abs(x + 101)) * (y > 122) * (z > 100)
        skull = np.maximum(smooth(126, 138, z) * (y > 98), fins)
        jaw = smooth(127, 121, y) * (z < 150 + (127 - y) * 0.65) * (z > 136) * (y > 95)
        out["jaw"], out["head"] = left * skull * jaw, left * skull * (1 - jaw)
        left = left * (1 - skull)
        neck, nape = smooth(62, 84, z) * smooth(62, 90, y), smooth(108, 140, y)
        out["nape"], out["neck"] = left * neck * nape, left * neck * (1 - nape)
        out["body"] = left * (1 - neck)
        return out

    glb.g["animations"] = []
    keep = mesh["mesh"]
    glb.g["nodes"], glb.g["scenes"], glb.g["scene"] = [{"name": "dragon", "mesh": keep}], [{"nodes": [0]}], 0
    glb.g.pop("skins", None)
    rig(glb, [(n, parent, at) for n, (parent, at) in DRAGON_BONES.items()], weigh)


def turned(x=0.0, y=0.0, z=0.0):
    """Pitch down, then roll, then yaw, in degrees about the model's axes."""
    return quat_mat(axis_quat("y", y)) @ quat_mat(axis_quat("z", z)) @ quat_mat(axis_quat("x", x))


# Names a frame of a dragon clip may set. body, go and the feet are (x, y, z) shifts; the other triples are turns
# (pitch down, yaw left, roll). wings is (spread, pitch forward, sweep back), for both, tips bends their outer
# halves the way spread does; jaw opens with positive degrees; tail is (yaw, pitch) of every joint; spin turns the
# whole dragon; loose is 1 when the feet hang from the body and 0 when they stay on the ground.
DRAGON_STAND = dict(body=(0, 10, 0), lean=(0, 0, 0), go=(0, 0, 0), spin=0.0, neck=(-6, 0, 0), nape=(-2, 0, 0), head=(-14, 0, 0),
                    jaw=-14.0, wings=(8, 0, 0), tips=0.0, tail=(0, 0), fl=(0, 0, 0), fr=(0, 0, 0), hl=(0, 0, 0), hr=(0, 0, 0),
                    paw_fl=0.0, paw_fr=0.0, loose=0.0)


class Dragon:
    def __init__(self, model):
        self.index = {node["name"]: i for i, node in enumerate(model.glb.g["nodes"]) if node.get("name") in DRAGON_BONES}
        self.spot = {n: np.array(at, float) for n, (_, at) in DRAGON_BONES.items()}

    def apply(self, pose, k):
        k = {**{n: np.asarray(v, float) for n, v in DRAGON_STAND.items()}, **{n: np.asarray(v, float) for n, v in k.items()}}
        spot, turn, at = self.spot, {}, {}

        def put(name, own):
            parent = DRAGON_BONES[name][0]
            turn[name] = own @ turn[parent]
            at[name] = at[parent] + turn[parent] @ (spot[name] - spot[parent])

        # Any lower and its knees go through the floor.
        turn["body"], at["body"] = turned(*k["lean"]), spot["body"] + np.maximum(k["body"], [-1e9, -1.0, -1e9])
        for name in ("neck", "nape", "head"):
            put(name, turned(*k[name]))
        # The jaw swings about the head's own axis, whichever way the head is turned.
        put("jaw", np.eye(3))
        turn["jaw"] = turn["head"] @ turned(float(k["jaw"]))
        spread, pitch, sweep = k["wings"]
        for name, side in (("_L", 1), ("_R", -1)):
            put("wing" + name, np.eye(3))
            turn["wing" + name] = turn["body"] @ turned(pitch, side * sweep, -side * spread)
            put("wingtip" + name, np.eye(3))
            turn["wingtip" + name] = turn["wing" + name] @ turned(z=-side * float(k["tips"]))
        for name in ("tail1", "tail2", "tail3", "tail4"):
            put(name, np.eye(3))
            base = turn[DRAGON_BONES[name][0]]
            if name == "tail1":
                # On the ground the tail lies flat, however the body over it leans.
                flat = turned(y=float(k["lean"][1]))
                base = quat_mat(mix_quat(mat_quat(flat), mat_quat(base), float(k["loose"])))
            turn[name] = base @ turned(k["tail"][1], k["tail"][0])
        for leg in ("fl", "fr", "hl", "hr"):
            self.leg(leg, k, turn, at)
        spin = turned(y=float(k["spin"]))
        for name, node in self.index.items():
            parent = DRAGON_BONES[name][0]
            t, _, s = pose[node]
            local = turn[parent].T @ turn[name] if parent else spin @ turn[name]
            if not parent:
                t = DRAGON_MIDDLE + spin @ (at[name] - DRAGON_MIDDLE) + k["go"]
            pose[node] = (t, mat_quat(local), s)

    def leg(self, leg, k, turn, at):
        """Two bones bent so the wrist or hock comes to its place, the joint between them out the way it was."""
        spot, (a, b, c) = self.spot, (leg + "1", leg + "2", leg + "3")
        body, loose = turn["body"], float(k["loose"])
        at[a] = at["body"] + body @ (spot[a] - spot["body"])
        hung = at["body"] + body @ (spot[c] + k[leg] - spot["body"])
        target = (spot[c] + k[leg]) * (1 - loose) + hung * loose
        upper, lower = np.linalg.norm(spot[b] - spot[a]), np.linalg.norm(spot[c] - spot[b])
        to = target - at[a]
        far = np.clip(np.linalg.norm(to), abs(upper - lower) * 1.05, (upper + lower) * 0.995)
        way = to / np.linalg.norm(to)
        rest = (spot[c] - spot[a]) / np.linalg.norm(spot[c] - spot[a])
        out = body @ ((spot[b] - spot[a]) - rest * ((spot[b] - spot[a]) @ rest))
        out = out - way * (out @ way)
        out = out / np.linalg.norm(out)
        cos = np.clip((upper * upper + far * far - lower * lower) / (2 * upper * far), -1, 1)
        at[b] = at[a] + upper * (way * cos + out * np.sqrt(1 - cos * cos))
        at[c] = at[a] + way * far
        for bone, end in ((a, b), (b, c)):
            turn[bone] = quat_mat(between(body @ (spot[end] - spot[bone]), at[end] - at[bone])) @ body
        flat = turned(float(k.get("paw_" + leg, 0.0)))
        turn[c] = quat_mat(mix_quat(mat_quat(flat), mat_quat(body @ turned(35) @ flat), loose))


def mix_quat(a, b, f):
    b = b if a @ b >= 0 else -b
    q = a + (b - a) * f
    return q / np.linalg.norm(q)


def after(at, **late):
    """The same track with some names read a little late, so tail and wing tips trail what drives them."""
    def read(t):
        now = dict(at(t))
        for name, seconds in late.items():
            now[name] = at(max(t - seconds, 0.0))[name]
        return now
    return read


def dragon_idle(u):
    a, b = wave(u), wave(u, 1, -0.2)
    return dict(body=(0, 10 + 2.5 * a, 0), neck=(-6 + 3 * b, 3 * wave(u, 1, 0.3), 0), nape=(-2 + 2 * a, 0, 0),
                head=(-14 - 3 * b, 7 * wave(u, 1, 0.45), 0), jaw=-13 + 4 * max(a, 0), wings=(9 + 5 * b, 0, 0), tips=5 * wave(u, 1, -0.35),
                tail=(4.5 * wave(u, 1, -0.15), 0))


STEP = 34.0
DRAGON_WALK = 1.5


def dragon_walk(u):
    out = dict(body=(3 * wave(u), 11 + 3.5 * abs(wave(u, 1, 0.1)), 0), lean=(2, 4 * wave(u, 1, 0.1), 3 * wave(u)),
               neck=(2 + 4 * wave(u, 2), -5 * wave(u, 1, 0.1), 0), head=(-16 - 3 * wave(u, 2, 0.1), 0, 0), wings=(12 + 6 * wave(u, 2, 0.2), 0, 0),
               tips=7 * wave(u, 2), tail=(7 * wave(u, 1, -0.2), 0))
    for leg, start in (("fl", 0.0), ("hr", 0.08), ("fr", 0.5), ("hl", 0.58)):
        t = (u + start) % 1.0
        if t < 0.58:
            out[leg] = (0, 0, STEP * (1 - 2 * t / 0.58))
        else:
            f = (t - 0.58) / 0.42
            out[leg] = (0, 20 * np.sin(np.pi * f), STEP * (2 * f * f * (3 - 2 * f) - 1))
            if leg[0] == "f":
                out["paw_" + leg] = 28 * np.sin(np.pi * f)
    return out


BITE_TIME, BITE_HIT = 1.6, 0.74
CLAW_TIME, CLAW_HIT = 1.8, 0.86
TAIL_TIME, TAIL_FROM, TAIL_TO = 2.3, 0.7, 1.35
BREATH_TIME, BREATH_FROM, BREATH_TO = 4.6, 1.5, 3.5
COCOON_TIME, COCOON_SHUT, COCOON_HIT = 4.8, 0.8, 2.72
DIVE_TIME, DIVE_UP, DIVE_HIT = 5.4, 0.62, 3.2


def dragon_clips():
    """{name: (seconds, pose at t)} for every clip that is not a loop."""
    stand = DRAGON_STAND
    bite = track(
        (0.0, stand),
        # Draws its head back over its shoulders like a snake.
        (0.48, dict(body=(0, 14, -26), lean=(-7, 0, 0), neck=(-30, 0, 0), nape=(-14, 0, 0), head=(26, 0, 0), jaw=2, wings=(22, -8, 0), tail=(-4, 0))),
        (0.6, dict(body=(0, 15, -30), neck=(-34, 0, 0), jaw=26)),
        (BITE_HIT, dict(body=(0, 4, 34), lean=(7, 0, 0), neck=(44, 0, 0), nape=(10, 0, 0), head=(-52, 0, 0), jaw=30, wings=(-4, -14, 0), fr=(0, 0, 20)), "in"),
        (0.8, dict(body=(0, 3, 38), neck=(48, 0, 0), jaw=-20), "linear"),
        # Worries at what it caught.
        (0.94, dict(head=(-46, 16, 10))), (1.06, dict(head=(-46, -12, -8))),
        (BITE_TIME, stand))
    claw = track(
        (0.0, stand),
        (0.5, dict(body=(8, 15, -14), lean=(-8, -20, -9), neck=(-4, 16, 0), head=(-14, 8, 0), fr=(-14, 74, 2), paw_fr=-50, wings=(24, -6, 0), tail=(7, 0))),
        (0.7, dict(body=(8, 17, -18), lean=(-9, -24, -11), fr=(-16, 84, -4), paw_fr=-62)),
        # Down and across, the whole shoulder behind it.
        (CLAW_HIT, dict(body=(2, 5, 34), lean=(7, 24, 8), neck=(8, -16, 0), jaw=16, fr=(52, 12, 74), paw_fr=20, wings=(2, -10, 0), tail=(-9, 0)), "in"),
        (0.98, dict(body=(0, 4, 36), lean=(8, 30, 9), fr=(92, 4, 62), paw_fr=8), "out"),
        (1.2, dict(jaw=-6)),
        (1.45, dict(body=(0, 11, 12), lean=(0, 8, 0), fr=(30, 22, 28), paw_fr=10, neck=(-6, 0, 0))),
        (CLAW_TIME, stand))
    tail = track(
        (0.0, stand),
        # Coils the other way, looking back over its shoulder at what it means to hit.
        (0.5, dict(body=(0, -2, 0), lean=(3, -14, 0), spin=-28, neck=(4, -26, 0), nape=(0, -14, 0), head=(-14, -16, 0), wings=(-6, 0, 10), tail=(-11, 0))),
        (TAIL_FROM, dict(body=(0, -4, 0), spin=-34, tail=(-13, 0))),
        (1.0, dict(body=(0, 9, 0), lean=(4, 12, -7), spin=165, neck=(8, 24, 0), nape=(0, 10, 0), wings=(42, 0, 0), tail=(13, 3)), "in"),
        (TAIL_TO, dict(spin=338, lean=(3, 8, -5), tail=(9, 3)), "linear"),
        (1.7, dict(body=(0, 3, 0), spin=366, lean=(3, 0, 3), neck=(2, -8, 0), nape=(0, 0, 0), wings=(16, 0, 0), tail=(-7, 0)), "out"),
        (TAIL_TIME, {**stand, "spin": 360}))
    breath = track(
        (0.0, stand),
        # Rears and fills its chest.
        (1.0, dict(body=(0, 24, -22), lean=(-17, 0, 0), neck=(-22, 0, 0), nape=(-16, 0, 0), head=(24, 0, 0), jaw=-18, wings=(34, -12, 0), tips=-8, fr=(4, 0, 6), fl=(-4, 0, 6), tail=(4, 0))),
        (1.36, dict(body=(0, 27, -26), lean=(-19, 0, 0), neck=(-27, 0, 0), jaw=-4, wings=(42, -16, 0))),
        (BREATH_FROM, dict(body=(0, 6, 16), lean=(3, 10, 0), neck=(20, 20, 0), nape=(8, 10, 0), head=(-44, 6, 0), jaw=27, wings=(14, 4, 0), tips=6), "in"),
        (1.8, dict(lean=(3, 12, 0), neck=(20, 24, 0), nape=(8, 14, 0))),
        # Sweeps the stream from one side to the other.
        (3.2, dict(lean=(3, -12, 0), neck=(20, -24, 0), nape=(8, -14, 0), head=(-44, -6, 0), wings=(20, 4, 0))),
        (BREATH_TO, dict(jaw=24)),
        (3.75, dict(body=(0, 4, 8), neck=(24, -14, 0), nape=(10, -6, 0), head=(-26, 0, 0), jaw=2, wings=(4, 0, 0))),
        (BREATH_TIME, stand))
    cocoon = track(
        (0.0, stand),
        # Folds up: head to its chest, wings shut over it.
        (0.3, dict(body=(0, 13, 0), wings=(26, -8, 0), neck=(-12, 0, 0))),
        (COCOON_SHUT, dict(body=(0, -5, -6), lean=(4, 0, 0), neck=(34, 0, 0), nape=(30, 0, 0), head=(18, 0, 0), jaw=-18, wings=(-4, 92, -8), tips=-6, tail=(12, 0))),
        (2.3, dict(body=(0, -7, -8), neck=(40, 0, 0), nape=(34, 0, 0), wings=(-6, 96, -11), tips=-10, tail=(15, 0))),
        (2.56, dict(body=(0, -9, -10), neck=(44, 0, 0), wings=(-7, 95, -13), tips=-12)),
        # Everything flies open at once.
        (COCOON_HIT, dict(body=(0, 30, 4), lean=(-17, 0, 0), neck=(-28, 0, 0), nape=(-18, 0, 0), head=(-6, 0, 0), jaw=34, wings=(46, -20, 0), tips=16, tail=(-5, 0)), "in"),
        (2.95, dict(body=(0, 32, 2), lean=(-19, 0, 0), wings=(54, -24, 0), tips=2), "out"),
        (3.4, dict(body=(0, 28, 0), neck=(-24, 0, 0), jaw=26, wings=(48, -20, 0))),
        (3.85, dict(body=(0, 0, 4), lean=(3, 0, 0), neck=(22, 0, 0), nape=(8, 0, 0), head=(-10, 0, 0), jaw=8, wings=(46, 6, 0), tips=14)),
        (4.2, dict(body=(0, 3, 3))),
        (COCOON_TIME, stand))
    down, up = (98, -4, 0), (4, -8, 0)
    dive = track(
        (0.0, stand),
        (0.5, dict(body=(0, -7, -4), lean=(4, 0, 0), neck=(10, 0, 0), wings=(-6, -8, 0), tips=-10)),
        (DIVE_UP, dict(body=(0, 24, 0), lean=(-12, 0, 0), wings=(20, -8, 0), neck=(-12, 0, 0)), "in"),
        (0.86, dict(go=(0, 70, -12), wings=down, tips=-18, loose=1, lean=(-16, 0, 0), tail=(0, 5)), "linear"),
        (1.2, dict(go=(0, 135, -40), wings=up, tips=20), "flow"),
        (1.5, dict(go=(0, 185, -75), wings=down, tips=-18, lean=(-20, 0, 0), neck=(4, 0, 0), head=(4, 0, 0)), "flow"),
        (1.86, dict(go=(0, 208, -100), wings=up, tips=20), "flow"),
        (2.16, dict(go=(0, 224, -110), wings=down, tips=-18, tail=(0, 7)), "flow"),
        # Hangs at the top with its wings up, and drops.
        (2.6, dict(go=(0, 238, -118), wings=(6, -14, 0), tips=14, lean=(-26, 0, 0), neck=(-14, 0, 0), jaw=20, fl=(0, 20, 16), fr=(0, 20, 16))),
        (2.84, dict(go=(0, 232, -114), lean=(16, 0, 0), wings=(-6, -30, 0), tips=-6, neck=(6, 0, 0), head=(-30, 0, 0), tail=(0, 0))),
        (DIVE_HIT, dict(go=(0, 0, 0), body=(0, -6, 10), lean=(7, 0, 0), wings=(-10, -34, 0), loose=0, fl=(0, 0, 14), fr=(0, 0, 14), neck=(16, 0, 0), jaw=28), "in"),
        (3.36, dict(body=(0, -8, 12), wings=(64, 6, 0), tips=8, neck=(30, 0, 0), head=(-34, 0, 0), jaw=10), "out"),
        (3.8, dict(body=(0, -5, 10), wings=(60, 6, 0), tips=2, jaw=-6)),
        (4.4, dict(body=(0, 2, 6), neck=(16, 0, 0), wings=(48, 0, 0), tips=4)),
        (DIVE_TIME, stand))
    roar = track(
        (0.0, stand),
        (0.6, dict(body=(0, 2, -14), neck=(18, 0, 0), nape=(16, 0, 0), head=(14, 0, 0), jaw=-18, wings=(-6, 14, 0), tips=-14)),
        (0.95, dict(body=(0, 28, -4), lean=(-18, 0, 0), neck=(-24, 0, 0), nape=(-16, 0, 0), head=(-14, 0, 0), jaw=34, wings=(42, -18, 0), tips=10, tail=(3, 0)), "out"),
        (2.1, dict(body=(0, 31, -2), lean=(-20, 0, 0), wings=(48, -20, 0), jaw=38)),
        (2.9, stand))
    hit = track((0.0, stand), (0.1, dict(body=(0, 6, -16), lean=(-5, 0, 4), neck=(-22, 8, 0), head=(-10, 14, 10), jaw=14, wings=(26, -8, 0)), "out"), (0.45, stand))
    death = track(
        (0.0, stand),
        (0.5, dict(body=(0, 30, -8), lean=(-20, 0, 6), neck=(-30, 10, 0), nape=(-18, 0, 0), head=(-10, 12, 10), jaw=36, wings=(44, -16, 0), tips=8), "out"),
        (0.95, dict(body=(0, 24, -6), lean=(-14, 0, -4), neck=(-16, -14, 0), head=(-6, -12, -8), jaw=20, wings=(34, -8, 0))),
        # The legs go, then the neck comes down after them.
        (1.45, dict(body=(0, -8, 6), lean=(3, 0, 3), neck=(12, 0, 0), wings=(56, 4, 0), tips=8), "in"),
        (1.9, dict(neck=(74, 14, 0), nape=(-10, 8, 0), head=(-106, 6, 8), jaw=2, wings=(68, 6, 0), tips=2), "in"),
        (2.02, dict(neck=(70, 14, 0), jaw=12), "out"),
        (2.2, dict(neck=(74, 14, 0), jaw=8, wings=(70, 6, 0), tips=0), "in"),
        (3.0, dict(jaw=10, wings=(71, 6, 0))))
    tremble = lambda t, a, b, size: size * rise(t, a, b) * np.sin(t * 88)

    def shaking_cocoon(t):
        k = dict(after(cocoon, tail=0.08)(t))
        if t < 2.6:
            k["body"] = k["body"] + np.array([tremble(t, 0.9, 2.5, 2.2), 0, 0])
        return k

    def shaking_roar(t):
        k = dict(roar(t))
        amount = rise(t, 0.85, 1.0) * (1 - rise(t, 2.0, 2.3))
        k["head"] = k["head"] + amount * np.array([2 * np.sin(t * 60), 9 * np.sin(t * 7), 4 * np.sin(t * 47)])
        return k

    return {"bite": (BITE_TIME, after(bite, tail=0.1)), "claw": (CLAW_TIME, after(claw, tail=0.1)), "tail_spin": (TAIL_TIME, after(tail, tail=0.04)),
            "breath": (BREATH_TIME, after(breath, tips=0.06)), "cocoon": (COCOON_TIME, shaking_cocoon), "dive": (DIVE_TIME, after(dive, tail=0.12)),
            "roar": (2.9, shaking_roar), "hit": (0.45, hit), "death": (3.0, after(death, tail=0.1))}


def mark_dragon(glb):
    """Second UVs for the shader that heats it: x for its throat and chest, y for wings and tail."""
    node = next(n for n in glb.g["nodes"] if "mesh" in n)
    names = [glb.g["nodes"][j]["name"] for j in glb.g["skins"][node["skin"]]["joints"]]
    throat = {"neck": 0.9, "nape": 1.0, "head": 0.45, "jaw": 1.0}
    for primitive in glb.g["meshes"][node["mesh"]]["primitives"]:
        a = primitive["attributes"]
        picks, weights, p = glb.acc(a["JOINTS_0"]).astype(int), glb.floats(a["WEIGHTS_0"]), glb.floats(a["POSITION"])
        share = lambda f: (np.array([f(n) for n in names])[picks] * weights).sum(1)
        hot = share(lambda n: throat.get(n, 0.0)) + share(lambda n: float(n == "body")) * smooth(50, 110, p[:, 2])
        a["TEXCOORD_1"] = glb.add(np.c_[hot, share(lambda n: float(n[:4] in ("wing", "tail")))], 5126, "VEC2")


def rock_dragon():
    glb = Glb(os.path.join(OUT, "rock_dragon.glb"))
    unwrap(glb)
    rig_dragon(glb)
    model = Model(glb)
    dragon = Dragon(model)
    rest = model.base()
    loop = lambda move: lambda u, pose, place: dragon.apply(pose, move(u))
    model.clip("idle", 3.0, rest, loop=True, legs=loop(dragon_idle))
    model.clip("walk", DRAGON_WALK, rest, loop=True, legs=loop(dragon_walk))
    for name, (seconds, at) in dragon_clips().items():
        model.clip(name, seconds, rest, legs=loop(lambda u, at=at, seconds=seconds: at(u * seconds)))
    mark_dragon(glb)
    model.build(height=1.0)
    # It stands on its own middle, not on that of the box its tail and wings fill.
    fit = next(n for n in glb.g["nodes"] if n.get("name") == "Fit")
    size = DRAGON_SIZE / 100
    fit["scale"], fit["translation"] = [size] * 3, (-DRAGON_MIDDLE * size).tolist()
    for a in glb.g["animations"]:
        a["channels"] = [c for c in a["channels"] if glb.g["nodes"][c["target"]["node"]].get("name") != "Motion"]
    return glb


if __name__ == "__main__":
    folder = sys.argv[1]
    os.makedirs(folder, exist_ok=True)
    made = {"slag_brute": slag_brute, "rock_dragon": rock_dragon}
    for name in sys.argv[2:] or made:
        made[name]().save(os.path.join(folder, name + ".glb"))

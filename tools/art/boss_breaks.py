"""The clip each of the Inferno's walking bosses plays as its armour gives way ("break"), filmed by
the game's break stage. Each is one story with its cause in the picture, and its weight kept: the
feet and the fists that bear it are placed, and what strikes is answered by the body.

The times are seconds. BURST is when the armour goes, and matches break_burst_at() in the boss's
effect (levels/inferno/bosses/breaks/): the stage slows the clip over the half second before it and
snaps through the last seventh of a second, so the strain goes before that and the release inside it.
A clip runs well past what the stage shows, so nothing is ever held on a last frame.

    python tools/art/add_clips.py vac_lua hoa_son thiet_quyen xich_kiem tan_ky
"""
import numpy as np

from boss_anims import (LEGS, Standard, between_times, both_sides, cut, more, sabre, spots, turned_over)
from build_inferno_monsters import keys, pose, rise

BURST = {"vac_lua": 2.1, "hoa_son": 2.3, "thiet_quyen": 2.25, "xich_kiem": 2.2, "tan_ky": 2.5}


def timed_value(t, *frames):
    """A number through (seconds, value) frames, eased from each to the next."""
    for (start, a), (end, z) in zip(frames, frames[1:]):
        if t < end:
            return a + (z - a) * rise(t, start, end)
    return frames[-1][1]


def timed(long, *frames):
    """keys() with its frames in seconds."""
    return keys(*((f[0] / long,) + tuple(f[1:]) for f in frames))


def fist(b, long, side, rest, *frames):
    """spots() of one fist in seconds, its sideways spot measured from the body's middle and mirrored
    for the right one (side -1). It begins and ends where it rests."""
    middle = b.at("hips")[0]  # a fitted body need not stand on the model's own axis
    path = [(0.0, rest, 1.0)]
    for t, (x, y, z), flat, *ease in frames:
        path.append((t / long, (middle + side * x, y, z), flat, *ease))
    path.append((1.0, rest, 1.0))
    return spots(*path)


def shaking(path, long, start, end, amount, pace=62.0):
    """A path that trembles from start to end: a limb held against something stronger than it."""
    def at(u):
        spot, flat = path(u)
        t = u * long
        hold = between_times(t, start, end, 0.12) * amount
        return spot + hold * np.array([np.sin(t * pace), np.sin(t * pace * 1.31 + 1.7), np.sin(t * pace * 0.83)]), flat
    return at


def vac_lua(b):
    """The kiln overheats and cannot open its own door to let it out. Struck, it takes the grate by
    both its sides and hauls, three times, each harder: the door gives a little and is sucked shut
    again. The third haul tears it open; the fire throws its arms wide and drives it back a step, and
    it is left bent over, the door swinging to."""
    long, burst = 3.8, BURST["vac_lua"]
    grate = b.model.node("grate")
    bound = np.linalg.inv(b.worlds[grate])
    hinge = b.at("grate")
    low = b.carried_by("grate").min(0)
    wide = (b.carried_by("grate").max(0)[0] - low[0]) / 2
    # What the fist on each side takes hold of, on the door as it hangs: low on its side bar, which is
    # where a door hung from the top is opened.
    holds = {side: np.array([hinge[0] + side * (wide - 0.02), low[1] + 0.2, hinge[2] + 0.02, 1.0])
             for side in (1, -1)}

    def door(t):
        """How far the door stands open, in degrees. It hangs from the top of its arch: hauled and
        sucked shut, then torn open, and swinging to like the weight it is."""
        haul = timed_value(t, (0.55, 0.0), (0.8, 15.0), (1.0, 2.0), (1.25, 24.0), (1.45, 4.0), (1.92, 30.0),
                           (burst - 0.03, 34.0))
        since = t - burst
        if since <= 0:
            return haul + 5 * between_times(t, 1.4, burst + 0.02, 0.1) * abs(np.sin(t * 34))
        swing = haul + (118 - haul) * min(since / 0.14, 1.0)
        if since > 0.14:
            swing = 118 * np.exp(-(since - 0.14) / 0.95) * (0.62 + 0.38 * np.cos((since - 0.14) * 6.2))
        return swing * (1 - rise(t, long - 0.3, long))

    def free(side, rest):
        """The fist's own way while it has hold of nothing."""
        return fist(b, long, side, rest, (0.2, (1.5, 1.9, -0.1), 0.0, "out"), (0.55, (0.6, 1.2, 0.9), 0.0),
                    (burst, (0.8, 1.6, 1.1), 0.0), (burst + 0.2, (1.65, 2.65, -0.15), 0.0, "out"),
                    (2.55, (1.7, 1.95, -0.5), 0.0), (2.92, (0.95, 0.95, 0.95), 0.0, "in"),
                    (3.25, (1.15, 0.85, 0.65), 0.3))

    ways = {1: free(1, b.resting("L")), -1: free(-1, b.resting("R"))}

    def hands(u, posed, place, chain, side):
        t = u * long
        wrist, flat = ways[side](u)
        wrist = place(wrist)
        resting = place(b.pole(chain), True)
        held = rise(t, 0.3, 0.55) * (1 - rise(t, burst + 0.03, burst + 0.17))
        if held <= 0:
            return wrist, resting, flat
        # Elbows out, so the forearms come at the door from its two sides.
        out = place(np.array([side, -0.15, 0.1]), True)
        on = b.glb.worlds(posed)[grate] @ bound @ holds[side]
        grip = b.meet(posed, chain, on[:3], out)
        strain = 0.02 * between_times(t, 1.45, burst, 0.12)
        grip = grip + strain * np.array([np.sin(t * 62), np.sin(t * 81), np.sin(t * 52)])
        return wrist + (grip - wrist) * held, resting + (out - resting) * held, flat * (1 - held)

    brace = {"hips": pose(at=(0, -0.3, 0)), "spine": pose(x=12), "chest": pose(x=8), "head": pose(x=20)}

    def bellied(x, size):
        """The belly blown up to size; the chest takes the same back, so only the kiln swells and the
        arms keep their length."""
        return {"spine": pose(x=x, size=size), "chest": pose(x=x * 0.8, size=tuple(1.0 / v for v in size))}

    def swell(size, lean):
        return {"hips": pose(at=(0, -0.2, -lean)), "head": pose(x=-lean * 110), **bellied(-lean * 60, size)}

    squeeze = {"hips": pose(at=(0, -0.37, 0.02)), "spine": pose(x=11, size=(1.05, 0.99, 1.05)), "chest": pose(x=10),
               "head": pose(x=22)}
    strain = {"hips": pose(at=(0, -0.2, -0.14)), "head": pose(x=-30), **bellied(-10, (1.3, 1.14, 1.42))}
    move = timed(
        long, (0.0, {}),
        (0.2, {"hips": pose(x=-8, at=(0, -0.04, -0.2)), "spine": pose(x=-14), "chest": pose(x=-8),
               "head": pose(x=-28, y=12)}, "out"),
        (0.55, brace), (0.8, swell((1.14, 1.06, 1.2), 0.07), "out"), (1.0, squeeze, "in"),
        (1.25, swell((1.22, 1.1, 1.32), 0.11), "out"), (1.45, squeeze, "in"), (1.92, strain),
        (burst - 0.02, {**strain, "head": pose(x=-35)}),
        (burst + 0.14, {"hips": pose(x=-10, at=(0, -0.14, -0.42)), "head": pose(x=-38),
                        **bellied(-19, (1.1, 1.0, 1.06))}, "out"),
        (2.5, {"hips": pose(x=-6, at=(0, -0.32, -0.5)), "spine": pose(x=-10), "chest": pose(x=-8),
               "head": pose(x=-16)}),
        (2.95, {"hips": pose(at=(0, -0.36, -0.14)), "spine": pose(x=21, size=(0.92, 0.96, 0.9)), "chest": pose(x=15),
                "head": pose(x=30)}),
        (3.3, {"hips": pose(at=(0, -0.2, -0.06)), "spine": pose(x=10, size=(1.03, 1.02, 1.04)), "chest": pose(x=4),
               "head": pose(x=8)}),
        (long, {}))

    def overheating(u):
        out = move(u)
        t = u * long
        boil = between_times(t, 1.4, burst + 0.02, 0.1) * (0.4 + 0.6 * rise(t, 1.4, burst))
        jitter = boil * np.sin(t * 58)
        more(out, "spine", grow=(1 + 0.025 * jitter, 1 - 0.012 * jitter, 1 + 0.035 * jitter))
        more(out, "head", z=3.5 * jitter)
        more(out, "chest", x=1.6 * boil * np.sin(t * 43))
        out["grate"] = {"turn": [("x", -door(t))]}
        return out

    b.clip("break", long, overheating, legs=b.arms(
        b.step(LEGS[1], -0.5, 0.2, (burst / long, (burst + 0.32) / long), (3.05 / long, 3.55 / long), [LEGS[0]]),
        hands))


def hoa_son(b):
    """The mountain erupts to throw off its crust. Struck, it sets its feet wide and drives both fists
    into the ground to hold itself; the crater on its back swells, draws in and blows, and the kick of it
    slams the giant down on its fists. It wrenches them free and roars."""
    long, burst = 4.2, BURST["hoa_son"]

    def hands(side, rest):
        down = (1.48, 0.55, 1.7)
        return shaking(fist(
            b, long, side, rest, (0.25, (2.2, 2.65, 0.15), 0.0, "out"), (0.75, (1.6, 2.35, 1.55), 0.0),
            (1.05, down, 1.0, "in"), (2.85, down, 1.0), (3.1, (1.8, 1.5, 1.35), 0.4, "out"),
            (3.42, (2.35, 2.55, 0.35), 0.0, "out"), (3.8, (2.05, 2.05, 0.4), 0.2)),
            long, 1.4, burst, 0.03, 55.0)

    def crater(x=0.0, wide=1.0, tall=1.0):
        return pose(x=x, size=(wide, tall, wide))

    bow = {"hips": pose(x=9, at=(0, -0.68, 0.1)), "spine": pose(x=12), "chest": pose(x=11), "head": pose(x=-18),
           "crater": crater(3)}
    move = timed(
        long, (0.0, {}),
        (0.25, {"hips": pose(at=(0, -0.1, -0.24)), "chest": pose(x=-16, y=12), "head": pose(x=-28),
                "crater": crater(-6, 1.05, 1.1)}, "out"),
        (0.75, {"hips": pose(at=(0, -0.42, 0)), "spine": pose(x=6), "chest": pose(x=-6), "head": pose(x=-10)}),
        (1.05, bow, "in"),
        (1.2, {**bow, "hips": pose(x=8, at=(0, -0.62, 0.1))}, "out"),
        (1.75, {**bow, "crater": crater(4, 1.15, 1.17)}),
        (1.98, {**bow, "hips": pose(x=11, at=(0, -0.76, 0.12)), "spine": pose(x=17), "head": pose(x=-4),
                "crater": crater(6, 0.88, 0.72)}),
        (burst - 0.08, {**bow, "spine": pose(x=9), "crater": crater(2, 1.24, 1.3)}, "out"),
        # The eruption goes up and forward, and the body is hammered down and back under it.
        (burst + 0.12, {"hips": pose(x=14, at=(0, -0.98, -0.14)), "spine": pose(x=19), "chest": pose(x=15),
                        "head": pose(x=8), "crater": crater(-2, 1.2, 1.62)}, "in"),
        (2.75, {"hips": pose(x=11, at=(0, -0.84, -0.09)), "spine": pose(x=14), "chest": pose(x=12), "head": pose(x=-2),
                "crater": crater(3, 1.03, 0.9)}),
        (3.1, {"hips": pose(x=4, at=(0, -0.36, -0.05)), "spine": pose(x=5), "chest": pose(x=2), "head": pose(x=-6),
               "crater": crater(4, 1.0, 1.06)}, "out"),
        (3.42, {"hips": pose(at=(0, -0.14, -0.1)), "spine": pose(x=-9), "chest": pose(x=-19), "head": pose(x=-37),
                "crater": crater(-4, 1.08, 1.12)}, "out"),
        (3.8, {"hips": pose(at=(0, -0.14, -0.08)), "spine": pose(x=-7), "chest": pose(x=-15), "head": pose(x=-30)}),
        (long, {}))

    def erupting(u):
        out = move(u)
        t = u * long
        rumble = between_times(t, 1.25, burst, 0.12) * (0.35 + 0.65 * rise(t, 1.25, burst))
        jitter = rumble * np.sin(t * 61)
        more(out, "crater", grow=(1 + 0.04 * jitter, 1 - 0.03 * jitter, 1 + 0.04 * jitter))
        more(out, "head", z=3.0 * rumble * np.sin(t * 47))
        more(out, "chest", z=1.3 * jitter)
        # Shakes the last of the crust off its shoulders, and roars.
        shrug = between_times(t, 3.05, 3.5, 0.1)
        more(out, "chest", y=9 * shrug * np.sin(t * 26))
        roar = between_times(t, 3.4, 3.95, 0.1)
        more(out, "head", y=7 * roar * np.sin(t * 30), z=4 * roar * np.sin(t * 23))
        return out

    wide = b.strides((LEGS[0], (0.42, 0.12), 0.28, (0.35 / long, 0.68 / long), (3.55 / long, 3.95 / long)),
                     (LEGS[1], (-0.42, -0.16), 0.28, (0.52 / long, 0.85 / long), (3.45 / long, 3.82 / long)))
    b.clip("break", long, erupting, legs=b.fists(hands(1, b.resting("L")), hands(-1, b.resting("R")), wide))


def thiet_quyen(b):
    """The iron fists crack its own shell. It rears up off its knuckles, flares its elbows and drives
    the two of them together knuckle to knuckle, harder each time; the third shock splits the rock
    slab off its back. It drops back onto them with all its weight and roars low over them."""
    long, burst = 4.0, BURST["thiet_quyen"]
    middle = b.at("hips")[0]
    clashes = (0.98, 1.45, burst)
    # Where the two striking ends meet: before its chest and close to it, so that with the elbows out
    # the forearms come at each other from the two sides.
    meeting = (1.72, 1.5)

    def free(side, rest):
        met = (0.45, 1.72, 1.3)
        return fist(b, long, side, rest, (0.22, (1.3, 1.3, 1.2), 0.3, "out"), (0.7, (0.95, 1.95, 1.05), 0.0),
                    (0.98, met, 0.0, "in"), (1.2, (0.85, 1.92, 1.15), 0.0, "out"), (1.45, met, 0.0, "in"),
                    (1.85, (0.95, 2.28, 0.85), 0.0, "out"), (burst - 0.13, (1.0, 2.32, 0.8), 0.0),
                    (burst, met, 0.0, "in"), (burst + 0.2, (0.75, 1.82, 1.35), 0.0, "out"),
                    (2.6, (1.2, 2.1, 1.4), 0.0), (2.86, (1.3, 0.55, 1.75), 1.0, "in"),
                    (3.7, (1.3, 0.55, 1.75), 1.0))

    ways = {side: shaking(free(side, b.resting(name)), long, 1.85, burst - 0.13, 0.04)
            for side, name in ((1, "L"), (-1, "R"))}

    def hands(u, posed, place, chain, side):
        t = u * long
        wrist, flat = ways[side](u)
        wrist = place(wrist)
        resting = place(b.pole(chain), True)
        # Elbows flared while the fists are up: the forearms then point at each other, and it is the
        # knuckles that lead the swing, not the sides of the fists.
        # The right arm is the longer one and hangs from further back, so its elbow goes out further forward.
        flared = place(np.array([side, 0.2, -0.05 if side > 0 else 0.45]), True)
        pole = resting + (flared - resting) * (1 - flat)
        closing = max(rise(t, at - 0.16, at) * (1 - rise(t, at + 0.02, at + 0.14)) for at in clashes)
        if closing > 0:
            on = place(np.array([middle + side * 0.04, *meeting]))
            wrist = wrist + (b.meet(posed, chain, on, pole) - wrist) * closing
        return wrist, pole, flat

    reared = {"hips": pose(x=-20, at=(0, -0.08, -0.34)), "chest": pose(x=-24), "head": pose(x=14)}

    def clang(back):
        return {"hips": pose(x=-20 + back, at=(0, -0.2, -0.26)), "chest": pose(x=-24 + back * 1.6),
                "head": pose(x=14 + back)}

    landed = {"hips": pose(x=13, at=(0, -0.44, 0.16)), "chest": pose(x=17), "head": pose(x=8)}
    move = timed(
        long, (0.0, {}),
        (0.22, {"hips": pose(at=(0, -0.1, -0.22)), "chest": pose(x=-14, y=-12), "head": pose(x=-26, y=10)}, "out"),
        (0.7, reared), (0.98, clang(9), "in"), (1.2, reared, "out"), (1.45, clang(11), "in"),
        (1.85, {"hips": pose(x=-24, at=(0, -0.02, -0.4)), "chest": pose(x=-32), "head": pose(x=20)}, "out"),
        (burst - 0.13, {"hips": pose(x=-25, at=(0, 0.0, -0.42)), "chest": pose(x=-34), "head": pose(x=22)}),
        (burst, clang(17), "in"),
        (burst + 0.2, {"hips": pose(x=-6, at=(0, -0.22, -0.3)), "chest": pose(x=-13), "head": pose(x=-12)}, "out"),
        (2.6, reared),
        (2.86, landed, "in"),
        (3.02, {**landed, "hips": pose(x=10, at=(0, -0.3, 0.16))}, "out"),
        (3.35, {"hips": pose(x=8, at=(0, -0.28, 0.18)), "chest": pose(x=4), "head": pose(x=-30)}, "out"),
        (3.72, {"hips": pose(x=8, at=(0, -0.28, 0.18)), "chest": pose(x=4), "head": pose(x=-24)}),
        (long, {}))

    def clashing(u):
        out = move(u)
        t = u * long
        # Every shock runs up its arms into its head.
        for at, hard in ((0.98, 0.6), (1.45, 0.8), (burst, 1.3), (2.86, 1.0)):
            since = t - at
            if since > 0:
                ring = hard * np.exp(-since / 0.11)
                more(out, "chest", x=4.5 * ring * np.sin(since * 70), z=3.0 * ring * np.sin(since * 57))
                more(out, "head", x=6.0 * ring * np.sin(since * 63))
        wound = between_times(t, 1.85, burst - 0.1, 0.1)
        more(out, "chest", z=1.8 * wound * np.sin(t * 49))
        roar = between_times(t, 3.3, 3.8, 0.1)
        more(out, "head", y=9 * roar * np.sin(t * 27), z=3 * roar * np.sin(t * 36))
        return out

    wide = b.strides((LEGS[0], (0.34, -0.12), 0.2, (0.28 / long, 0.62 / long), (3.45 / long, 3.85 / long)),
                     (LEGS[1], (-0.34, -0.12), 0.2, (0.42 / long, 0.74 / long), (3.3 / long, 3.72 / long)))
    b.clip("break", long, clashing, legs=b.arms(wide, hands))


def xich_kiem(b):
    """The swordsman tempers its blade on its own armour. Struck to one knee, it drives the sabre in to
    stay up, rises, and draws the whole edge across its raised guard; the sabre leaves it alight and the
    black plates burst off. It whirls the burning blade once and settles low behind it."""
    long, burst = 4.0, BURST["xich_kiem"]
    loose = (None, None)
    flat, down = (1.0, -0.1, 0), (0.0, -1, 0)
    # The blade laid flat across the front, its point to the left, its edge down on the guard.
    laid = ((1.0, 0.06, 0.12), (0.0, -1.0, 0.0))
    planted = ((0.02, -1.0, 0.06), (0.1, 0.0, 1.0))
    staked = ("floor", (-0.42, 1.34, 0.92))

    def s(t, grip, way, *ease):
        return (t / long, grip, way, *ease)

    arm = sabre(
        b, (0.0, *loose), s(0.24, (-0.7, 0.1, -0.2), cut(flat, -110), "out"),
        s(0.6, staked, planted, "in"), s(1.12, staked, planted),
        s(1.38, (-0.2, -0.22, 0.86), ((0.5, -0.45, 0.75), (-0.4, -0.85, 0.0))),
        s(1.66, (0.3, -0.3, 0.92), laid), s(burst - 0.12, (-0.42, -0.24, 0.9), laid),
        s(burst + 0.06, (-1.15, 0.2, 0.45), ((0.3, 0.9, 0.2), (-1.0, 0.3, 0.0)), "in"),
        s(2.52, (-0.25, 1.02, 0.18), cut(down, -142), "out"),
        s(2.72, (-0.8, -0.3, -0.5), cut(flat, -132)), s(2.86, (-0.82, -0.38, 0.5), cut(flat, -55), "linear"),
        s(2.95, (-0.15, -0.42, 1.14), cut(flat, 18), "linear"), s(3.06, (0.62, -0.5, 0.82), cut(flat, 92), "linear"),
        s(3.25, (0.72, -0.55, 0.62), cut(flat, 112), "out"),
        # The wrist turns over, so it comes back edge first.
        s(3.34, (0.72, -0.55, 0.62), turned_over(cut(flat, 112))),
        s(3.6, (-0.55, -0.6, 0.66), cut((-0.9, -0.2, 0), 46)), s(3.78, (-0.55, -0.62, 0.64), cut((-0.9, -0.2, 0), 46)),
        (0.995, *loose), (1.0, *loose))

    # Down on the right knee, the left foot set out ahead; up again to work the blade.
    knelt = {"hips": pose(x=10, at=(0, -0.74, -0.12)), "chest": pose(x=20, y=-10), "head": pose(x=24),
             "upper_L": pose(x=-30, z=20), "fore_L": pose(x=-55), "cape1": pose(x=14), "cape2": pose(x=8),
             "tabard": pose(x=-52)}
    guard = {"upper_L": pose(x=-58, y=-22, z=14), "fore_L": pose(x=-88, y=-12)}
    opened = {"hips": pose(x=-6, at=(0, -0.16, -0.04)), "chest": pose(x=-17, y=14), "head": pose(x=-20),
              "upper_L": pose(x=-30, z=52), "fore_L": pose(x=-30), "cape1": pose(x=30), "cape2": pose(x=34),
              "tabard": pose(x=4)}
    move = timed(
        long, (0.0, {}),
        (0.24, {"hips": pose(y=-18, at=(0, -0.1, -0.24)), "chest": pose(x=-18, y=-22), "head": pose(x=-24, y=20),
                "upper_L": pose(x=-26, z=46), "cape1": pose(x=-6), "cape2": pose(x=-4)}, "out"),
        (0.6, knelt, "in"), (0.74, {**knelt, "hips": pose(x=8, at=(0, -0.68, -0.12))}, "out"),
        (1.12, knelt),
        (1.38, {"hips": pose(at=(0, -0.24, 0)), "chest": pose(x=8), "head": pose(x=10), **guard}),
        (1.66, {"hips": pose(y=10, at=(0, -0.3, 0)), "chest": pose(x=10, y=18), "head": pose(x=14, y=-8), **guard,
                "cape1": pose(x=8)}),
        (burst - 0.12, {"hips": pose(y=-8, at=(0, -0.36, -0.04)), "chest": pose(x=14, y=-20), "head": pose(x=18, y=12),
                        **guard, "cape1": pose(x=10)}),
        (burst + 0.08, opened, "in"),
        (2.52, {**opened, "chest": pose(x=-20, y=4), "upper_L": pose(x=-62, z=46), "cape1": pose(x=12)}, "out"),
        (2.72, {"hips": pose(y=-24, at=(0, -0.28, -0.12)), "chest": pose(x=6, y=-36), "head": pose(y=46),
                "upper_L": pose(x=-44, z=26), "fore_L": pose(x=-34), "cape1": pose(x=16, y=14), "cape2": pose(x=10),
                "tabard": pose(x=-20)}),
        (3.06, {"hips": pose(y=20, at=(0, -0.36, 0.22)), "chest": pose(x=12, y=36), "head": pose(y=-34),
                "upper_L": pose(x=32, z=34), "fore_L": pose(x=-20), "cape1": pose(x=34, y=-30), "cape2": pose(x=30),
                "tabard": pose(x=-30)}, "linear"),
        (3.25, {"hips": pose(y=24, at=(0, -0.36, 0.24)), "chest": pose(x=12, y=40), "head": pose(y=-36),
                "upper_L": pose(x=36, z=32), "cape1": pose(x=18, y=-34), "cape2": pose(x=24),
                "tabard": pose(x=-20)}, "out"),
        (3.6, {"hips": pose(y=-10, at=(0, -0.42, 0.06)), "chest": pose(x=17, y=-12), "head": pose(x=-12, y=8),
               "upper_L": pose(x=-34, z=34), "fore_L": pose(x=-50), "cape1": pose(x=12), "tabard": pose(x=-38)}),
        (3.78, {"hips": pose(y=-10, at=(0, -0.4, 0.06)), "chest": pose(x=16, y=-12), "head": pose(x=-14, y=8),
                "upper_L": pose(x=-34, z=34), "fore_L": pose(x=-50), "cape1": pose(x=8), "tabard": pose(x=-36)}),
        (long, {}))

    def tempering(u):
        out = move(u)
        t = u * long
        panting = between_times(t, 0.66, 1.14, 0.1)
        more(out, "chest", x=4 * panting * np.sin(t * 14))
        # The edge catching on the guard shakes the whole of it.
        scraping = between_times(t, 1.68, burst - 0.08, 0.06)
        more(out, "chest", z=2.2 * scraping * np.sin(t * 66))
        more(out, "head", z=2.6 * scraping * np.sin(t * 52))
        flying = between_times(t, burst, 3.6, 0.2)
        more(out, "cape1", x=9 * flying * np.sin(t * 17))
        more(out, "cape2", x=15 * flying * np.sin(t * 17 - 1.2))
        return out

    feet = b.strides((LEGS[0], (0.06, 0.34), 0.18, (0.28 / long, 0.55 / long), (3.62 / long, 3.95 / long)),
                     (LEGS[1], (-0.06, -0.62), 0.14, (0.3 / long, 0.58 / long), (1.14 / long, 1.46 / long)))

    def legs(u, posed, place):
        feet(u, posed, place)
        arm(u, posed, place)
        b.trail_cloak(posed)

    b.clip("break", long, tempering, legs=legs)


def tan_ky(b):
    """The standard will not fall. The blow all but knocks it from its grip; the bearer catches it, sags to
    one knee on the pole, climbs up it hand over hand, heaves it high and drives its butt into the ground:
    the banners snap out and the ash round it is thrown back."""
    long, burst = 4.4, BURST["tan_ky"]
    flag = Standard(b)
    at = flag.turned

    def banner(x1, x2, y=0.0):
        return {"banner1": pose(x=x1, y=y), "banner2": pose(x=x2, y=y * 1.4)}

    upright = at(x=2, grip=(0.34, 1.12, 0.82))
    knelt = {"standard": upright, "hips": pose(x=8, at=(0, -0.62, 0)), "chest": pose(x=19, y=6), "head": pose(x=28),
             "skirt": pose(size=(1.12, 0.62, 1.12)), "cape1": pose(x=22), "cape2": pose(x=36), **banner(-4, -10)}
    high = {"standard": at(x=-9, grip=(0.12, 2.66, 0.6)), "hips": pose(at=(0, -0.08, 0.1)), "chest": pose(x=-17),
            "head": pose(x=-24), "cape1": pose(x=6), "cape2": pose(x=6), **banner(16, 24)}
    driven = {"standard": at(x=3, grip=(0.2, 0.95, 0.9)), "hips": pose(x=8, at=(0, -0.42, 0.2)),
              "chest": pose(x=27), "head": pose(x=6), "skirt": pose(size=(1.1, 0.7, 1.1)), "cape1": pose(x=40),
              "cape2": pose(x=30), **banner(-36, -32)}
    move = timed(
        long, (0.0, {}),
        # The blow: the standard tips away from it.
        (0.26, {"standard": at(x=-6, z=-30, grip=(1.3, 1.1, 0.35)), "hips": pose(y=-14, at=(0, -0.12, -0.24)),
                "chest": pose(x=-18, y=-18), "head": pose(x=-24, y=16), "upper_R": pose(x=-30, z=-44),
                **banner(-16, -8, 16)}, "out"),
        (0.52, {"standard": at(x=8, z=-38, grip=(1.3, 1.0, 0.7)), "hips": pose(y=8, at=(0, -0.3, -0.1)),
                "chest": pose(x=16, y=22), "head": pose(x=4, y=-10), **banner(14, 22, -14)}),
        (0.86, knelt, "in"), (1.02, {**knelt, "hips": pose(x=6, at=(0, -0.54, 0))}, "out"), (1.28, knelt),
        # Up the pole, a hand at a time.
        (1.55, {**knelt, "hips": pose(x=10, at=(0, -0.42, 0.06)), "chest": pose(x=14), "head": pose(x=12)}),
        (1.82, {"standard": at(x=3, grip=(0.28, 1.2, 0.8)), "hips": pose(at=(0, -0.18, 0.08)), "chest": pose(x=6),
                "head": pose(x=-6), "cape1": pose(x=14), "cape2": pose(x=20), **banner(-6, -12)}),
        (2.2, high, "out"),
        (burst - 0.13, {**high, "standard": at(x=-13, grip=(0.1, 2.74, 0.52)), "chest": pose(x=-21),
                        "head": pose(x=-28)}),
        (burst, driven, "in"),
        (burst + 0.14, {**driven, "hips": pose(x=4, at=(0, -0.3, 0.18)), "chest": pose(x=18), **banner(20, 34)}, "out"),
        (2.95, {**driven, "hips": pose(x=6, at=(0, -0.34, 0.18)), "chest": pose(x=20), **banner(-10, -16)}),
        (3.4, {"standard": at(z=-3, grip=(0.82, 0.98, 0.58)), "hips": pose(at=(0, -0.06, 0.04)), "chest": pose(x=-16, y=-8),
               "head": pose(x=-32), "upper_R": pose(x=-148, z=-28), "fore_R": pose(x=-26), "cape1": pose(x=16),
               "cape2": pose(x=14), **banner(8, 12)}, "out"),
        (3.85, {"standard": at(z=-3, grip=(0.84, 0.98, 0.56)), "hips": pose(at=(0, -0.06, 0.04)), "chest": pose(x=-13, y=-8),
                "head": pose(x=-27), "upper_R": pose(x=-156, z=-22), "fore_R": pose(x=-22), "cape1": pose(x=10),
                "cape2": pose(x=10), **banner(-4, -8)}),
        (long, {}))

    def holding(u):
        out = move(u)
        t = u * long
        panting = between_times(t, 0.92, 1.6, 0.12)
        more(out, "chest", x=3.5 * panting * np.sin(t * 13))
        # Its arms give under the weight held over its head.
        heavy = between_times(t, 2.2, burst - 0.1, 0.08)
        more(out, "standard", x=1.6 * heavy * np.sin(t * 44), z=1.3 * heavy * np.sin(t * 57))
        more(out, "chest", z=1.4 * heavy * np.sin(t * 51))
        # The cloth whips in the wind the stroke raised, and dies down.
        since = t - burst
        if since > 0:
            wind = np.exp(-since / 0.8) * rise(since, 0.0, 0.08)
            more(out, "banner1", x=16 * wind * np.sin(since * 19), y=20 * wind * np.sin(since * 15))
            more(out, "banner2", x=26 * wind * np.sin(since * 19 - 1.3), y=32 * wind * np.sin(since * 15 - 1.4))
            more(out, "cape2", x=16 * wind * np.sin(since * 14 - 1.0))
        roar = between_times(t, 3.42, 3.95, 0.1)
        more(out, "head", y=8 * roar * np.sin(t * 28))
        more(out, "upper_R", x=8 * roar * np.sin(t * 22))
        return out

    feet = b.strides((LEGS[0], (0.08, 0.3), 0.14, (0.55 / long, 0.82 / long), (3.95 / long, 4.3 / long)),
                     (LEGS[1], (-0.04, -0.7), 0.14, (0.5 / long, 0.8 / long), (1.72 / long, 2.08 / long)))
    # Both hands are on it while it is caught, climbed and driven; the right one lets go to cry out.
    both = lambda u: rise(u * long, 0.34, 0.56) * (1 - rise(u * long, 3.05, 3.3))

    def climbing(u):
        """How far along the pole from the left hand the right one is: below it, then over it as the
        bearer climbs, then over it to drive the butt down."""
        t = u * long
        return -0.45 + 0.9 * rise(t, 1.3, 1.55) - 0.55 * rise(t, 1.62, 1.85) + 0.7 * rise(t, 1.95, 2.2)

    b.clip("break", long, holding, legs=flag.wielding(feet, both, climbing))


BREAKS = {"vac_lua": vac_lua, "hoa_son": hoa_son, "thiet_quyen": thiet_quyen, "xich_kiem": xich_kiem,
          "tan_ky": tan_ky}

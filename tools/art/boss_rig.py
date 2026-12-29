"""Skeletons and skin weights for the boss drafts (tools/art/boss_drafts.py), whose clips are in
boss_anims.py.

A boss is bound to bones that are not turned, so a clip turns them about the model's own axes, the
way build_inferno_monsters.py rigs a still model. The giants keep the weights they came with,
gathered onto fewer bones; the knights came without a skeleton and are weighed here by where each
corner is; what was fitted to a body follows the skin beneath it, or one bone.

Needs numpy.
"""
import numpy as np

import dragon_stand


def smooth(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def short(name):
    """"Bip001 L Thigh_060" -> "L Thigh"."""
    head, _, tail = name.rpartition("_")
    return (head if tail.isdigit() else name).replace("Bip001 ", "")


class Rigging:
    """One boss's skeleton, and the share of every corner that follows each bone."""

    def __init__(self, base, bones, merge=None, centre=(0.0, 0.0, 0.0)):
        """bones: [(name, parent, position)], each after its parent. merge: from the name of one of
        base's bones to one of these (None: they are the same names). centre: what comes to stand
        at the model's origin."""
        self.bones = [(name, parent, np.array(at, float)) for name, parent, at in bones]
        self.names = [b[0] for b in bones]
        self.centre = np.array(centre, float)
        table = np.zeros((len(base.p), 3, len(bones)))
        for source, share in base.bones.items():
            table[..., self.names.index(merge(source) if merge else source)] += share
        total = table.sum(-1, keepdims=True)
        assert total.min() > 1e-3, "a corner of the skin follows no bone"
        self.skin = table / total
        self.added = []  # in the order of the parts' faces
        self.leads = [(base.p, self.skin)]  # what later parts may follow
        self.count = 0
        self.tucked = {}  # bone: how small it is kept until a clip grows it

    def at(self, name):
        return self.bones[self.names.index(name)][2].copy()

    def gather(self, centre, inner, outer, bone):
        """The skin within `inner` of a point goes with one bone alone, fading out to `outer`."""
        p = self.leads[0][0]
        share = (1 - smooth(inner, outer, np.linalg.norm(p - centre, axis=-1)))[..., None]
        self.skin *= 1 - share
        self.skin[..., self.names.index(bone)] += share[..., 0]

    def near(self, points, without=()):
        """The shares of the nearest corner under each point; `without`: bones not to follow."""
        p = np.concatenate([at.reshape(-1, 3) for at, _ in self.leads])
        w = np.concatenate([share.reshape(-1, len(self.names)) for _, share in self.leads]).copy()
        for name in without:
            w[:, self.names.index(name)] = 0
        usable = w.sum(1) > 0.5
        p, w = p[usable], w[usable]
        out = np.zeros((len(points), len(self.names)))
        for i in range(0, len(points), 256):
            chunk = points[i:i + 256]
            out[i:i + 256] = w[((chunk[:, None] - p[None]) ** 2).sum(-1).argmin(1)]
        return out

    def take(self, parts, how=None, without=(), lead=False):
        """Binds the faces added since the last take. how: a bone; {bone: share}; a function of
        their corners (n x 3 x 3) and marks (n x 3) giving such a dict, shares n x 3 or a number;
        or None, as the skin beneath them goes. lead: later parts may follow these as they do skin."""
        faces = parts.faces[self.count:]
        self.count = len(parts.faces)
        if not faces:
            return
        corners = np.array([f[0] for f in faces])
        out = np.zeros((len(faces), 3, len(self.names)))
        if how is None:
            out[:] = self.near(corners.reshape(-1, 3), without).reshape(out.shape)
        else:
            if isinstance(how, str):
                how = {how: 1.0}
            elif callable(how):
                how = how(corners, np.array([f[3] for f in faces]))
            for name, share in how.items():
                out[..., self.names.index(name)] += share
        out /= np.maximum(out.sum(-1, keepdims=True), 1e-9)
        self.added.append(out)
        if lead:
            self.leads.append((corners, out))

    def bind(self, glb, primitives):
        """Writes the bones into a glb whose one mesh has these two primitives: skin, then parts."""
        added = np.concatenate(self.added) if self.added else np.zeros((0, 3, len(self.names)))
        for primitive, table in zip(primitives, (self.skin, added)):
            table = table.reshape(-1, len(self.names))
            assert len(table) == len(glb.acc(primitive["attributes"]["POSITION"])), "parts left unbound"
            picks = np.argsort(-table, axis=1)[:, :4]
            chosen = np.take_along_axis(table, picks, axis=1)
            chosen /= chosen.sum(axis=1, keepdims=True)
            primitive["attributes"]["JOINTS_0"] = glb.add(np.where(chosen > 0, picks, 0), 5121, "VEC4")
            primitive["attributes"]["WEIGHTS_0"] = glb.add(chosen, 5126, "VEC4")
        mesh = glb.g["nodes"][0]
        nodes, binds = [], []
        for name, parent, position in self.bones:
            origin = self.at(parent) if parent else np.zeros(3)
            nodes.append({"name": name, "translation": (position - origin).tolist()})
            if name in self.tucked:
                nodes[-1]["scale"] = [self.tucked[name]] * 3
            matrix = np.eye(4)
            matrix[:3, 3] = -position
            binds.append(matrix.T.ravel())
        for i, (name, parent, _) in enumerate(self.bones):
            if parent:
                nodes[self.names.index(parent)].setdefault("children", []).append(i)
        glb.g["skins"] = [{"joints": list(range(len(nodes))), "skeleton": 0,
                           "inverseBindMatrices": glb.add(binds, 5126, "MAT4")}]
        mesh["skin"] = 0
        nodes.append(mesh)
        glb.g["nodes"] = nodes
        roots = [i for i, (_, parent, _) in enumerate(self.bones) if not parent]
        glb.g["scenes"] = [{"nodes": roots + [len(nodes) - 1]}]


# ---------------------------------------------------------------- the giants
def _brute_bone(source):
    name = short(source)
    if name in ("_rootJoint", "Bip001", "Pelvis"):
        return "hips"
    if name.startswith("Spine2") or name.startswith("Xtra") or "Clavicle" in name:
        return "chest"
    for start, bone in (("Spine", "spine"), ("Neck", "neck"), ("Head", "head")):
        if name.startswith(start):
            return bone
    side, part = name[0], name[2:]
    for start, bone in (("UpperArm", "upper_"), ("Forearm", "fore_"), ("Hand", "hand_"), ("Finger", "hand_"),
                        ("Thigh", "thigh_"), ("Calf", "shin_"), ("Foot", "foot_"), ("Toe", "foot_")):
        if part.startswith(start):
            return bone + side
    raise KeyError(source)


def brute(base, extra=()):
    """The stone giants' skeleton, at the joints of the shape they were stood up in; `extra`:
    bones one of them alone has."""
    joints = {short(k): v for k, v in base.joints.items()}
    hips = joints["Pelvis"]
    centre = (hips[0], 0.0, hips[2])
    bones = [("root", None, centre), ("hips", "root", hips), ("spine", "hips", joints["Spine"]),
             ("chest", "spine", joints["Spine2"]), ("neck", "chest", joints["Neck"]),
             ("head", "neck", joints["Head"])]
    for s in "LR":
        bones += [("upper_" + s, "chest", joints[s + " UpperArm"]),
                  ("fore_" + s, "upper_" + s, joints[s + " Forearm"]),
                  ("hand_" + s, "fore_" + s, joints[s + " Hand"]),
                  ("thigh_" + s, "hips", joints[s + " Thigh"]),
                  ("shin_" + s, "thigh_" + s, joints[s + " Calf"]),
                  ("foot_" + s, "shin_" + s, joints[s + " Foot"])]
    return Rigging(base, bones + list(extra), _brute_bone, centre)


# ---------------------------------------------------------------- the knights
# The knight's joints, measured on the model as it came: on its left (+x), mirrored for its right.
KNIGHT_JOINTS = {"upper": (0.6, 2.02, -0.04), "fore": (0.9, 1.46, -0.03), "hand": (0.95, 1.05, 0.12),
                 "thigh": (0.3, 1.16, 0.0), "shin": (0.46, 0.68, 0.02), "foot": (0.56, 0.32, -0.02)}
# (from, to, how thick) of each stretch of it, to tell which a face belongs to
_ARM = (((0.6, 2.02, -0.04), (0.9, 1.46, -0.03), 0.3), ((0.9, 1.46, -0.03), (0.95, 1.05, 0.12), 0.3),
        ((0.95, 1.05, 0.12), (0.93, 0.68, 0.2), 0.3))
_TRUNK = (((0.0, 1.3, 0.0), (0.0, 2.2, 0.0), 0.52), ((0.0, 1.2, 0.0), (0.3, 1.2, 0.0), 0.34),
          ((0.3, 1.16, 0.0), (0.46, 0.68, 0.02), 0.24), ((0.46, 0.68, 0.02), (0.6, 0.05, 0.0), 0.24))


def _away(p, stretches):
    best = np.full(len(p), 1e9)
    for a, b, thick in stretches:
        a, b = np.array(a), np.array(b)
        t = np.clip((p - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        best = np.minimum(best, np.linalg.norm(p - a - t[:, None] * (b - a), axis=1) - thick)
    return best


def knight_arms(p):
    """Which faces of the knight's body (F x 3 x 3) are its arms."""
    middle = p.mean(1)
    middle[:, 0] = np.abs(middle[:, 0])
    return (_away(middle, _ARM) < _away(middle, _TRUNK)) & (middle[:, 1] > 0.4) & (middle[:, 1] < 2.35)


def knight_shares(base, wear):
    """Gives the knight's mesh, as it came, the share of each corner that follows each bone."""
    p = base.p
    x, y = p[..., 0], p[..., 1]
    shares = {}

    def add(mask, bone, share):
        if bone not in shares:
            shares[bone] = np.zeros(p.shape[:2])
        shares[bone] += np.where(mask, share, 0.0)

    arms = knight_arms(p) & wear["body"]
    # Vertices the arm shares with the trunk high up are the shoulder's root and stay with the
    # chest; lower down the two only touch, and are let part.
    _, weld = np.unique(np.round(p.reshape(-1, 3) / 2e-3).astype(np.int64), axis=0, return_inverse=True)
    weld = weld.ravel().reshape(-1, 3)
    trunk = np.isin(weld, np.unique(weld[wear["body"] & ~arms]))
    rooted = arms[:, None] & trunk & (y > 1.7)

    body = wear["body"][:, None]
    arm = arms[:, None]
    # Trunk and legs, by where the corner is, so that no seam between them can open.
    leg = smooth(0.05, 0.22, np.abs(x))
    low = 1 - smooth(1.0, 1.32, y)
    above = smooth(0.58, 0.78, y)
    ankle = smooth(0.32, 0.46, y)
    rest = body & ~arm
    high = smooth(1.35, 1.7, y)
    add(rest, "chest", high)
    add(rest, "hips", (1 - high) * (1 - leg * low))
    for s, side in (("L", x > 0), ("R", x <= 0)):
        mine = (1 - high) * leg * low * side
        add(rest, "thigh_" + s, mine * above)
        add(rest, "shin_" + s, mine * (1 - above) * ankle)
        add(rest, "foot_" + s, mine * (1 - above) * (1 - ankle))
    # The arms, shoulder to fist.
    root = np.where(rooted, 1.0, smooth(1.84, 2.14, y))
    upper = smooth(1.34, 1.58, y)
    wrist = smooth(0.98, 1.18, y)
    add(arm, "chest", root)
    for s in "LR":
        side = (p.mean(1)[:, 0] > 0)[:, None] == (s == "L")
        add(arm & side, "upper_" + s, (1 - root) * upper)
        add(arm & side, "fore_" + s, (1 - root) * (1 - upper) * wrist)
        add(arm & side, "hand_" + s, (1 - root) * (1 - upper) * (1 - wrist))

    # The loose pieces.
    piece = base.pieces()
    for label in np.unique(piece):
        mine = piece == label
        if wear["body"][mine][0]:
            continue
        points = p[mine].reshape(-1, 3)
        centre = (points.min(0) + points.max(0)) / 2
        s = "L" if centre[0] > 0 else "R"
        whole = mine[:, None]
        if (wear["left"] | wear["right"])[mine][0]:  # a pauldron rides half on its arm
            add(whole, "upper_" + s, 0.45)
            add(whole, "chest", 0.55)
        elif wear["horns"][mine][0] or (wear.get("head") is not None and wear["head"][mine][0]):
            add(whole, "head", 1.0)
        elif mine.sum() == 90:  # thigh guard
            add(whole, "thigh_" + s, 1.0)
        elif mine.sum() == 58:  # knee guard
            add(whole, "shin_" + s, 1.0)
        elif centre[2] > 0.3:  # the tabard swings from the belt
            hang = 1 - smooth(0.8, 1.2, y)
            add(whole, "tabard", hang)
            add(whole, "hips", 1 - hang)
        else:
            add(whole, "hips", 1.0)
    base.bones = shares


def knight(base, warp, extra=()):
    """The knights' skeleton; `warp`: what the knight's shape was put through, and `extra`: bones
    one of them alone has, [(name, parent, position in the finished shape)]."""
    at = lambda x, y, z: warp(np.array([x, y, z], float))
    bones = [("root", None, (0, 0, 0)), ("hips", "root", at(0, 1.2, 0)), ("chest", "hips", at(0, 1.6, 0)),
             ("head", "chest", at(0, 2.32, 0.05)), ("tabard", "hips", at(0, 1.2, 0.48))]
    parents = {"upper": "chest", "fore": "upper_", "hand": "fore_", "thigh": "hips", "shin": "thigh_",
               "foot": "shin_"}
    for s, side in (("L", 1), ("R", -1)):
        for part, (x, y, z) in KNIGHT_JOINTS.items():
            parent = parents[part]
            bones.append((part + "_" + s, parent + s if parent.endswith("_") else parent, at(x * side, y, z)))
    return Rigging(base, bones + list(extra))


def cape(corners, marks):
    """A cloak hung from the shoulders: fixed at the top, then two lengths that swing."""
    loose, far = smooth(0.06, 0.4, marks), smooth(0.4, 0.75, marks)
    return {"chest": 1 - loose, "cape1": loose * (1 - far), "cape2": loose * far}


# ---------------------------------------------------------------- the dragon
def wyrm(base):
    """The dragon's own skeleton, the one its first phase moves on."""
    bones = [(name, parent, base.joints[name]) for name, parent, _ in dragon_stand.skeleton()]
    return Rigging(base, bones, merge=None)

"""Takes triangles out of a mesh while it keeps its own picture, for tools/art/build_inferno_monsters.py.

One corner of an edge is folded onto the other (no vertex is moved or made), cheapest first by how
far the surface would shift. The seams of the picture and the open edges hold their shape, and a
mesh that is the same left and right stays so.
"""
import heapq

import numpy as np

# A seam or an open edge may lose a corner only where it runs this straight: in model units, and in
# the picture (0..1).
STRAIGHT = 0.07
STRAIGHT_UV = 0.008


def decimate(positions, uv, triangles, target, keep=()):
    """Fewer triangles (about `target`) out of the same vertices: a new index array. positions and uv
    are per vertex, keep holds vertex indices whose places must stay."""
    _, first, weld = np.unique(np.round(positions / 2e-3).astype(np.int64), axis=0, return_index=True,
                               return_inverse=True)
    weld = weld.ravel()
    at = positions[first]
    chart = [tuple(v) for v in np.round(uv * 2048).astype(np.int64)]
    faces = [list(t) for t in triangles if len({weld[v] for v in t}) == 3]
    alive = [True] * len(faces)
    of = [set() for _ in at]
    for f, t in enumerate(faces):
        for v in t:
            of[weld[v]].add(f)
    held = {int(weld[v]) for v in keep}

    mirror = {}
    lookup = {tuple(k): i for i, k in enumerate(np.round(at / 0.02).astype(np.int64))}
    for i, p in enumerate(at):
        key = np.round(p * (-1, 1, 1) / 0.02).astype(np.int64)
        for step in np.ndindex(3, 3, 3):
            other = lookup.get(tuple(key + np.array(step) - 1))
            if other is not None and np.linalg.norm(at[other] - p * (-1, 1, 1)) < 0.02:
                mirror[i] = other
                break

    def corner(f, v):
        return next(w for w in faces[f] if weld[w] == v)

    def around(v):
        return {int(weld[w]) for f in of[v] for w in faces[f]} - {v}

    def special(v):
        """The neighbours of v along an open edge or a seam of the picture."""
        out = []
        for n in around(v):
            shared = [f for f in of[v] if f in of[n]]
            if len(shared) != 2 or len({(chart[corner(f, v)], chart[corner(f, n)]) for f in shared}) != 1:
                out.append(n)
        return out

    def normal(a, b, c):
        return np.cross(b - a, c - a)

    def plane(n, point, weight):
        row = np.append(n, -n @ point)
        return weight * np.outer(row, row)

    quadric = [np.zeros((4, 4)) for _ in at]
    for f, t in enumerate(faces):
        corners = [at[weld[v]] for v in t]
        n = normal(*corners)
        area = np.linalg.norm(n)
        if area < 1e-12:
            continue
        for v in t:
            quadric[weld[v]] += plane(n / area, corners[0], area)
    for v in range(len(at)):
        for n in special(v):
            for f in of[v] & of[n]:
                corners = [at[weld[w]] for w in faces[f]]
                edge = at[n] - at[v]
                side = np.cross(normal(*corners), edge)
                if np.linalg.norm(side) > 1e-12:
                    quadric[v] += plane(side / np.linalg.norm(side), at[v], 4.0 * (edge @ edge))

    def cost(u, v):
        row = np.append(at[v], 1.0)
        # A touch of the edge's length, so that flat ground goes short edges first.
        return float(row @ (quadric[u] + quadric[v]) @ row) + 1e-4 * float(((at[u] - at[v]) ** 2).sum())

    def folding(u, v):
        """What folding u onto v would do: {face of u that stays: its new corners}, or None."""
        if u in held or u == v:
            return None
        shared = of[u] & of[v]
        if not shared or len(shared) > 2:
            return None
        thirds = {int(weld[w]) for f in shared for w in faces[f]} - {u, v}
        if around(u) & around(v) != thirds:
            return None
        seam = special(u)
        if seam:
            if len(seam) != 2 or v not in seam:
                return None
            other = seam[0] if seam[1] == v else seam[1]
            line = at[other] - at[v]
            t = np.clip((at[u] - at[v]) @ line / max(line @ line, 1e-12), 0, 1)
            if np.linalg.norm(at[u] - at[v] - t * line) > STRAIGHT:
                return None
            for f in of[u] & of[other]:
                here = uv[corner(f, u)]
                there = uv[corner(f, other)]
                for g in shared:
                    if chart[corner(g, u)] == chart[corner(f, u)]:
                        near = uv[corner(g, v)]
                        line2 = there - near
                        s = np.clip((here - near) @ line2 / max(line2 @ line2, 1e-12), 0, 1)
                        if np.linalg.norm(here - near - s * line2) > STRAIGHT_UV:
                            return None
        take = {chart[corner(f, u)]: corner(f, v) for f in shared}
        out = {}
        for f in of[u] - shared:
            mine = corner(f, u)
            if chart[mine] not in take:
                return None
            new = [take[chart[mine]] if w == mine else w for w in faces[f]]
            before = normal(*[at[weld[w]] for w in faces[f]])
            corners = [at[weld[w]] for w in new]
            after = normal(*corners)
            lengths = np.linalg.norm(before) * np.linalg.norm(after)
            if lengths < 1e-12 or before @ after < 0.6 * lengths:
                return None
            longest = max(((corners[k] - corners[k - 1]) ** 2).sum() for k in range(3))
            if np.linalg.norm(after) < 0.12 * longest:  # no slivers
                return None
            out[f] = new
        return out

    queue = []

    def offer(u):
        for v in around(u):
            heapq.heappush(queue, (cost(u, v), u, v))

    for u in range(len(at)):
        offer(u)

    count = len(faces)

    def fold(u, v, changes):
        nonlocal count
        for f in of[u] & of[v]:
            alive[f] = False
            count -= 1
            for w in faces[f]:
                if weld[w] != u:
                    of[weld[w]].discard(f)
        for f, new in changes.items():
            faces[f] = new
            of[v].add(f)
        of[u] = set()
        quadric[v] = quadric[u] + quadric[v]
        offer(v)
        for n in around(v):
            offer(n)

    while queue and count > target:
        price, u, v = heapq.heappop(queue)
        if not of[u] or not of[v] or abs(price - cost(u, v)) > 1e-12:
            continue
        changes = folding(u, v)
        if changes is None:
            continue
        twin, onto = mirror.get(u), mirror.get(v)
        if twin is None or onto is None or (twin == u and onto == v):
            fold(u, v, changes)
            continue
        # Both sides or neither.
        if twin == u or twin == v or folding(twin, onto) is None:
            continue
        fold(u, v, changes)
        again = folding(twin, onto)
        if again is not None:
            fold(twin, onto, again)

    return np.array([t for f, t in enumerate(faces) if alive[f]])

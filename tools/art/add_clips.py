"""Gives a committed boss model the clips its script now has, and changes nothing else.

A whole rebuild (boss_drafts.py) also redraws the painted texture, so the mesh and the images of an
approved boss are left as they are and only the animations are taken from a fresh build. Every clip
that was there already must come out the same, or nothing is written; name the ones being redone.

    python tools/art/add_clips.py vac_lua hoa_son
    python tools/art/add_clips.py --redo break vac_lua
"""
import os
import sys
import tempfile

import numpy as np

import boss_drafts
from glb_tools import Glb

## How far a number of an old clip may move and still count as the same one.
SAME = 1e-4


def nodes(glb):
    return [node.get("name") for node in glb.g["nodes"]]


def samples(glb):
    """{(clip, part, path): its keys} of every clip."""
    names = nodes(glb)
    out = {}
    for animation in glb.g.get("animations", []):
        for channel in animation["channels"]:
            sampler = animation["samplers"][channel["sampler"]]
            target = channel["target"]
            out[(animation["name"], names[target["node"]], target["path"])] = glb.floats(sampler["output"])
    return out


def graft(built, committed, redo=()):
    model, fresh = Glb(committed), Glb(built)
    if nodes(model) != nodes(fresh):
        raise SystemExit("%s: its parts changed, so the whole model has to be rebuilt" % committed)
    old, new = samples(model), samples(fresh)
    changed = sorted({key[0] for key, values in old.items() if key[0] not in redo
                      and (key not in new or new[key].shape != values.shape or np.abs(new[key] - values).max() > SAME)})
    if changed:
        raise SystemExit("%s: these clips would change: %s" % (committed, ", ".join(changed)))
    copied = {}

    def copy(index):
        if index not in copied:
            entry = fresh.g["accessors"][index]
            copied[index] = model.add(fresh.acc(index), entry["componentType"], entry["type"], "min" in entry)
        return copied[index]

    model.g["animations"] = [
        dict(animation, samplers=[dict(sampler, input=copy(sampler["input"]), output=copy(sampler["output"]))
                                  for sampler in animation["samplers"]])
        for animation in fresh.g["animations"]]
    model.save(committed)
    return sorted({key[0] for key in new} - {key[0] for key in old})


if __name__ == "__main__":
    wanted, redo = sys.argv[1:], set()
    while "--redo" in wanted:
        at = wanted.index("--redo")
        redo.add(wanted[at + 1])
        del wanted[at:at + 2]
    committed_folder = boss_drafts.OUT
    with tempfile.TemporaryDirectory() as folder:
        boss_drafts.OUT = folder
        for name in wanted:
            boss_drafts.BOSSES[name]()
            added = graft(os.path.join(folder, name + ".glb"), os.path.join(committed_folder, name + ".glb"), redo)
            print(name, "added:", ", ".join(added) or "nothing new")

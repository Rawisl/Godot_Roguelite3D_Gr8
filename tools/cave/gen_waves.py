"""Writes the cave mode's waves (levels/cave/waves/) from the run's own WaveScript.

Each cave wave carries as much health as the same wave of data/waves/wave_script.tres, the one the
endless mode plays. Its HP, damage, speed and duration rows are its own, kept from the script it has. Bosses are
drawn for each run (BossSchedule). Run again after the campaign numbers move:  python tools/cave/gen_waves.py
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "balance"))

import model  # noqa: E402

ENEMIES = ROOT / "data" / "enemies"
SOURCE = ROOT / "data" / "waves" / "wave_script.tres"
OUT = ROOT / "levels" / "cave" / "waves"

ROWS = ("spawn_duration", "hp_mult", "dmg_mult", "speed_mult", "structure_dmg_mult")

# Health a unit really takes to put down, over its base_hp: a slime's two sizes of children, the
# armour's shield, the troll's healing, the rider's archer, the bat out of reach.
TOUGHNESS = {
    "ice_bat": 90, "frost_slime": 420, "haunted_armour": 300, "snow_troll": 340, "spider_rider": 184,
}
# The units of each wave, counted by hand on the campaign's own waves (data/waves/wave_script.tres):
# grunts are miners, archers frost archers, the suicide squad bombers, the undead ice bones, the
# riders spiders, the assassins bats, knights and captains jade guards and armour, snipers mages,
# brutes trolls. Four or five types a wave (five at most), the ranged ones (archers, mages, spider riders) about a
# third of it at most: no wave is one type poured out. Spider riders, the hardest to put down, come
# two or three at a time. No wave sends more than MOST_UNITS (model.fit_units). The
# chapters' events are in levels/cave/cave_events.gd.
WAVES = {
    # The cave mouth.
    1: {"bone_miner": 8},
    2: {"bone_miner": 6, "ice_spider": 2},
    3: {"bone_miner": 6, "frost_archer": 2, "ice_spider": 2},
    # The spiders' nest: bones that freeze while spiders close round.
    4: {"ice_bat": 3, "ice_bones": 3, "bone_miner": 4, "frost_archer": 2},
    5: {"spider_rider": 1, "ice_bones": 4, "ice_spider": 4, "bone_miner": 4, "frost_archer": 3},
    6: {"spider_rider": 2, "ice_bones": 4, "ice_spider": 3, "bone_miner": 3, "frost_archer": 3},
    # The shield company: armour walks in front of mages and archers.
    # From here to the hunt the waves lean on the heavier monsters (playtest: the middle of the map was too easy).
    7: {"jade_guard": 2, "frost_mage": 1, "frost_archer": 3, "bone_miner": 5, "ice_bones": 5},
    8: {"haunted_armour": 2, "frost_mage": 1, "ice_bat": 4, "bone_miner": 5, "frost_archer": 2},
    9: {"jade_guard": 3, "frost_archer": 4, "bone_miner": 5, "frost_mage": 2, "ice_bones": 4},
    # The blasting pit: slimes slow, bombers come in.
    10: {"frost_slime": 1, "bone_bomber": 3, "haunted_armour": 2, "bone_miner": 6, "frost_archer": 3},
    11: {"frost_slime": 1, "bone_bomber": 3, "bone_miner": 6, "frost_archer": 3, "jade_guard": 3},
    12: {"frost_slime": 2, "bone_bomber": 3, "ice_bones": 5, "frost_archer": 3, "jade_guard": 1},
    # The hunt.
    13: {"snow_troll": 1, "fallen_barbarian": 3, "frost_mage": 2, "bone_miner": 8, "frost_archer": 4},
    14: {"snow_troll": 2, "fallen_barbarian": 3, "ice_bat": 5, "frost_archer": 3},
    15: {"snow_troll": 2, "fallen_barbarian": 3, "spider_rider": 2, "bone_miner": 6, "frost_archer": 3},
    # The bottom of the abyss: the earlier companies again.
    16: {"haunted_armour": 2, "frost_mage": 2, "ice_bones": 9, "frost_archer": 4, "bone_miner": 8},
    17: {"jade_guard": 3, "ice_bat": 4, "spider_rider": 2, "ice_bones": 7, "bone_miner": 8},
    18: {"fallen_barbarian": 4, "spider_rider": 3, "frost_mage": 2, "bone_miner": 9, "ice_spider": 4},
}
# Units an event adds to its wave (levels/cave/cave_events.gd): they count against MOST_UNITS too.
EVENT_UNITS = {11: 7}
# Most units a wave of this map, the inferno or the dark point sends, below GameConfig.wave_max_units.
MOST_UNITS = 30


def field(path: Path, name: str, default: float = 0.0) -> float:
    found = re.search(rf"^{name} = ([\d.]+)$", path.read_text(encoding="utf-8"), re.M)
    return float(found.group(1)) if found else default


def stat(unit: str, name: str) -> float:
    return field(ENEMIES / f"{unit}.tres", name)


def toughness(unit: str) -> float:
    return TOUGHNESS.get(unit, stat(unit, "base_hp"))


def packed(text: str, name: str) -> list:
    body = re.search(rf"^{name} = Packed\w+Array\(([^)]*)\)$", text, re.M).group(1)
    return [float(v) if "." in v else int(v) for v in body.split(", ")]


def own_rows() -> dict:
    """The HP, damage, speed and duration rows the cave's script holds now. The campaign's late waves were made softer
    for the first map only, so the cave keeps its own."""
    text = (OUT / "cave_wave_script.tres").read_text(encoding="utf-8")
    return {name: re.search(rf"^{name} = .*$", text, re.M).group(0) for name in ROWS}


def read_source():
    text = SOURCE.read_text(encoding="utf-8")
    waves = packed(text, "wave_of_entry")
    ids = re.findall(r'&"(\w+)"', re.search(r"^enemy_ids = .*$", text, re.M).group(0))
    counts = packed(text, "counts")
    escorts = packed(text, "escorts")
    rows = {name: re.search(rf"^{name} = .*$", text, re.M).group(0) for name in ROWS}
    return list(zip(waves, ids, counts, escorts)), rows


# Every plain wave's count times DENSITY (playtest: the hand counts above cleared too easily), the
# archers and the riders still held to their caps.
DENSITY = 1.3
CAPS = {"frost_archer": 4, "spider_rider": 3}


def denser(counts: dict) -> dict:
    return {unit: min(int(n * DENSITY + 0.5), CAPS.get(unit, 999)) for unit, n in counts.items()}


def fitted(waves: dict, event_units: dict, tough=toughness, paid=None) -> list:
    """Entries of a map's script: its hand counts, cut to what the game may send, with a line on each wave next to
    the campaign's. tough and paid give the health and the gold a unit is really worth."""
    source, _ = read_source()
    config = model.game_numbers()
    entries = []
    print("wave  hp(run/map)  sent(run/map)  gold(run/map)  xp(run/map)")
    for wave, wanted in waves.items():
        plain = {i: c for w, i, c, _ in source if w == wave}
        cost = {unit: int(stat(unit, "spawn_cost") or 1) for unit in wanted}
        room = {**config, "wave_max_units": MOST_UNITS - event_units.get(wave, 0)}
        counts = model.fit_units(wanted, sum(cost[u] * n for u, n in wanted.items()), cost, room, CAPS)
        entries += [(wave, unit, n, 0) for unit, n in counts.items()]
        print("%4d  %5d/%-5d  %3d/%-3d  %4d/%-4d  %3d/%-3d  %s" % (
            wave, total(plain, lambda u: stat(u, "base_hp")), total(counts, tough),
            model.sent_units(plain.values(), config), model.sent_units(counts.values(), config),
            total(plain, lambda u: stat(u, "gold_reward")), total(counts, paid or gold),
            total(plain, xp), total(counts, xp), counts))
    return entries


def total(counts: dict, worth) -> float:
    return sum(n * worth(unit) for unit, n in counts.items())


def xp(unit: str) -> float:
    return stat(unit, "xp_value") or 1


def main() -> None:
    entries = fitted({wave: denser(counts) for wave, counts in WAVES.items()}, EVENT_UNITS)
    write_script(entries, OUT / "cave_wave_script.tres", HEAD, rows=own_rows())
    write_table()


def gold(unit: str) -> float:
    total = stat(unit, "gold_reward")
    if unit == "frost_slime":
        total += 2 * stat("frost_slime_medium", "gold_reward") + 4 * stat("frost_slime_small", "gold_reward")
    if unit == "spider_rider":
        total += stat("frost_archer", "gold_reward")
    return total


HEAD = "; AUTO-GENERATED by tools/cave/gen_waves.py. Edit the script, not this file.\n"


def write_script(entries: list, path: Path, head: str, uid: str = "", rows: dict | None = None) -> None:
    rows = rows or read_source()[1]
    ids = ", ".join(f'&"{e[1]}"' for e in entries)
    text = (
        '[gd_resource type="Resource" script_class="WaveScript" format=3' + uid + ']\n' + head
        + '\n[ext_resource type="Script" path="res://common/wave_script.gd" id="1_script"]\n'
        + '\n[resource]\nscript = ExtResource("1_script")\n'
        + f"wave_of_entry = PackedInt32Array({', '.join(str(e[0]) for e in entries)})\n"
        + f"enemy_ids = Array[StringName]([{ids}])\n"
        + f"counts = PackedInt32Array({', '.join(str(e[2]) for e in entries)})\n"
        + f"escorts = PackedByteArray({', '.join(str(e[3]) for e in entries)})\n"
        + "".join(rows[name] + "\n" for name in ROWS)
    )
    path.write_text(text, encoding="utf-8", newline="\n")


def write_table() -> None:
    """Every type the cave can put on the field, so the spawner can look its data up."""
    first = {}
    for wave, types in WAVES.items():
        for unit in types:
            first.setdefault(unit, wave)
    first.update({"frost_slime_medium": first["frost_slime"], "frost_slime_small": first["frost_slime"]})
    tiers = {unit: "A" if toughness(unit) >= 200 else "B" if toughness(unit) >= 80 else "C" for unit in first}
    text = ('[gd_resource type="Resource" script_class="WaveTable" format=3]\n' + HEAD
            + '\n[ext_resource type="Script" path="res://common/wave_table.gd" id="1_table"]\n'
            + '[ext_resource type="Script" path="res://common/wave_group.gd" id="2_group"]\n')
    for unit in first:
        text += f'[ext_resource type="Resource" path="res://data/enemies/{unit}.tres" id="e_{unit}"]\n'
    for unit, wave in first.items():
        text += (f'\n[sub_resource type="Resource" id="g_{unit}"]\nscript = ExtResource("2_group")\n'
                 f'enemy = ExtResource("e_{unit}")\nmin_wave = {wave}\ntier = &"{tiers[unit]}"\n')
    refs = ", ".join(f'SubResource("g_{unit}")' for unit in first)
    text += ('\n[resource]\nscript = ExtResource("1_table")\n'
             f'groups = Array[ExtResource("2_group")]([{refs}])\n')
    (OUT / "cave_wave_table.tres").write_text(text, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    main()

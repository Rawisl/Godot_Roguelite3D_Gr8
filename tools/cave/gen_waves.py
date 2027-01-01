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
# The units of each wave, written as they are meant (the game sends ScaleConfig.enemy_count_mult times as many).
# Each block of three waves leans on one kind of monster with a plain weakness, and the next block on another; the
# last wave of a block shows one or two of what comes next. Grunts are miners, archers frost archers, the suicide squad
# bombers, the undead ice bones, the riders spiders, the assassins bats, knights and captains jade guards and armour,
# snipers mages, brutes trolls. Five types a wave at most, and no wave sends more than MOST_UNITS (model.fit_units).
# The chapters' events are in levels/cave/cave_events.gd.
WAVES = {
    # The cave mouth: a swarm of miners.
    1: {"bone_miner": 10},
    2: {"bone_miner": 13, "ice_spider": 2},
    3: {"bone_miner": 14, "ice_spider": 3, "frost_archer": 2},
    # The spiders' nest: a rush of spiders and bats.
    4: {"ice_spider": 9, "ice_bat": 3, "ice_bones": 3, "bone_miner": 2},
    5: {"ice_spider": 12, "ice_bones": 4, "spider_rider": 1, "bone_miner": 2},
    6: {"ice_spider": 11, "ice_bat": 4, "ice_bones": 4, "frost_mage": 1},
    # The shooting gallery: archers, mages and riders.
    7: {"frost_archer": 6, "frost_mage": 2, "spider_rider": 2, "bone_miner": 9},
    8: {"frost_archer": 6, "frost_mage": 4, "ice_bat": 3, "spider_rider": 2, "bone_miner": 5},
    9: {"frost_archer": 6, "frost_mage": 4, "spider_rider": 3, "bone_miner": 6, "frost_slime": 1},
    # The blasting pit: what hurts as it dies.
    10: {"frost_slime": 3, "bone_bomber": 5, "bone_miner": 7, "jade_guard": 1},
    11: {"frost_slime": 3, "bone_bomber": 4, "ice_bones": 5, "jade_guard": 2, "bone_miner": 2},
    12: {"frost_slime": 4, "bone_bomber": 6, "ice_bones": 6, "jade_guard": 1, "haunted_armour": 1},
    # The guard post: armour and shields.
    13: {"jade_guard": 5, "haunted_armour": 3, "frost_archer": 3, "bone_miner": 8},
    14: {"jade_guard": 5, "haunted_armour": 4, "ice_bat": 4, "snow_troll": 1, "bone_miner": 6},
    15: {"jade_guard": 5, "haunted_armour": 5, "frost_mage": 2, "fallen_barbarian": 1, "bone_miner": 7},
    # The bottom of the abyss: trolls and barbarians.
    16: {"snow_troll": 3, "fallen_barbarian": 3, "ice_bones": 7, "bone_miner": 8},
    17: {"snow_troll": 4, "fallen_barbarian": 4, "spider_rider": 2, "ice_bones": 10},
    18: {"snow_troll": 4, "fallen_barbarian": 6, "haunted_armour": 2, "frost_mage": 2, "bone_miner": 7},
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


# Every plain wave's count times DENSITY; the archers and the riders are held to their caps.
DENSITY = 1.0
CAPS = {"frost_archer": 6, "spider_rider": 3}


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


# Gold and XP the roster before this one paid on each wave at 1x, children and dropped riders counted: the script's
# gold_share and xp_share keep a wave worth that much.
PAID = [(90, 10), (96, 14), (126, 20), (147, 27), (202, 40), (239, 51), (253, 52), (299, 58), (281, 64), (344, 66), (281, 66), (308, 72), (347, 73), (348, 80), (439, 94), (438, 95), (337, 79), (392, 95)]


def xp_paid(unit: str) -> float:
    worth = xp(unit)
    if unit == "frost_slime":
        worth += 2 * xp("frost_slime_medium") + 4 * xp("frost_slime_small")
    if unit == "spider_rider":
        worth += xp("frost_archer")
    return worth


def shares(entries: list, paid: list) -> dict:
    """The gold_share and xp_share rows that leave each wave paying what it paid before."""
    rows = {"gold_share": [], "xp_share": []}
    for wave, (old_gold, old_xp) in enumerate(paid, 1):
        counts = [(unit, n) for at, unit, n, _ in entries if at == wave]
        rows["gold_share"].append(round(old_gold / sum(n * gold(unit) for unit, n in counts), 4))
        rows["xp_share"].append(round(old_xp / sum(n * xp_paid(unit) for unit, n in counts), 4))
    return rows


def total(counts: dict, worth) -> float:
    return sum(n * worth(unit) for unit, n in counts.items())


def xp(unit: str) -> float:
    return stat(unit, "xp_value") or 1


def main() -> None:
    entries = fitted({wave: denser(counts) for wave, counts in WAVES.items()}, EVENT_UNITS)
    write_script(entries, OUT / "cave_wave_script.tres", HEAD, rows=own_rows(), paid=PAID)
    write_table()


def gold(unit: str) -> float:
    total = stat(unit, "gold_reward")
    if unit == "frost_slime":
        total += 2 * stat("frost_slime_medium", "gold_reward") + 4 * stat("frost_slime_small", "gold_reward")
    if unit == "spider_rider":
        total += stat("frost_archer", "gold_reward")
    return total


HEAD = "; AUTO-GENERATED by tools/cave/gen_waves.py. Edit the script, not this file.\n"


def write_script(entries: list, path: Path, head: str, uid: str = "", rows: dict | None = None,
        paid: list | None = None) -> None:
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
    for name, values in (shares(entries, paid) if paid else {}).items():
        text += f"{name} = PackedFloat32Array({', '.join(map(str, values))})\n"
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

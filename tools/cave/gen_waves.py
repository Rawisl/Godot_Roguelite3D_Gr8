"""Writes the cave mode's waves (levels/cave/waves/) from the run's own WaveScript.

Each cave wave carries as much health as the same wave of data/waves/wave_script.tres, the one the
endless mode plays, and uses its HP, damage, speed and duration rows and its bosses. Run again after
the campaign numbers move:  python tools/cave/gen_waves.py
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENEMIES = ROOT / "data" / "enemies"
SOURCE = ROOT / "data" / "waves" / "wave_script.tres"
OUT = ROOT / "levels" / "cave" / "waves"

BOSSES = ("bulwark", "skeletal_centipede")
# The cave sends a boss of its own on each boss wave.
CAVE_BOSS = {5: "cave_jailer", 10: "ice_golem", 15: "cave_shield", 20: "cave_crystal", 25: "cave_priest",
             30: "cave_abyss"}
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
# two or three at a time. A boss wave sends at most four units with its boss
# (GameConfig.boss_escort_count). The chapters' events are in levels/cave/cave_events.gd.
WAVES = {
    # The cave mouth.
    1: {"bone_miner": 8},
    2: {"bone_miner": 6, "ice_spider": 2},
    3: {"bone_miner": 5, "ice_spider": 2, "frost_archer": 1},
    4: {"bone_miner": 6, "frost_archer": 2, "ice_spider": 2},
    5: {"bone_miner": 2, "frost_archer": 1, "ice_spider": 1},
    # The spiders' nest: bones that freeze while spiders close round.
    6: {"ice_bones": 3, "bone_miner": 4, "ice_spider": 2, "frost_archer": 2},
    7: {"ice_bat": 3, "ice_bones": 3, "bone_miner": 4, "frost_archer": 2},
    8: {"spider_rider": 1, "ice_bones": 3, "ice_spider": 3, "bone_miner": 4, "frost_archer": 2},
    9: {"spider_rider": 1, "ice_bones": 4, "ice_spider": 4, "bone_miner": 4, "frost_archer": 3},
    10: {"ice_bones": 2, "ice_spider": 1, "frost_archer": 1},
    # The shield company: armour walks in front of mages and archers.
    11: {"haunted_armour": 1, "frost_archer": 3, "bone_miner": 6, "ice_bones": 3, "ice_spider": 2},
    12: {"jade_guard": 1, "frost_mage": 1, "frost_archer": 3, "bone_miner": 7, "ice_bones": 4},
    13: {"haunted_armour": 2, "frost_mage": 1, "ice_bat": 4, "bone_miner": 5, "frost_archer": 2},
    14: {"jade_guard": 2, "frost_archer": 4, "bone_miner": 8, "frost_mage": 1, "ice_bones": 4},
    15: {"haunted_armour": 1, "frost_archer": 2, "bone_miner": 1},
    # The blasting pit: slimes slow, bombers come in.
    16: {"frost_slime": 1, "bone_bomber": 2, "bone_miner": 6, "frost_archer": 3, "ice_bones": 2},
    17: {"frost_slime": 1, "bone_bomber": 3, "ice_bat": 3, "bone_miner": 6, "frost_archer": 3},
    18: {"frost_slime": 2, "bone_bomber": 3, "ice_bones": 5, "frost_archer": 3},
    19: {"frost_slime": 1, "bone_bomber": 2, "bone_miner": 8, "frost_archer": 4, "jade_guard": 1},
    20: {"bone_miner": 2, "bone_bomber": 1, "jade_guard": 1},
    # The hunt.
    21: {"snow_troll": 1, "fallen_barbarian": 2, "bone_miner": 8, "frost_archer": 4, "frost_mage": 1},
    22: {"fallen_barbarian": 3, "frost_mage": 2, "bone_miner": 8, "frost_archer": 4, "ice_spider": 4},
    23: {"snow_troll": 2, "fallen_barbarian": 3, "ice_bat": 5, "frost_archer": 3},
    24: {"snow_troll": 2, "fallen_barbarian": 3, "spider_rider": 2, "bone_miner": 6, "frost_archer": 3},
    25: {"fallen_barbarian": 1, "ice_spider": 2, "frost_archer": 1},
    # The bottom of the abyss: the earlier companies again.
    26: {"haunted_armour": 2, "frost_mage": 2, "ice_bones": 9, "frost_archer": 4, "bone_miner": 8},
    27: {"jade_guard": 3, "ice_bat": 4, "spider_rider": 2, "ice_bones": 7, "bone_miner": 8},
    28: {"snow_troll": 2, "frost_slime": 1, "bone_miner": 10, "frost_archer": 4, "fallen_barbarian": 2},
    29: {"fallen_barbarian": 4, "spider_rider": 3, "frost_mage": 2, "bone_miner": 9, "ice_spider": 4},
    30: {"ice_bones": 2, "frost_mage": 1, "fallen_barbarian": 1},
}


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


def read_source():
    text = SOURCE.read_text(encoding="utf-8")
    waves = packed(text, "wave_of_entry")
    ids = re.findall(r'&"(\w+)"', re.search(r"^enemy_ids = .*$", text, re.M).group(0))
    counts = packed(text, "counts")
    escorts = packed(text, "escorts")
    rows = {name: re.search(rf"^{name} = .*$", text, re.M).group(0) for name in ROWS}
    return list(zip(waves, ids, counts, escorts)), rows


# Every plain wave's count times DENSITY (playtest: the hand counts above cleared too easily), the
# archers and the riders still held to their caps. Boss waves keep their escort as it is.
DENSITY = 1.3
CAPS = {"frost_archer": 4, "spider_rider": 3}


def denser(counts: dict) -> dict:
    return {unit: min(int(n * DENSITY + 0.5), CAPS.get(unit, 999)) for unit, n in counts.items()}


def main() -> None:
    source, rows = read_source()
    entries = []
    print("wave  hp(run)  hp(cave)  units(run/cave)  gold(run/cave)")
    for wave in range(1, 31):
        of_wave = [e for e in source if e[0] == wave]
        bosses = [e for e in of_wave if e[1] in BOSSES]
        plain = [e for e in of_wave if e[1] not in BOSSES]
        budget = sum(c * stat(i, "base_hp") for _, i, c, _ in plain)
        counts = dict(WAVES[wave])
        if not bosses:
            counts = denser(counts)
        for _, _, count, _ in bosses:
            entries.append((wave, CAVE_BOSS[wave], count, 0))
        entries += [(wave, unit, n, 1 if bosses else 0) for unit, n in counts.items()]
        print("%4d  %7d  %8d  %6d/%-6d  %5d/%-5d" % (
            wave, budget, sum(n * toughness(u) for u, n in counts.items()),
            sum(c for _, _, c, _ in plain), sum(counts.values()),
            sum(c * stat(i, "gold_reward") for _, i, c, _ in plain),
            sum(n * gold(u) for u, n in counts.items())))
    write_script(entries, rows)
    write_table()


def gold(unit: str) -> float:
    total = stat(unit, "gold_reward")
    if unit == "frost_slime":
        total += 2 * stat("frost_slime_medium", "gold_reward") + 4 * stat("frost_slime_small", "gold_reward")
    if unit == "spider_rider":
        total += stat("frost_archer", "gold_reward")
    return total


HEAD = "; AUTO-GENERATED by tools/cave/gen_waves.py. Edit the script, not this file.\n"


def write_script(entries: list, rows: dict) -> None:
    ids = ", ".join(f'&"{e[1]}"' for e in entries)
    text = (
        '[gd_resource type="Resource" script_class="WaveScript" format=3]\n' + HEAD
        + '\n[ext_resource type="Script" path="res://common/wave_script.gd" id="1_script"]\n'
        + '\n[resource]\nscript = ExtResource("1_script")\n'
        + f"wave_of_entry = PackedInt32Array({', '.join(str(e[0]) for e in entries)})\n"
        + f"enemy_ids = Array[StringName]([{ids}])\n"
        + f"counts = PackedInt32Array({', '.join(str(e[2]) for e in entries)})\n"
        + f"escorts = PackedByteArray({', '.join(str(e[3]) for e in entries)})\n"
        + "".join(rows[name] + "\n" for name in ROWS)
    )
    (OUT / "cave_wave_script.tres").write_text(text, encoding="utf-8", newline="\n")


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

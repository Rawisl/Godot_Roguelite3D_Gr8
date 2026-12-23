"""Writes the inferno mode's waves (levels/inferno/waves/) from the run's own WaveScript.

The inferno is the third map, so it is played with what two maps of prestige have bought. Its waves
carry about as much health as the cave's (tools/cave/gen_waves.py) in fewer, tougher bodies, and the
mode's own health factor on top makes it the harder map (data/config/game_modes/inferno.tres). Damage,
speed and structure rows are the campaign's, as the cave's are; a wave takes PACE times as long to
come out. Run again after any of those
numbers move:  python tools/inferno/gen_waves.py
"""
import importlib.util
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENEMIES = ROOT / "data" / "enemies"
OUT = ROOT / "levels" / "inferno" / "waves"

_spec = importlib.util.spec_from_file_location("cave_waves", ROOT / "tools" / "cave" / "gen_waves.py")
cave = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cave)

# The inferno has no bosses of its own yet: the campaign's stand in on the boss waves. Whoever makes
# the inferno's six puts their ids here and their scenes in levels/inferno/inferno_game.gd.
BOSSES = {5: "bulwark", 10: "skeletal_centipede", 15: "bulwark", 20: "skeletal_centipede",
          25: "bulwark", 30: "skeletal_centipede"}

# Health a unit really takes to put down, over its base_hp: the wolf's two ash shades soak blows, the
# wasp is out of reach between dives, the elementals mend or ward, the basalt golem's armour turns four
# fifths of a blow until it is cracked.
TOUGHNESS = {
    "ash_wolf": 120, "ember_wasp": 90, "magma_crab": 200, "flame_elemental": 220,
    "crimson_elemental": 300, "lava_elemental": 520, "basalt_golem": 800,
}

# Units of each wave as written; a plain wave comes out ScaleConfig.enemy_count_mult (1.4) times as
# large, the cave's too.
#
# A monster has to be read before the next one turns up: each new one comes in small numbers with
# only the plain ones it is easy to fight beside (slimes, spiders), the next plain wave or two bring
# it back among monsters already met, and only then does another arrive. Three types a wave until
# wave 11, four after; the wave that brings a new one is the lighter of the pair. A boss wave sends
# at most four units with its boss (GameConfig.boss_escort_count). From wave 7 on a plain wave also
# needs monsters that can be set to work on a stone thrower (not slimes, beetles or wasps).
WAVES = {
    # 1-5, ashfall: slimes (1), spiders in pairs (2), the wolf and its ash shades (4).
    1: {"fire_slime": 11},
    2: {"cinder_spider": 4, "fire_slime": 9},
    3: {"cinder_spider": 6, "fire_slime": 9},
    4: {"ash_wolf": 2, "fire_slime": 10, "cinder_spider": 2},
    5: {"ash_wolf": 1, "cinder_spider": 1, "fire_slime": 2},
    # 6-10, the slag carts: beetles (6), wasps (8).
    6: {"cinder_beetle": 2, "fire_slime": 9, "cinder_spider": 6},
    7: {"cinder_beetle": 3, "ash_wolf": 3, "fire_slime": 10},
    8: {"ember_wasp": 2, "fire_slime": 12, "cinder_spider": 8},
    9: {"ember_wasp": 4, "cinder_spider": 8, "fire_slime": 12},
    10: {"ember_wasp": 1, "cinder_spider": 2, "fire_slime": 1},
    # 11-15, claws and spores: the spore fiend (11), the crab (13).
    11: {"spore_fiend": 2, "fire_slime": 15, "cinder_spider": 8},
    12: {"spore_fiend": 3, "ash_wolf": 3, "cinder_beetle": 3, "fire_slime": 10},
    13: {"magma_crab": 3, "fire_slime": 12, "cinder_spider": 6},
    14: {"magma_crab": 4, "spore_fiend": 2, "ash_wolf": 3, "fire_slime": 11},
    15: {"magma_crab": 2, "cinder_spider": 2},
    # 16-20, the furnace: the fire that feeds its own (16), the golem's fists (18).
    16: {"flame_elemental": 1, "magma_crab": 2, "fire_slime": 12, "cinder_spider": 6},
    17: {"flame_elemental": 2, "magma_crab": 2, "cinder_spider": 8, "fire_slime": 10},
    18: {"ember_golem": 2, "ash_wolf": 3, "fire_slime": 10, "cinder_spider": 6},
    19: {"ember_golem": 2, "flame_elemental": 1, "cinder_spider": 6, "fire_slime": 12},
    20: {"ember_golem": 1, "fire_slime": 2},
    # 21-25, the champions: the one that swells on the dead (21), the one that splits the ground (23).
    21: {"crimson_elemental": 1, "magma_crab": 2, "fire_slime": 14, "cinder_spider": 8},
    22: {"crimson_elemental": 2, "ember_golem": 3, "ash_wolf": 4, "fire_slime": 12},
    23: {"fire_golem": 2, "magma_crab": 3, "fire_slime": 12, "cinder_spider": 6},
    24: {"fire_golem": 3, "crimson_elemental": 2, "flame_elemental": 2, "fire_slime": 16},
    25: {"ember_golem": 1, "cinder_spider": 2},
    # 26-30, the field they lost: the duel in the ring of fire (26), the stone only the throwers
    # split (28).
    26: {"lava_elemental": 1, "magma_crab": 3, "fire_slime": 18, "cinder_spider": 10},
    27: {"lava_elemental": 2, "ember_golem": 3, "ash_wolf": 5, "fire_slime": 14},
    28: {"basalt_golem": 1, "ash_wolf": 4, "fire_slime": 16, "cinder_spider": 10},
    29: {"basalt_golem": 1, "lava_elemental": 1, "fire_golem": 3, "fire_slime": 14},
    30: {"crimson_elemental": 1, "ash_wolf": 1, "fire_slime": 2},
}

# A wave comes out over longer than the campaign's: its groups arrive further apart, so one is being
# dealt with before the next is on top of it.
PACE = 1.35
ONE_BY_ONE = {"crimson_elemental"}


def toughness(unit: str) -> float:
    return TOUGHNESS.get(unit, cave.stat(unit, "base_hp"))


def cave_wave(wave: int, plain_boss_free: bool) -> tuple:
    """(health, gold) of the same wave of the cave, to hold this one against."""
    counts = cave.WAVES[wave]
    if plain_boss_free:
        counts = cave.denser(counts)
    return (sum(n * cave.toughness(u) for u, n in counts.items()), sum(n * cave.gold(u) for u, n in counts.items()))


def main() -> None:
    _, rows = cave.read_source()
    head, body = rows["spawn_duration"].split("(", 1)
    seconds = [round(float(v) * PACE, 1) for v in body.rstrip(")").split(", ")]
    rows["spawn_duration"] = "%s(%s)" % (head, ", ".join("%g" % v for v in seconds))
    entries = []
    total = [0.0, 0.0, 0.0, 0.0]
    print("wave  hp(cave)  hp(inferno)  ratio  units  gold(cave/inferno)")
    for wave in range(1, 31):
        counts = WAVES[wave]
        boss = BOSSES.get(wave)
        if boss:
            entries.append((wave, boss, 1, 0))
        for unit, n in counts.items():
            # A wave sends about 1.4 times what a row lists, rounded row by row: rows of one keep the
            # count as written, so these come two at most, one to each trench.
            rows_of = [1] * n if unit in ONE_BY_ONE else [n]
            entries += [(wave, unit, each, 1 if boss else 0) for each in rows_of]
        hp = sum(n * toughness(u) for u, n in counts.items())
        gold = sum(n * cave.stat(u, "gold_reward") for u, n in counts.items())
        other_hp, other_gold = cave_wave(wave, not boss)
        total = [total[0] + other_hp, total[1] + hp, total[2] + other_gold, total[3] + gold]
        print("%3d%s  %8d  %11d  %5.2f  %5d  %6d/%-6d" % (
            wave, "B" if boss else " ", other_hp, hp, hp / other_hp, sum(counts.values()), other_gold, gold))
    print("all    %8d  %11d  %5.2f         %6d/%-6d" % (total[0], total[1], total[1] / total[0], total[2], total[3]))
    write_script(entries, rows)
    write_table()


HEAD = "; AUTO-GENERATED by tools/inferno/gen_waves.py. Edit the script, not this file.\n"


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
        + "".join(rows[name] + "\n" for name in cave.ROWS)
    )
    (OUT / "inferno_wave_script.tres").write_text(text, encoding="utf-8", newline="\n")


def write_table() -> None:
    """Every type the inferno can put on the field, so the spawner can look its data up."""
    first = {}
    for wave, types in WAVES.items():
        for unit in types:
            first.setdefault(unit, wave)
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
    (OUT / "inferno_wave_table.tres").write_text(text, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    main()

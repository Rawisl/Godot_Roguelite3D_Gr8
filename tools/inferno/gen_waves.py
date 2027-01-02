"""Writes the inferno mode's waves (levels/inferno/waves/).

The inferno is the third map, so it is played with what two maps of prestige have bought. Its waves carry about
as much health as the campaign's to the cave's in fewer, tougher bodies, and the mode's own health factor on top
makes it the harder map (data/config/game_modes/inferno.tres). The HP, damage, speed and duration rows are those
of the cave's script: the campaign's late waves were made softer for the first map only. Bosses are drawn for each
run (BossSchedule). Run again after the cave's numbers move:  python tools/inferno/gen_waves.py
"""
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ENEMIES = ROOT / "data" / "enemies"
OUT = ROOT / "levels" / "inferno" / "waves"

_spec = importlib.util.spec_from_file_location("cave_waves", ROOT / "tools" / "cave" / "gen_waves.py")
cave = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cave)
# Its rows, and the wave each one is printed next to, are the cave's.
cave.SOURCE = cave.OUT / "cave_wave_script.tres"

# Health a unit really takes to put down, over its base_hp: the wolf's two ash shades soak blows, the
# wasp is out of reach between dives, the elementals mend or ward, the basalt golem's armour turns four
# fifths of a blow until it is cracked.
TOUGHNESS = {
    "ash_wolf": 120, "ember_wasp": 90, "magma_crab": 200, "flame_elemental": 220,
    "crimson_elemental": 300, "lava_elemental": 520, "basalt_golem": 800,
}

# Units of each wave as written; the game sends ScaleConfig.enemy_count_mult (1.4) times as many, and never
# more than MOST_UNITS of the cave's generator (model.fit_units). A boss can come on any wave from 3 to 15, drawn for
# each run, and brings the units of its wave with it: every row has to stand as a plain wave too.
#
# Each block of three waves leans on one kind of monster with a plain weakness, and the next block on another; the
# last wave of a block shows one or two of what comes next. Five types a wave at most. From wave 5 on every wave has
# monsters that can be set to work on a stone thrower (not slimes, beetles or wasps).
WAVES = {
    # Ashfall: a swarm of fire slimes.
    1: {"fire_slime": 14},
    2: {"fire_slime": 14, "cinder_spider": 3},
    3: {"fire_slime": 14, "cinder_spider": 4, "ash_wolf": 1},
    # The slag carts: a rush of wolves, spiders and wasps.
    4: {"ash_wolf": 4, "cinder_spider": 9, "fire_slime": 5},
    5: {"ash_wolf": 5, "cinder_spider": 8, "ember_wasp": 2, "fire_slime": 4},
    6: {"ash_wolf": 6, "ember_wasp": 4, "cinder_spider": 7, "cinder_beetle": 2},
    # The shell line: beetles and crabs.
    7: {"cinder_beetle": 6, "magma_crab": 2, "cinder_spider": 5, "fire_slime": 6},
    8: {"cinder_beetle": 6, "magma_crab": 4, "fire_slime": 8, "spore_fiend": 2},
    9: {"cinder_beetle": 5, "magma_crab": 6, "spore_fiend": 2, "fire_slime": 5, "flame_elemental": 1},
    # The spore beds: what shoots from afar.
    10: {"flame_elemental": 3, "spore_fiend": 7, "ash_wolf": 3, "fire_slime": 7},
    11: {"flame_elemental": 4, "spore_fiend": 7, "cinder_spider": 6, "ember_golem": 1},
    12: {"flame_elemental": 5, "spore_fiend": 7, "ember_golem": 2, "fire_slime": 6},
    # The hunt: wolves and wasps again, at a run.
    13: {"ash_wolf": 9, "ember_wasp": 6, "crimson_elemental": 1, "ember_golem": 3},
    14: {"ash_wolf": 9, "ember_wasp": 6, "crimson_elemental": 2, "ember_golem": 2},
    15: {"ash_wolf": 10, "ember_wasp": 7, "crimson_elemental": 1, "fire_golem": 1},
    # The field they lost: golems and lava warriors.
    16: {"lava_elemental": 1, "ember_golem": 5, "fire_golem": 1, "magma_crab": 3, "fire_slime": 8},
    17: {"basalt_golem": 1, "ember_golem": 5, "fire_golem": 2, "cinder_spider": 10},
    18: {"basalt_golem": 1, "lava_elemental": 1, "fire_golem": 3, "ember_golem": 4, "cinder_spider": 10},
}

# The two siege wagons a wave can have count against MOST_UNITS too (siege_director.gd).
EVENT_UNITS = {wave: 2 for wave in range(3, 19)}
# Rows of one keep the count as written, so these come two at most, one to each trench. Two of them only on a
# wave that always has both trenches (ScaleConfig.wave_lanes): 9 to 14.
ONE_BY_ONE = {"crimson_elemental"}


# Gold and XP the roster before this one paid on each wave at 1x, children and dropped riders counted: the script's
# gold_share and xp_share keep a wave worth that much.
PAID = [(60, 12), (77, 17), (91, 21), (124, 30), (147, 36), (156, 37), (176, 44), (210, 52), (258, 62), (242, 57), (274, 69), (290, 70), (299, 71), (268, 64), (316, 77), (320, 74), (320, 77), (356, 87)]


def toughness(unit: str) -> float:
    return TOUGHNESS.get(unit, cave.stat(unit, "base_hp"))


def main() -> None:
    entries = []
    for wave, unit, n, escort in cave.fitted(WAVES, EVENT_UNITS, toughness, lambda u: cave.stat(u, "gold_reward")):
        entries += [(wave, unit, 1, escort)] * n if unit in ONE_BY_ONE else [(wave, unit, n, escort)]
    cave.write_script(entries, OUT / "inferno_wave_script.tres", HEAD, paid=PAID)
    write_table()


HEAD = "; AUTO-GENERATED by tools/inferno/gen_waves.py. Edit the script, not this file.\n"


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

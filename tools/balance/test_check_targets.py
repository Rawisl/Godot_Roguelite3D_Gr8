from pathlib import Path
import re
import shutil
import tempfile
import unittest

import openpyxl

import check_targets
import generate


class CheckTargetsTests(unittest.TestCase):
    """Each test breaks one number in a copy of the project files and expects the checker to name it."""

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        shutil.copytree(generate.ROOT / "data", self.root / "data")
        (self.root / "autoload").mkdir()
        shutil.copy(generate.ROOT / "autoload" / "game_config.gd", self.root / "autoload" / "game_config.gd")
        (self.root / "balance").mkdir()
        shutil.copy(generate.XLSX, self.root / "balance" / "balance.xlsx")

    def tearDown(self):
        self.tmp.cleanup()

    def edit(self, relative: str, pattern: str, replace) -> None:
        path = self.root / relative
        text = path.read_text(encoding="utf-8")
        new, count = re.subn(pattern, replace, text, count=1, flags=re.M)
        self.assertEqual(count, 1, f"{relative}: {pattern}")
        path.write_text(new, encoding="utf-8")

    def edit_array(self, relative: str, name: str, index: int, change) -> None:
        def swap(match):
            values = [part.strip() for part in match.group(2).split(",")]
            values[index] = change(values[index])
            return f"{match.group(1)}{', '.join(values)})"
        self.edit(relative, rf"^({name} = Packed\w+Array\()([^)]*)\)", swap)

    def forget_hand_set_waves(self) -> None:
        """Holds every wave to the difficulty curve again."""
        path = self.root / "balance" / "balance.xlsx"
        book = openpyxl.load_workbook(path)
        del book["target_units"]
        book.save(path)
        book.close()

    def assert_error(self, *words: str) -> None:
        errors = check_targets.check(self.root)
        joined = "\n".join(errors)
        self.assertTrue(errors, "expected an error")
        for word in words:
            self.assertIn(word, joined)

    def test_clean_tree_passes(self):
        self.assertEqual(check_targets.check(self.root), [])

    def test_every_damage_field_under_cap(self):
        self.edit("data/enemies/captain.tres", r"^explode_damage = (\d+)", lambda m: f"explode_damage = {int(m.group(1)) + 5}")
        self.assert_error("captain", "explode_damage")

    def test_group_spread(self):
        self.edit("data/enemies/sniper.tres", r"^base_hp = \d+", "base_hp = 70")
        self.assert_error("sniper", "group B")

    def test_hits_to_kill(self):
        self.edit_array("data/waves/wave_script.tres", "hp_mult", -1, lambda v: str(round(float(v) * 1.5, 4)))
        self.assert_error("wave 18", "hits")

    def test_reroll_cap(self):
        self.edit_array("data/config/reward_config.tres", "reroll_prices", 3, lambda v: "250")
        self.assert_error("reroll", "250")

    def test_reroll_levels(self):
        self.edit_array("data/config/reward_config.tres", "reroll_levels", 1, lambda v: "25")
        self.assert_error("reroll_levels")

    def test_rarity_gates(self):
        self.edit("data/config/reward_config.tres", r"PackedFloat32Array\(100, 0, 0, 0\)",
                  "PackedFloat32Array(90, 10, 0, 0)")
        self.assert_error("rarity", "B")

    def test_level_cap(self):
        self.edit("data/config/meta_shop/cmd_level_cap.tres", r"^effect_base = .*$", "effect_base = 45.0")
        self.assert_error("level cap", "45")

    def test_gold_points(self):
        self.edit("autoload/game_config.gd", r"^(@export var gold_wave_points: PackedInt32Array = )PackedInt32Array\(\)",
                  r"\1PackedInt32Array([1, 30])")
        self.assert_error("gold_wave_points")

    def test_boss_time(self):
        self.edit("autoload/game_config.gd", r"^(@export var boss_hp_scale: Array\[float\] = \[(?:[\d.]+, ){2})([\d.]+)",
                  lambda m: f"{m.group(1)}{round(float(m.group(2)) * 1.2, 4)}")
        self.assert_error("wave 3", "boss")

    def test_boss_hit_cap(self):
        self.edit("autoload/game_config.gd", r"^(@export var boss_dmg_scale: Array\[float\] = \[(?:[\d.]+, ){2})([\d.]+)",
                  lambda m: f"{m.group(1)}{round(float(m.group(2)) * 1.2, 4)}")
        self.assert_error("wave 3", "strongest boss hit")

    def test_skill_rank_cooldown(self):
        self.edit_array("data/config/reward_config.tres", "tier_cooldowns", 0, lambda v: "5")
        self.assert_error("tier_cooldowns")

    def test_skill_damage_per_second(self):
        self.edit("data/skills/ground_pound.tres", r'^(&"damage": PackedFloat32Array\()(\d+)', r"\g<1>400")
        self.assert_error("skill ground_pound C:", "damage per second")

    def test_skill_area(self):
        self.edit("data/skills/whirlwind.tres", r'^(&"radius_high": PackedFloat32Array\()(\d+)', r"\g<1>7")
        self.assert_error("skill whirlwind B", "radius 7")

    def test_structure_curve(self):
        self.edit_array("data/waves/wave_script.tres", "structure_dmg_mult", 9, lambda v: str(round(float(v) * 2, 4)))
        self.assert_error("wave 10", "structure")

    def test_level_path(self):
        self.edit_array("data/waves/wave_rewards.tres", "xp_mult", 4, lambda v: str(round(float(v) * 0.2, 4)))
        self.assert_error("wave 5: average player ends at level 17, target 19")

    def test_gold_band(self):
        self.edit_array("data/waves/wave_rewards.tres", "gold_mult", 11, lambda v: str(round(float(v) * 0.5, 4)))
        self.assert_error("wave 12", "gold")

    def test_xp_swing(self):
        # Within a level of the path, but a fall of more than a tenth.
        self.edit_array("data/waves/wave_rewards.tres", "xp_mult", 14, lambda v: str(round(float(v) * 0.9, 4)))
        self.assert_error("wave 15: XP", "below the wave before")

    def test_boss_gold_share(self):
        self.edit("autoload/game_config.gd", r"^(@export var boss_gold_share: float = )[\d.]+", r"\g<1>1.3")
        self.assert_error("boss_gold_share 1.3 leaves the next wave's gold more than 10% below")

    def test_difficulty_of_a_boss_wave(self):
        self.forget_hand_set_waves()
        self.edit("autoload/game_config.gd", r"^(@export var boss_hp_scale: Array\[float\] = \[(?:[\d.]+, ){8})[\d.]+", r"\g<1>2.0")
        self.assert_error("wave 9: with a boss the difficulty")

    def test_gold_of_the_last_wave_counts_its_boss(self):
        # Within a tenth of wave 17 by itself, but the last wave always has a boss and pays its share.
        self.edit_array("data/waves/wave_rewards.tres", "gold_mult", 17, lambda v: str(round(float(v) * 0.96, 4)))
        self.assert_error("wave 18: boss_gold_share 0.95 pays more than 10% below the wave before")

    def test_boss_list_too_short(self):
        self.edit("autoload/game_config.gd", r"^(@export var boss_hp_scale: Array\[float\] = \[(?:[\d.]+, ){13}[\d.]+)[^\]]*", r"\g<1>")
        self.assert_error("boss_hp_scale and boss_dmg_scale have 14 and 18 waves")

    def test_difficulty_of_a_thin_wave(self):
        self.forget_hand_set_waves()
        # The grunts of wave 3.
        self.edit_array("data/waves/wave_script.tres", "counts", 3, lambda v: "1")
        self.assert_error("wave 3: difficulty", "below the wave before")


if __name__ == "__main__":
    unittest.main()

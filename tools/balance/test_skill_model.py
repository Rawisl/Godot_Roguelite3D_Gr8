from contextlib import closing
import unittest

import openpyxl

import generate
import skill_model


class SkillModelTests(unittest.TestCase):
    def setUp(self):
        with closing(openpyxl.load_workbook(generate.XLSX, data_only=True)) as book:
            self.targets = skill_model.read_targets(book)
        self.tiers, self.cooldowns = skill_model.read_reward_tiers()
        self.skills = skill_model.read_skills()

    def _book_with_extra_row(self, level, key):
        """The real sheets with one more whirlwind row, as a paste of old rows leaves behind."""
        book = openpyxl.load_workbook(generate.XLSX, data_only=True)
        self.addCleanup(book.close)
        header = [cell.value for cell in book["skills"][1]]
        row = {"skill_id": "whirlwind", "kind": "ACTIVE", "level": level, "key": key, "modifier": "NONE", "value": 999}
        book["skills"].append([row[column] for column in header])
        return book

    def test_apply_refuses_an_active_row_of_another_level(self):
        with self.assertRaisesRegex(ValueError, "whirlwind.*level 3"):
            skill_model.apply(self._book_with_extra_row(3, "extra"), self.tiers)

    def test_apply_refuses_a_key_given_twice(self):
        with self.assertRaisesRegex(ValueError, "whirlwind.damage.*twice"):
            skill_model.apply(self._book_with_extra_row(1, "damage"), self.tiers)

    def test_cooldown_by_rank(self):
        self.assertEqual(self.cooldowns, [6.0, 7.0, 8.0, 10.0])
        self.assertEqual(self.targets["cooldown"], self.cooldowns)

    def test_high_row_read_on_high_tier(self):
        values = {"damage": [20.0], "damage_high": [25.0], "radius": [4.0]}
        self.assertEqual(skill_model.value(values, "damage", 1, False), 20.0)
        self.assertEqual(skill_model.value(values, "damage", 1, True), 25.0)
        self.assertEqual(skill_model.value(values, "radius", 1, True), 4.0)

    def test_every_rank_meets_its_damage_per_second(self):
        for skill, values in self.skills.items():
            for high in skill_model.tiers_of(skill):
                rank = skill_model.rank_of(skill, self.tiers, high)
                want = self.targets["dps"][rank] * skill_model.target_share(skill, rank)
                got = skill_model.dps(skill, values, 1, high, self.tiers, self.cooldowns)
                self.assertAlmostEqual(got, want, delta=want * self.targets["tolerance"], msg=f"{skill} {high}")

    def test_every_skill_has_one_level(self):
        for skill, values in self.skills.items():
            self.assertTrue(all(len(row) == 1 for row in values.values()), skill)

    def test_areas_grow_with_rank_and_match_inside_one(self):
        radius = self.targets["radius"]
        self.assertGreaterEqual(radius[0], 4.0)
        self.assertTrue(radius[0] < radius[1] < radius[2])
        self.assertTrue(self.targets["width"][0] < self.targets["width"][1] < self.targets["width"][2])
        for skill, values in self.skills.items():
            for high in skill_model.tiers_of(skill):
                rank = skill_model.rank_of(skill, self.tiers, high)
                for key, size in skill_model.area(skill, values, 1, high).items():
                    self.assertAlmostEqual(size, skill_model.area_target(skill, key, rank, self.targets), places=3, msg=f"{skill} {high} {key}")

    def test_fit_scales_one_tier_to_its_rank(self):
        values = {"damage": [100.0], "radius": [3.0]}
        rows = skill_model.fit(values, "vortex_pull", {"vortex_pull": 0}, self.targets)
        busy = skill_model.busy_seconds("vortex_pull", False)
        share, scale = skill_model.TARGET_SHARE["vortex_pull"], skill_model.AREA_SCALE["vortex_pull"]["radius"]
        self.assertEqual(rows["damage"][0], skill_model._round_damage(self.targets["dps"][0] * share * (self.cooldowns[0] + busy)))
        self.assertEqual(rows["damage_high"][0], skill_model._round_damage(self.targets["dps"][1] * share * (self.cooldowns[1] + busy)))
        self.assertAlmostEqual(rows["radius"][0], self.targets["radius"][0] * scale)
        self.assertAlmostEqual(rows["radius_high"][0], self.targets["radius"][1] * scale)

    def test_a_share_or_scale_may_differ_by_rank(self):
        c, b, a, s = range(4)
        self.assertEqual([skill_model.target_share("blade_rain", rank) for rank in (a, s)], [1.0, 0.7])
        self.assertEqual([skill_model.target_share("gravity_well", rank) for rank in (a, s)], [0.6, 0.6])
        reach = self.targets["radius"]
        self.assertAlmostEqual(skill_model.area_target("triple_dash", "radius", b, self.targets), reach[b] * 1.2)
        self.assertAlmostEqual(skill_model.area_target("triple_dash", "radius", a, self.targets), reach[a])

    def test_area_shift_and_scale_move_the_rank_size(self):
        rank = 1
        self.assertAlmostEqual(skill_model.area_target("firebomb", "radius", rank, self.targets), self.targets["radius"][rank] - 0.6)
        self.assertAlmostEqual(skill_model.area_target("sword_wave", "width", rank, self.targets), (self.targets["width"][rank] + 0.6) * 1.35)
        # The slash flies 2.5 m past its range: the whole way is a fifth longer.
        self.assertAlmostEqual(skill_model.area_target("sword_wave", "range", rank, self.targets) + 2.5, (self.targets["range"][rank] + 2.5) * 1.2)
        self.assertAlmostEqual(skill_model.area_target("whirlwind", "radius", rank, self.targets), self.targets["radius"][rank] * 1.3)
        self.assertAlmostEqual(skill_model.area_target("ground_pound", "radius", rank, self.targets), self.targets["radius"][rank])

    def test_single_tier_skills_are_held_at_their_card_rank(self):
        for skill in skill_model.SINGLE_TIER:
            self.assertIn(skill, self.skills, skill)
            self.assertEqual(skill_model.tiers_of(skill), (True,))
            self.assertEqual(skill_model.rank_of(skill, self.tiers, True), self.tiers[skill], skill)
            self.assertFalse([key for key in self.skills[skill] if key.endswith("_high")], skill)

    def test_single_tier_skills_match_the_area_of_their_rank(self):
        radius = self.targets["radius"]
        # Phantom Echo and Arcane Lance have no circle: one repeats the caster's swings, the other flies a line.
        for skill in skill_model.SINGLE_TIER - {"phantom_echo", "arcane_lance"} - skill_model.KEEP_AREA:
            rank = self.tiers[skill]
            self.assertEqual(skill_model.area(skill, self.skills[skill], 1, True)["radius"], radius[rank], skill)

    def test_single_tier_fit_scales_to_its_rank(self):
        values = {"damage": [100.0], "radius": [3.0]}
        rows = skill_model.fit(values, "lightning_strike", {"lightning_strike": 1}, self.targets)
        self.assertEqual(rows["damage"][0], skill_model._round_damage(self.targets["dps"][1] * self.cooldowns[1]))
        self.assertEqual(rows["radius"], [self.targets["radius"][1]])
        self.assertNotIn("damage_high", rows)

    def test_ground_pound_high_tier_keeps_the_low_slam(self):
        values = {"damage": [100.0], "damage_high": [500.0],
                  "wave_damage": [1.0], "radius": [3.0]}
        rows = skill_model.fit(values, "ground_pound", {"ground_pound": 0}, self.targets)
        self.assertNotIn("damage_high", rows)
        slam = rows["damage"]
        self.assertEqual(slam[0], skill_model._round_damage(self.targets["dps"][0] * self.cooldowns[0]))
        want = self.targets["dps"][1] * self.cooldowns[1]
        self.assertAlmostEqual(slam[0] + rows["wave_damage"][0], want, delta=5)

    def test_blade_rain_cycle_waits_for_the_swords(self):
        self.assertAlmostEqual(skill_model.busy_seconds("blade_rain", False), 6.2)
        self.assertAlmostEqual(skill_model.busy_seconds("blade_rain", True), 11.47)


if __name__ == "__main__":
    unittest.main()

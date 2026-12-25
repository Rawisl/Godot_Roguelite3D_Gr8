"""Tests of the report writer tests/wave_bot_export.py on small made-up runs."""

from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests"))

import wave_bot_export as export  # noqa: E402

LAST = export.last_wave()


def run(waves_cleared: int, result: str, left: float = 500.0, **more) -> dict:
    rows = [{"wave": w, "fortress_hp_end": left, "fortress_max_hp": 1000} for w in range(1, max(1, waves_cleared) + 1)]
    return {"mode": "campaign", "result": result, "waves_cleared": waves_cleared, "waves": rows, **more}


class ReportTest(unittest.TestCase):
    def test_a_run_sent_twice_counts_once(self):
        first = run(LAST, "VICTORY", seed=1)
        self.assertEqual(len(export.distinct([first, dict(first), run(LAST, "VICTORY", seed=2)])), 2)

    def test_wins_leave_out_runs_that_cleared_nothing(self):
        players = [run(LAST, "VICTORY"), run(3, "FORTRESS_DESTROYED"), run(0, "ABANDONED")]
        row = export.difficulty_rows("campaign", [], players)[0]
        self.assertEqual(row[-2:], [50.0, 2])

    def test_fortress_health_is_read_at_the_end_of_the_map(self):
        rows = export.difficulty_rows("campaign", [run(LAST, "DONE", 300.0)], [])
        self.assertEqual(rows[3][3:5], [30.0, 1])

    def test_length_counts_won_runs_only(self):
        rows = export.difficulty_rows("campaign", [], [run(LAST, "VICTORY", game_seconds=720.0), run(2, "ABANDONED", game_seconds=60.0)])
        self.assertEqual(rows[4][-2:], [12.0, 1])

    def test_every_mode_has_a_target(self):
        for mode in ("campaign", "endless", "cave", "dark_point", "nightmare"):
            self.assertTrue(export.difficulty_rows(mode, [], []), mode)

    def test_cards_show_how_often_they_are_taken_and_what_they_deal(self):
        rows = export.card_rows([{"cards_offered": {"a:C": 4}, "cards_picked": {"a:C": 1}, "damage_by": {"a:C": 300, "sword": 100},
                                  "casts_by": {"a:C": 3}}])
        self.assertEqual(rows[0], ["a:C", 4, 1, 25.0, 75.0, 3, 100.0])

    def test_sources_are_shares_of_their_part_of_the_map(self):
        head, rows = export.source_rows([{"waves": [{"wave": 1, "fortress_by": {"grunt": 30, "archer": 10}}]}])
        self.assertEqual(rows[0], ["Fortress", "grunt", 75.0])
        self.assertEqual(len(head), 3)


if __name__ == "__main__":
    unittest.main()

"""Offline timing tests; use the same interpreter as Studio's review worker."""
import sys
import unittest
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "assets"))
import studio_lab as lab


class TimingTests(unittest.TestCase):
    def setUp(self):
        self.audio = np.full(32000, .1, dtype=np.float32)
        self.audio[19200:22400] = 0
        self.decoded = {"text": "你好。再见。", "chunks": [
            {"text": "你好。", "timestamp": (0, 1.2)},
            {"text": "再见。", "timestamp": (1.4, 2)},
        ]}
        self.clock = lab.word_clock(self.decoded, 2, {})
        self.parts = ["你好。", "再见。"]

    def plan(self, forced):
        return lab.caption_cuts(self.audio, self.parts, self.decoded["text"], {}, self.clock, forced)

    def test_timed_edits_and_numbers(self):
        self.assertEqual(lab.compare("你好再说", self.decoded["text"], 2, {}, self.clock),
                         ["≈1.70s 说 → 见"])
        self.assertEqual(lab.compare("你好再见吧", self.decoded["text"], 2, {}, self.clock),
                         ["≈2.00s 吧 → ∅"])
        self.assertEqual(lab.compare("二万四千赫兹", "24000Hz", 2, {}), [])
        self.assertEqual(lab.compare("TTS", "提提艾斯", 2, {"TTS": "提提艾斯"}), [])

    def test_word_and_forced_anchors_snap_to_gap(self):
        for forced, method in [([1.18], "dtw"), ([], "words")]:
            plan = self.plan(forced)
            self.assertEqual(plan["cuts"], [1.30])
            self.assertTrue(plan["safe"])
            self.assertEqual(plan["method"], method)

    def test_uncertain_or_stale_matches_do_not_supply_safe_cuts(self):
        self.assertFalse(self.plan([.25])["safe"])
        self.audio[:] = .1
        self.assertFalse(self.plan([1.3])["safe"])
        self.clock = [None] * 4
        self.assertIsNone(self.plan([]))
        self.assertFalse(self.plan([1.3])["safe"])
        self.parts = ["完全不同。", "不一致。"]
        self.assertFalse(self.plan([1.3])["safe"])

    def test_short_missing_caption_cannot_hide_in_a_long_take(self):
        parts = ["firstsentence", "no", "lastsentence"]
        clock = [(0, 1.2)] * 13 + [(1.4, 2)] * 12
        r = lab.caption_cuts(self.audio, parts, "firstsentencelastsentence",
                             {}, clock, [1.2, 1.4])
        self.assertFalse(r and r["safe"])


if __name__ == "__main__":
    unittest.main()

"""Offline timing tests; use the same interpreter as Studio's review worker."""
import sys
import unittest
from unittest.mock import patch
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

    def test_continuity_follows_parent_links_not_role_groups(self):
        rows = [dict(number=i, continued=i not in (0, 4), text="今天天气很好",
                     heard="昨天出了太阳" if i >= 2 else "今天天气很好",
                     vector=np.array([1., 0.] if i < 2 else [0., 1.]),
                     seconds=2, speed=4 if i < 2 else 6, issues=[]) for i in range(5)]
        lab.check_continuity(rows, {})
        self.assertEqual(rows[2]["issues"], [])
        self.assertEqual(rows[3]["issues"], ["consecutive ASR mismatches", "accelerating", "voice drift?"])
        self.assertEqual(rows[4]["issues"], [])

    def test_timed_edits_and_numbers(self):
        self.assertEqual(lab.compare("你好再说", self.decoded["text"], 2, {}, self.clock),
                         ["≈1.70s 说 → 见"])
        self.assertEqual(lab.compare("你好再见吧", self.decoded["text"], 2, {}, self.clock),
                         ["≈2.00s 吧 → ∅"])
        self.assertEqual(lab.compare("二万四千赫兹", "24000Hz", 2, {}), [])
        self.assertEqual(lab.compare("TTS", "提提艾斯", 2, {"TTS": "提提艾斯"}), [])

    def test_diagnostic_positions_and_readings(self):
        cases = [("今天下雨了", "今天雨了", "omission"),
                 ("你好吗", "你好好吗", "repeat"),
                 ("你好吗", "你很好吗", "extra"),
                 ("你好吗", "他好吗", "substitution")]
        for expected, heard, kind in cases:
            findings = []
            lab.compare(expected, heard, 3, {}, findings=findings)
            self.assertEqual([f["kind"] for f in findings], [kind])
            self.assertTrue(0 <= findings[0]["start"] <= findings[0]["end"] <= 3)
        self.assertFalse(lab.compare("TTS 24.5赫兹", "提提艾斯二十四点五Hz", 2, {"TTS": "提提艾斯"}))

    def test_defects_have_playable_positions(self):
        audio = (.04*np.sin(2*np.pi*np.arange(96000)/120)).astype(np.float32)
        audio[24000:60000] = 0
        audio[72000:72040] = -1
        audio[-240:] = .15
        result = lab.metrics(audio)
        points = {f["kind"]: f for f in result["findings"]}
        for key, target in (("silence", 1.5), ("clip", 3), ("tail", 4)):
            self.assertLessEqual(points[key]["start"], target)
            self.assertGreaterEqual(points[key]["end"], target)

    def test_expressive_pitch_alone_is_not_a_defect_and_styles_are_independent(self):
        def sample(path):
            return np.array([int(path)], dtype=np.float32)

        def measures(y):
            i = int(y[0])
            return dict(seconds=3, speed=0, db=-18 if i < 3 else -30, f0=400 if i == 2 else 160,
                        span=6, issues=[], notes=[], findings=[], fingerprint=str(i))

        rows = [dict(path=str(i), role="A", language="zh", style="quiet" if i == 3 else "plain",
                     text="一段文字") for i in range(7)]
        rows[4]["role"] = "B"
        rows[5]["language"] = "ja"
        with patch.object(lab, "read_audio", sample), patch.object(lab, "metrics", measures):
            checked = lab.analyze({"rows": rows})
        self.assertEqual(checked[2]["notes"], ["pitch"])
        self.assertEqual(checked[2]["findings"][0]["note"], True)
        self.assertTrue(all(not row["issues"] for row in checked[:6]))
        self.assertEqual(checked[6]["issues"], ["level"])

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

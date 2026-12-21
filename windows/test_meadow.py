import json
from pathlib import Path
import tempfile
import unittest

from meadow import Meadow, pose
from token_tracker import TokenScanResult


class Checks(unittest.TestCase):
    def test_jobs(self):
        s = Meadow()
        self.assertFalse(s.buy("invite"))
        s.advance(2401)
        self.assertEqual((s.coins, s.progress), (27, 1))
        for item in ["invite", "invite", "exam"]:
            self.assertTrue(s.buy(item))
        self.assertFalse(s.buy("invite"))
        self.assertEqual((s.friends, s.rank, s.coins), (3, 1, 2))
        s.advance(600)
        self.assertEqual(s.coins, 8)
        s.advance(2400)
        self.assertTrue(s.buy("cottage"))
        self.assertFalse(s.buy("cottage"))

    def test_feed(self):
        s = Meadow()
        def scan(day, value):
            s.apply(TokenScanResult(day, value, 0))
        scan("a", 100)
        self.assertEqual(s.totals, [])
        s.tracking = True
        for value in [100000, 200000, 0, 200000]:
            scan("a", value)
        scan("b", 500000)
        self.assertEqual((s.progress, s.riceTokens), (0, 100000))
        scan("b", 1400000)
        self.assertEqual((s.fullness, s.meals), (80, 1))
        scan("b", 31400000)
        self.assertEqual((s.fullness, s.riceTokens), (100, 5000000))
        s.advance(3600)
        self.assertEqual((s.meals, s.riceTokens), (3, 4000000))

    def test_six_tools(self):
        s = Meadow(tracking=True)
        s.apply(TokenScanResult("a", *([0]*6)))
        s.apply(TokenScanResult("a", *([200000]*6)))
        self.assertEqual((s.meals, s.riceTokens), (1, 200000))

    def test_no_tokens(self):
        s = Meadow()
        for _ in range(10):
            s.advance(3600)
        self.assertEqual((s.fullness, s.friends), (0, 1))
        s.feed()
        self.assertEqual((s.fullness, len(s.diary)), (20, 40))

    def test_legacy(self):
        with tempfile.TemporaryDirectory() as tmp:
            f = Path(tmp)/"state.json"
            Meadow(coins=31).save(f)
            data = json.loads(f.read_text(encoding="utf8"))
            for field in ("meals", "fullness", "riceTokens"):
                del data[field]
            f.write_text(json.dumps(data), encoding="utf8")
            s = Meadow.load(f)
            self.assertEqual((s.fullness, s.coins), (60, 31))
            s.feed()
            s.save(f)
            self.assertEqual(Meadow.load(f), s)
            f.write_text("{}", encoding="utf8")
            with self.assertRaises(ValueError):
                Meadow.load(f)

    def test_art(self):
        frames = json.loads(Path(__file__).with_name("frames.json").read_text())
        self.assertEqual(len(frames), 3)
        for i in range(3):
            self.assertEqual(len(frames[i]), 4)
            for tick in range(600):
                x, y, f, flip, text = pose(i, tick, 10, 1024, True)
                self.assertTrue(102 <= x <= 952 and 6 <= y <= 80)
                self.assertEqual(len(frames[i][f]), 400)

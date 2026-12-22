import json
from pathlib import Path
import tempfile
import unittest

from meadow import Meadow
from token_tracker import TokenScanResult


class Checks(unittest.TestCase):
    def test_independent_care(self):
        s = Meadow()
        self.assertFalse(s.tend(1, "pat"))
        s.found, s.friends = ["chiikawa", "hachiware"], 2
        self.assertTrue(s.tend(1, "wash"))
        self.assertFalse(s.tend(1, "wash"))
        s.tend(1, "pat")
        s.tend(1, "pat")
        self.assertEqual([c.love for c in s.care], [0, 3, 0])
        s.tend(1, "nap")
        self.assertFalse(s.tend(1, "pat"))
        self.assertFalse(s.all_sleeping)
        s.advance(60)
        c = s.care[1]
        self.assertEqual((c.energy, c.nap, c.clean), (86, 540, 100))
        self.assertLess(s.care[0].energy, 80)
        s.tend(0, "nap")
        s.tracking = True
        s.riceTokens = 1_000_000
        s.advance(10)
        s.feed()
        self.assertEqual(s.meals, 0)
        s.advance(530)
        self.assertEqual((s.meals, c.nap, s.care[0].nap), (1, 0, 60))
        s.tend(0, "nap")
        self.assertEqual(s.care[0].nap, 0)
        s.tend(1, "pat")
        self.assertEqual(c.love, 4)

    def test_care_save(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/"state.json"
            s = Meadow()
            s.tend(0, "nap")
            s.advance(111)
            s.save(path)
            self.assertEqual(Meadow.load(path).care[0].nap, 489)
            s.care.pop()
            s.save(path)
            with self.assertRaises(ValueError):
                Meadow.load(path)

    def test_roster(self):
        from meadow import choose, resolve, SHEET_IDS
        slots = resolve([], SHEET_IDS)
        self.assertEqual(slots, ["chiikawa", "hachiware", "usagi"])
        slots = choose(slots, 0, "rakko")
        self.assertEqual(resolve(slots, SHEET_IDS), ["rakko", "hachiware", "usagi"])
        self.assertEqual(choose(slots, 0, "usagi"), ["usagi", "hachiware", "rakko"])
        self.assertEqual(resolve([], ["rakko"]), ["rakko", "", ""])

    def test_jobs(self):
        s = Meadow()
        s.advance(2401)
        self.assertEqual((s.coins, s.progress), (12, 1))
        self.assertTrue(s.buy("exam"))
        self.assertFalse(s.buy("exam"))
        self.assertEqual((s.rank, s.coins), (1, 2))
        s.advance(600)
        self.assertEqual(s.coins, 5)
        s.advance(3600)
        self.assertEqual(s.coins, 26)
        self.assertTrue(s.buy("cottage"))
        self.assertFalse(s.buy("cottage"))

    def test_search(self):
        from meadow import SHEET_IDS
        s = Meadow()
        s.advance(600)
        self.assertEqual(s.footprints, 2)
        s.fullness = 0
        s.advance(600)
        self.assertEqual(s.footprints, 3)
        s.footprints, s.coins = 13, 30
        self.assertIsNone(s.welcome(SHEET_IDS))
        s.care[0].love = 10
        self.assertEqual(s.welcome(SHEET_IDS), "hachiware")
        self.assertEqual((s.friends, s.footprints, s.coins, s.quest), (2, 1, 5, (24, 50, 20)))
        for state, available in ((s, SHEET_IDS), (Meadow(), ())):
            for c in state.care:
                c.love = 100
            for _ in range(20):
                state.footprints = state.coins = 999
                state.welcome(available)
            self.assertEqual(state.found, list(SHEET_IDS if available else SHEET_IDS[:3]))
            self.assertIsNone(state.target(available))

    def test_migration(self):
        with tempfile.TemporaryDirectory() as tmp:
            f = Path(tmp)/"state.json"
            for keys, friends, found in ((["momonga", "rakko", "usagi"], 3, ["chiikawa", "momonga", "rakko", "usagi"]),
                                         ([], 2, ["chiikawa", "hachiware"]), (["rakko", "usagi", "shisa"], 1, ["chiikawa", "rakko"])):
                Meadow(characters=keys, friends=friends, coins=9).save(f)
                data = json.loads(f.read_text(encoding="utf8"))
                for key in ("found", "footprints", "theme", "wide"):
                    del data[key]
                f.write_text(json.dumps(data), encoding="utf8")
                s = Meadow.load(f)
                self.assertEqual((s.found, s.friends, s.coins), (found, min(3, len(found)), 9))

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
            for f in range(4):
                self.assertEqual(len(frames[i][f]), 400)

    def test_closet(self):
        from hunt import Hunt
        m = Meadow(found=["chiikawa", "hachiware"], friends=2, coins=109)
        self.assertFalse(m.can_dress("cape") or m.dress(0, "cape") or m.dress(2, "sprout") or m.dress(-1, "sprout"))
        self.assertTrue(m.dress(0, "sprout"))
        self.assertFalse(m.dress(1, "acorn"))
        self.assertEqual((m.coins, m.grass, m.prize), (79, 3, 6))
        m.coins = 280
        self.assertTrue(m.dress(1, "acorn") and m.dress(0, "cape"))
        # One piece each: the cape took the place of the pin, which waits in the closet.
        self.assertEqual(m.wear, ["cape", "acorn", ""])
        self.assertEqual((m.coins, m.grass, m.prize), (0, 5, 12))
        m.dress(1, "cape")
        self.assertEqual(m.wear, ["", "cape", ""])
        m.dress(1, "cape")
        self.assertEqual((m.wear, m.goal), ([""]*3, 600))
        m.dress(0, "cape")
        m.dress(1, "acorn")
        # Work: 5 + 5 + 5 leaves, then a foe that falls 24 seconds early for 12.
        m.advance(1800)
        self.assertEqual((m.jobs, m.coins, m.goal), (3, 15, 576))
        m.progress = 556
        self.assertEqual(m.hunt_left, 20)
        m.advance(19)
        self.assertEqual(m.jobs, 3)
        m.advance(2)
        self.assertEqual((m.jobs, m.coins, m.hunt_left), (4, 27, None))
        self.assertAlmostEqual(m.progress, 1)
        f = Hunt(0, 20, [(500, 90)], 1440, 900)
        self.assertEqual(f.health, 1)
        f.left = 7
        self.assertEqual(f.health, 0.5)
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp)/"state.json"
            m.save(path)
            self.assertEqual(Meadow.load(path), m)
            for closet, wear in ((["crown"], [""]*3), (["cape"], ["cape", "cape", ""]), ([], ["cape", "", ""]), (["cape"], ["cape"]), ("cape", [""]*3), ([[]], [""]*3)):
                bad = json.loads(path.read_text(encoding="utf8")) | {"closet": closet, "wear": wear}
                (Path(tmp)/"bad.json").write_text(json.dumps(bad), encoding="utf8")
                with self.assertRaises(ValueError):
                    Meadow.load(Path(tmp)/"bad.json")

    def test_fit(self):
        """Every cell the app can show knows where the head and neck are."""
        from meadow import SHEET_IDS
        fit = json.loads((Path(__file__).resolve().parent.parent/"assets"/"fit.json").read_text(encoding="utf8"))
        self.assertEqual(set(fit), {*SHEET_IDS, "0", "1", "2"})
        for key in SHEET_IDS:
            for row, count in {0: 6, 1: 8, 2: 8, 3: 4, 4: 5, 5: 8, 7: 6, 9: 8, 10: 8}.items():
                self.assertEqual([len(c) in (5, 6) for c in fit[key]["cells"][str(row)]], [True]*count)
            self.assertEqual((len(fit[key]["hat"]), len(fit[key]["pin"]), len(fit[key]["neck"])), (3, 3, 5))

    def test_hunt(self):
        from hunt import Hunt, order, pose
        from walker import Walker
        self.assertEqual([k[0] for k in order(9, ["rakko"])], ["anoko", "dekatsuyo"])
        self.assertEqual([k[0] for k in order(9, ["anoko"])], ["dekatsuyo"])
        s = Meadow(jobs=3, progress=554)
        self.assertIsNone(s.hunt_left)
        s.progress = 560
        self.assertEqual(s.hunt_left, 40)
        s.jobs = 4
        self.assertIsNone(s.hunt_left)
        for w, h in ((1440, 900), (1440, 172), (300, 172)):
            pals = [Walker(i, w, h) for i in range(3)]
            pals[0].x, pals[0].y, pals[2].x, pals[2].y = w-48, h-116, 48, 8
            f = Hunt(5, 40, [(o.x, o.y) for o in pals], w, h)
            for _ in range(140):
                for i, o in enumerate(pals):
                    o.rush(f.x+f.posts[i][0], f.y+f.posts[i][1], w, h)
            self.assertFalse(any(o.moving for o in pals))
            self.assertEqual([o.x for o in sorted(pals, key=lambda o: o.x)], sorted(o.x for o in pals))
            self.assertTrue(pals[2].x < f.x < pals[0].x)
        f = Hunt(0, 45, [(500, 90), None, (700, 90)], 1440, 900)
        self.assertEqual((f.posts[1], f.x, f.health), (None, 600, 1))
        f.left = 1
        self.assertLess(f.health, 0.1)
        self.assertEqual(f.phase(0, 500), -1)
        f.start = 30
        # Two friends take turns 26 frames apart and nobody jumps across the screen between frames.
        self.assertEqual((f.loop, f.phase(0, 30), f.phase(2, 30), f.phase(2, 56), f.phase(0, 104)), (70, 0, -1, 0, 4))
        steps = [pose(n/10, 0) for n in range(401)]
        for a, b in zip(steps, steps[1:]):
            self.assertTrue(abs(a[0]-b[0]) < 0.05 and abs(a[2]-b[2]) < 12)
        self.assertEqual((pose(15, 0)[0], steps[-1][0], steps[-1][2]), (1, 0, 0))
        self.assertAlmostEqual(pose(12, 0)[0], 0.312)
        self.assertAlmostEqual(pose(24.5, 0)[2], 72.5)

    def test_wander(self):
        from walker import Walker, cell, SPEED
        for w, h in ((1440, 900), (1440, 172), (300, 120)):
            pals = [Walker(i, w, h) for i in range(3)]
            seen = []
            for _ in range(20000):
                for i, one in enumerate(pals):
                    x, y = one.x, one.y
                    one.step(w, h, [(o.x, o.y) for o in pals if o is not one])
                    self.assertTrue(48 <= one.x <= max(49, w-48) and 8 <= one.y <= max(9, h-116))
                    self.assertLessEqual((one.x-x)**2+(one.y-y)**2, SPEED**2+1e-6)
                    seen.append((one.x, one.y, one.dozing))
            if h == 900:
                self.assertGreater(max(y for _, y, _ in seen), 650)
                self.assertLess(min(y for _, y, _ in seen), 100)
            self.assertTrue(any(doze for *_, doze in seen))
        for (dx, dy), want in {(1, 0): (1, None), (-1, 0.5): (2, None), (0, 1): (0, 0), (0, -1): (0, 8),
                               (0.4, 1): (0, 1), (-0.4, 1): (0, 15), (0.4, -1): (0, 7), (-0.4, -1): (0, 9)}.items():
            self.assertEqual(cell(dx, dy), want)

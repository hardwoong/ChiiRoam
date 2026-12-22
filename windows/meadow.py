"""Local state shared with the Swift Meadow Codable format."""
from dataclasses import dataclass, field, asdict
from datetime import datetime
from pathlib import Path
import json
import math

NAMES = ("새싹이", "밤톨이", "꽃송이")
SHEET_IDS = ("chiikawa", "hachiware", "usagi", "rakko", "momonga", "shisa",
             "kurimanju", "furuhonya", "anoko", "dekatsuyo", "siren")
SHEET_NAMES = ("치이카와", "하치와레", "우사기", "랏코", "모몽가", "시사",
               "쿠리만주", "후루혼야", "아노코", "데카츠요", "세이렌")


def resolve(saved, available):
    slots = ["", "", ""]
    order = [key for key in SHEET_IDS if key in available]
    for i, key in enumerate((saved or [])[:3]):
        if key in order and key not in slots:
            slots[i] = key
    for i, key in enumerate(SHEET_IDS[:3]):
        if not slots[i] and key in order and key not in slots:
            slots[i] = key
    for i, key in enumerate(slots):
        if not key:
            slots[i] = next((k for k in order if k not in slots), "")
    return slots


def choose(slots, index, key):
    result = slots.copy()
    if key in result:
        result[result.index(key)] = result[index]
    result[index] = key
    return result


@dataclass
class Care:
    clean: float = 80.0
    energy: float = 80.0
    love: int = 0
    nap: float = 0.0
    cooldown: float = 0.0

    def valid(self):
        return (type(self.love) is int and 0 <= self.love <= 100
                and all(type(v) in (float, int) and 0 <= v <= limit for v, limit in
                        [(self.clean, 100), (self.energy, 100), (self.nap, 600), (self.cooldown, 60)]))

    def feeling(self, belly):
        if self.nap:
            return f"쿨쿨 · {math.ceil(self.nap)}초"
        if belly < 30:
            return "배고파요"
        if self.energy < 30:
            return "졸려요"
        if self.clean < 40:
            return "씻고 싶어요"
        if self.cooldown:
            return "기분 좋아요"
        return "행복해요" if self.love >= 30 else "편안해요"

    def advance(self, dt):
        rest = min(self.nap, dt)
        awake = dt - rest
        self.nap -= rest
        self.cooldown = max(0, self.cooldown-dt)
        self.energy = max(0, min(100, self.energy+rest/10) - awake/180)
        self.clean = max(0, self.clean-awake/240)


@dataclass
class Meadow:
    characters: list[str] = field(default_factory=list)
    care: list[Care] = field(default_factory=lambda: [Care() for _ in NAMES])

    @property
    def all_sleeping(self):
        return all(c.nap for c in self.care[:self.friends])

    def tend(self, index, action):
        if not 0 <= index < self.friends:
            return False
        c = self.care[index]
        if action == "wash" and not c.nap and c.clean <= 99:
            c.clean = 100
            c.love = min(100, c.love + 2)
            message = "거품 목욕을 했어요."
        elif action == "pat" and not c.nap:
            if c.cooldown:
                return True
            c.love = min(100, c.love + 1)
            c.cooldown = 60
            message = "쓰다듬어 주니 기뻐해요."
        elif action == "nap":
            c.nap = 0 if c.nap else 600
            message = "낮잠을 자러 갔어요." if c.nap else "잠에서 깼어요."
        else:
            return False
        self.log(f"{NAMES[index]} · {message}")
        return True

    fullness: float = 60.0
    riceTokens: int = 0
    meals: int = 0
    coins: int = 0
    jobs: int = 0
    rank: int = 0
    friends: int = 1
    house: bool = False
    progress: float = 0.0
    tracking: bool = False
    day: str = ""
    totals: list[int] = field(default_factory=list)
    diary: list[str] = field(default_factory=lambda: ["새싹이와 첫 산책을 시작했어요."])

    @property
    def mood(self):
        return "배고파요" if self.fullness < 30 else "배불러요" if self.fullness >= 80 else "산책 중"

    def feed(self, automatic=False):
        if self.all_sleeping or self.fullness > 99 or (automatic and (self.riceTokens < 1_000_000 or self.fullness > 80)):
            return
        rice = self.riceTokens >= 1_000_000
        if rice:
            self.riceTokens -= 1_000_000
        self.fullness = min(100, self.fullness + 20)
        self.meals += 1
        self.log("함께 주먹밥을 나눠 먹었어요." if rice else "손으로 먹여 준 간식을 먹었어요.")

    def log(self, text):
        self.diary.insert(0, datetime.now().strftime("%Y. %m. %d. %H:%M  ") + text)
        del self.diary[40:]

    def advance(self, seconds):
        if seconds <= 0:
            return
        dt = min(seconds, 3600)
        for i, c in enumerate(self.care[:self.friends]):
            asleep = c.nap > 0
            c.advance(dt)
            if asleep and not c.nap:
                self.log(NAMES[i] + " · 낮잠을 마쳤어요.")
        self.fullness = max(0, self.fullness - dt/180)
        if self.tracking:
            self.feed(automatic=True)
        self.progress += min(seconds, 3600)
        while self.progress >= 600:
            self.progress -= 600
            self.jobs += 1
            bounty = self.jobs % 4 == 0
            reward = (12 if bounty else 5) + self.rank
            self.coins += reward
            text = "숲 토벌을 마쳤어요" if bounty else "풀을 한 바구니 뽑았어요"
            self.log(f"{text}  +{reward}잎")

    def apply(self, scan):
        if not self.tracking:
            return
        values = [scan.claude_today, scan.antigravity_today, scan.codex_today,
                  scan.gemini_cli_today, scan.opencode_today, scan.cursor_today]
        if self.day != scan.day_key or len(self.totals) != len(values):
            self.day, self.totals = scan.day_key, values
            return
        delta = sum(max(0, v-old) for v, old in zip(values, self.totals))
        self.totals = list(map(max, self.totals, values))
        if delta > 0:
            self.riceTokens += delta
            self.feed(automatic=True)
            self.riceTokens = min(5_000_000, self.riceTokens)

    def can_buy(self, item):
        return {
            "invite": self.friends < 3 and self.coins >= self.friends*5,
            "exam": self.rank < 3 and self.jobs >= (self.rank+1)*3 and self.coins >= 10,
            "cottage": not self.house and self.coins >= 25,
        }[item]

    def buy(self, item):
        if not self.can_buy(item):
            return False
        if item == "invite":
            self.coins -= 5*self.friends
            self.log(f"{NAMES[self.friends]}의 첫 방문!")
            self.friends += 1
        elif item == "exam":
            self.coins -= 10
            self.rank += 1
            self.log(f"풀 뽑기 {4-self.rank}급 합격! 일할 때마다 보상 1잎 추가")
        else:
            self.coins -= 25
            self.house = True
            self.log("작은 오두막을 지었어요.")
        return True

    def save(self, path: Path):
        temp = path.with_suffix(".tmp")
        temp.write_text(json.dumps(asdict(self), ensure_ascii=False, allow_nan=False), encoding="utf8")
        temp.replace(path)

    @classmethod
    def load(cls, path: Path):
        if not path.exists():
            return cls()
        raw = json.loads(path.read_text(encoding="utf8"))
        if isinstance(raw, dict):
            keys = raw.setdefault("characters", [])
            if not isinstance(keys, list) or len(keys) not in (0, 3) or not all(isinstance(key, str) for key in keys):
                raise ValueError("Invalid character selection")
            raw.setdefault("care", [asdict(Care()) for _ in NAMES])
            if not isinstance(raw["care"], list) or len(raw["care"]) != 3:
                raise ValueError("Invalid care list")
            raw["care"] = [Care(**c) for c in raw["care"]]
            if not all(c.valid() for c in raw["care"]):
                raise ValueError("Invalid care value")
            for key, default in (("fullness", 60.0), ("riceTokens", 0), ("meals", 0)):
                raw.setdefault(key, default)
        if not isinstance(raw, dict) or raw.keys() != asdict(cls()).keys():
            raise ValueError("Unknown save format")
        s = cls(**raw)
        if not (all(type(n) is int and 0 <= n < 2**63 for n in (s.jobs, s.coins, s.rank, s.friends, s.meals, s.riceTokens))
                and type(s.fullness) in (float, int) and 0 <= s.fullness <= 100 and s.riceTokens <= 5_000_000
                and 1 <= s.friends <= 3 and s.rank <= 3
                and type(s.progress) in (int, float) and 0 <= s.progress < 600
                and type(s.tracking) is bool and type(s.house) is bool and isinstance(s.day, str)
                and isinstance(s.totals, list) and len(s.totals) in (0, 6)
                and all(type(n) is int and 0 <= n < 2**63 for n in s.totals)
                and isinstance(s.diary, list) and all(isinstance(v, str) for v in s.diary)):
            raise ValueError("Invalid save data")
        return s


def pose(i, tick, cheer, width, house, walk_tick=None):
    t = tick / 10
    elapsed = t if walk_tick is None else walk_tick / 10
    cycle = (elapsed / (43, 53, 35)[i] + i*0.36) % 1
    walking = cycle < 0.75 and tick >= cheer
    asleep = cycle > 0.82 and tick >= cheer
    left = 102 if house else 12
    angle = min(1, cycle/0.75) * math.tau
    x = left + max(0, width-left-85) * (0.5-0.48*math.cos(angle))
    bob = abs(math.sin(t*8))*18 if tick < cheer else abs(math.sin(t*7))*4 if walking else 0
    frame = 3 if asleep else 1+tick//3%2 if walking else 0
    label = " zZ " if asleep else " ♪ " if tick < cheer and i == 0 else ""
    return round(x), round(6+i*28+bob), frame, cycle > 0.375, label

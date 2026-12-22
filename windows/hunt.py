"""The last 45 seconds of a forest hunt, shared with Hunt.swift.

Foes come from the user's own pack; without one an original grumpy bush steps in.
"""
import math

LENGTH = 45.0
# key, name, opening line, height of the health bar
FOES = (("dekatsuyo", "데카츠요", "데카츠요가 나타났다!", 168), ("anoko", "아노코", "아노코가 나타났다!", 134))
BUSH = ("", "심술덤불", "심술덤불이 나타났다!", 145)

CONTACT, LANDED = 14, 38
# Home and point of contact, seen from the foe's feet with y up, and whose turn comes when.
LEFT, RIGHT, FRONT = (-188, -4, -73, 0, 0), (188, -4, 73, 0, 1), (-110, -46, -42, -20, 2)


def order(turn, slots):
    """Foes take turns, but nobody fights a friend who is out on the desktop."""
    shift = turn % len(FOES)
    return [foe for foe in FOES[shift:]+FOES[:shift] if foe[0] not in slots]


class Hunt:
    def __init__(self, tick, left, friends, w, h):
        """friends holds (x, y), or None for someone asleep, who stays in bed."""
        awake = sorted((i for i, f in enumerate(friends) if f), key=lambda i: friends[i][0])
        self.born, self.left, self.won = tick, left, None
        self.span = min(37, max(1, left-8))
        self.start = None  # Frame on which everyone was in place and the first leap began.
        middle = sum(friends[i][0] for i in awake)/len(awake)
        self.x = w/2 if w < 520 else min(max(middle, 240), w-240)
        self.exit = 1 if self.x < w/2 else -1  # The side a beaten foe runs off to.
        self.y = min(max(sum(friends[i][1] for i in awake)/len(awake), 58), max(58, h-205))
        ring = [LEFT, FRONT, RIGHT] if len(awake) == 3 else [LEFT, RIGHT]
        self.posts = [None]*len(friends)
        for spot, i in zip(ring, awake):
            self.posts[i] = spot

    @property
    def health(self):
        """Full until the fight is on, empty just before the job ends."""
        return min(1, max(0.04, (self.left-1)/self.span))

    # The fight runs on a clock of 30 frames a second, counted from the foe's arrival.
    @property
    def loop(self):
        return max(56, sum(post is not None for post in self.posts)*26+18)

    def phase(self, i, clock):
        """Frames into this friend's own leap, or -1 while waiting for the first one."""
        if self.start is None or i >= len(self.posts) or not self.posts[i]:
            return -1
        since = clock-self.start-self.posts[i][4]*26
        return -1 if since < 0 else since % self.loop


def ease_out(t):
    return 1-(1-t)**3


def pose(u, clock):
    """Crouch, leap, hold for a beat on contact, tumble back, land.

    Returns travel (home 0, contact 1), back, lift, turn in degrees towards the foe, sx, sy, face.
    """
    if 0 <= u < 9:
        t = ease_out(min(1, u/8))
        return 0, 18*t, 0, -7*t, 1+.15*t, 1-.2*t, "glare"
    if 9 <= u < 14:
        k = (u-9)/5
        travel = .75*k**3+.25*k
        return travel, 18*(1-travel), 34*math.sin(math.pi*min(1, k*.8+.1)), 17, 1.14, .92, "dash"
    if 14 <= u < 18:
        return 1, 0, 21, 10, .8, 1.12, "dash"
    if 18 <= u < 31:
        t = (u-18)/13
        return 1-ease_out(t), 0, 21*(1-t)+62*math.sin(math.pi*t), 10-370*ease_out(t), 1, 1, "hurt"
    if 31 <= u < LANDED:
        t = (u-31)/7
        b = math.exp(-3*t)*math.cos(7*t)
        return 0, 0, 0, 0, 1+.2*b, 1-.24*b, "daze" if u < 35 else "glare"
    return 0, 0, 0, 0, 1, 1+math.sin(clock*.35)*.015, "glare"

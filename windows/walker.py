"""Wandering shared with Walker.swift: pick a spot, walk there, rest, sometimes visit a friend."""
import math
import random

SPEED = 6.0


def bounds(w, h):
    return 48, max(49, w-48), 8, max(9, h-116)


class Walker:
    """x is the middle of the feet and y is their height above the lower edge. One step is 0.1 s."""
    def __init__(self, index, w, h):
        x0, x1, y0, y1 = bounds(w, h)
        self.x = x0 + (x1-x0)*(0.25, 0.5, 0.75)[index]
        self.y = y0 + min(60, y1-y0)*(0.2, 0.6, 1)[index]
        self.dx = self.dy = 0.0
        self.goal = self.x, self.y
        self.rest = 10 + index*12
        self.dozing = False

    @property
    def moving(self):
        return self.rest == 0 and (self.dx != 0 or self.dy != 0)

    def fit(self, area, x, y):
        x0, x1, y0, y1 = area
        return min(max(x, x0), x1), min(max(y, y0), y1)

    def step(self, w, h, friends=()):
        area = bounds(w, h)
        self.x, self.y = self.fit(area, self.x, self.y)
        if self.rest:
            self.rest -= 1
            if not self.rest:
                self.dozing = False
                self.choose(area, friends)
            return
        self.goal = self.fit(area, *self.goal)
        gx, gy = self.goal
        left = math.hypot(gx-self.x, gy-self.y)
        if left <= SPEED:
            self.x, self.y, self.dx, self.dy = gx, gy, 0.0, 0.0
            self.dozing = random.random() < 0.2
            self.rest = random.randint(70, 140) if self.dozing else random.randint(15, 60)
            return
        self.dx, self.dy = (gx-self.x)/left, (gy-self.y)/left
        self.x += self.dx*SPEED
        self.y += self.dy*SPEED

    def rush(self, gx, gy, w, h):
        """Run straight to a post, faster than a stroll."""
        gx, gy = self.fit(bounds(w, h), gx, gy)
        left, dash = math.hypot(gx-self.x, gy-self.y), SPEED*2.2
        self.dozing = False
        if left <= dash:
            self.x, self.y, self.dx, self.dy, self.rest = gx, gy, 0.0, 0.0, 12
            return
        self.dx, self.dy, self.rest = (gx-self.x)/left, (gy-self.y)/left, 0
        self.x += self.dx*dash
        self.y += self.dy*dash

    def choose(self, area, friends):
        if friends and random.random() < 0.25:
            fx, fy = random.choice(friends)
            self.goal = self.fit(area, fx + (-95 if fx > self.x else 95), fy + random.uniform(-10, 10))
            if math.hypot(self.goal[0]-self.x, self.goal[1]-self.y) > 60:
                return
        # Spots are spread over the whole area. There is no walking art for straight up or down,
        # so gentle slopes are the usual choice.
        x0, x1, y0, y1 = area
        gentle = random.random() < 0.85
        for _ in range(30):
            gx, gy = random.uniform(x0, x1), random.uniform(y0, y1)
            far = math.hypot(gx-self.x, gy-self.y)
            if far <= 120 or gentle and abs(gy-self.y) > abs(gx-self.x)*0.75:
                continue
            part = min(1, 700/far)
            self.goal = self.x+(gx-self.x)*part, self.y+(gy-self.y)*part
            if all(math.hypot(fx-self.goal[0], fy-self.goal[1]) > 90 for fx, fy in friends):
                return
        self.goal = self.fit(area, x1 if self.x < (x0+x1)/2 else x0, self.y)


def cell(dx, dy):
    """Running rows cover left and right. Steeper paths hop with one of the 16 gaze cells, clockwise from up."""
    if abs(dy) <= abs(dx)*1.2:
        return (1 if dx >= 0 else 2), None
    return 0, gaze(dx, dy)


def gaze(dx, dy):
    return round(math.atan2(dx, dy)/(math.pi/8)) % 16

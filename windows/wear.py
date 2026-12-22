"""Costumes drawn for this app and worn over whatever picture a friend is using. Numbers match Wear.swift.

assets/fit.json says where each character's head and neck are, and how far they move in every cell of its sheet.
"""
import json
import math
import sys
from pathlib import Path

from PySide6.QtCore import QPointF, QRectF, Qt
from PySide6.QtGui import QColor, QLinearGradient, QPainter, QPainterPath, QPen, QPixmap

ROOT = Path(__file__).resolve().parent
FIT = json.loads(((ROOT if getattr(sys, "frozen", False) else ROOT.parent / "assets") / "fit.json").read_text(encoding="utf8"))
INK = "#4a352a"
AIR = (0, .45, 1)  # Standing, walking, leaping.
BEATS = 12
# Every layer is drawn on one canvas size, with the head or neck at this point.
CANVAS, PIN = (240, 130), (120, 62)
own = {}  # The user's own pictures, by costume.
_layers = {}


def pen(color, width):
    return QPen(QColor(color), width, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin)


def curve(*points):
    """Start point, then one tuple of 2, 4 or 6 numbers per segment."""
    path = QPainterPath(QPointF(*points[0]))
    for q in points[1:]:
        (path.lineTo if len(q) == 2 else path.quadTo if len(q) == 4 else path.cubicTo)(*q)
    return path


def shape(p, path, fill, width=3.2):
    p.setPen(pen(INK, width))
    p.setBrush(fill if isinstance(fill, QLinearGradient) else QColor(fill))
    p.drawPath(path)


def cord(p, path, wide, fill, thin):
    p.strokePath(path, pen(INK, wide))
    p.strokePath(path, pen(fill, thin))


def leaf(p, tx, ty, fat, light="#93d36a", dark="#6cb74c"):
    d = math.hypot(tx, ty)
    nx, ny = -ty/d*fat, tx/d*fat
    body = curve((0, 0), (tx*.25+nx, ty*.25+ny, tx*.75+nx, ty*.75+ny, tx, ty), (tx*.8-nx*.9, ty*.8-ny*.9, tx*.25-nx, ty*.25-ny, 0, 0))
    half = curve((0, 0), (tx*.5+nx*.12, ty*.5+ny*.12, tx, ty), (tx*.8-nx*1.4, ty*.8-ny*1.4, tx*.25-nx*1.4, ty*.25-ny*1.4, 0, 0))
    p.save()
    p.setClipPath(body, Qt.ClipOperation.IntersectClip)
    p.fillPath(body, QColor(light if ny < 0 else dark))
    p.fillPath(half, QColor(dark if ny < 0 else light))
    p.restore()
    p.strokePath(curve((tx*.1, ty*.1), (tx*.5+nx*.12, ty*.5+ny*.12, tx*.8, ty*.8)), pen("#4c8f38", 1.6))
    p.strokePath(body, pen(INK, 3.2))


def turned(p, degrees, draw):
    p.save()
    p.rotate(degrees)
    draw()
    p.restore()


def sprout(p, beat, air):
    p.translate(0, 3)
    p.save()
    p.rotate(math.sin(beat)*6-air*10)
    cord(p, curve((0, 2), (-3, -9, 1, -18)), 8.4, "#7cc258", 3.4)
    p.translate(1, -18)
    flap = math.sin(beat+.8)*6+air*16
    turned(p, flap, lambda: leaf(p, -25, -15, 10))
    turned(p, -flap, lambda: leaf(p, 30, -19, 12))
    p.restore()
    p.rotate(7)
    clip = QPainterPath()
    clip.addRoundedRect(QRectF(-12, -3, 24, 9.5), 4.7, 4.7)
    shape(p, clip, "#ffd25a", 2.8)
    p.strokePath(curve((-6.5, .2), (1, .2)), pen("#fff3c4", 2))


def acorn(p, beat, air):
    p.translate(0, 7-air*3)
    p.rotate(-5+math.sin(beat)*1.2)
    cord(p, curve((1, -30), (1, -38, 5, -42, 11, -44)), 10.5, "#8d5c36", 5)
    p.save()
    p.translate(3, -35)
    turned(p, math.sin(beat)*5-air*14, lambda: leaf(p, -23, -9, 8, "#a8d468", "#84b94c"))
    p.restore()
    dome = curve((-36, 2), (-37, -28, -17, -36, 0, -36), (17, -36, 37, -28, 36, 2), (0, 14, -36, 2))
    p.save()
    p.setClipPath(dome, Qt.ClipOperation.IntersectClip)
    p.fillPath(dome, QColor("#a2652f"))
    p.setPen(Qt.PenStyle.NoPen)
    p.setBrush(QColor("#bf8046"))
    p.drawEllipse(QPointF(-9, -13), 37, 31)
    for r in range(5):
        y, reach = -31+r*8.4, 3.1+r*.93
        for c in range(-4, 5):
            x = (c+r % 2*.5)*(9+r*1.1)
            p.strokePath(curve((x-reach, y+1.3), (x, y+8, x+reach, y+1.3)), pen("#87501f", 1.9))
    p.strokePath(curve((-17, -29.5), (-24, -27.4, -27, -20)), pen("#e2ab6f", 3))
    p.restore()
    p.strokePath(dome, pen(INK, 3.2))
    cord(p, curve((-36, 3), (0, 16, 36, 3)), 13.5, "#d49a5a", 7.4)
    p.strokePath(curve((-31, 3), (-16, 8, -3, 8.6)), pen("#efc590", 2.2))


def twinkle(p, x, y, r, fill="#ffe07a"):
    points = []
    for n in range(8):
        a, d = n*math.pi/4-math.pi/2, r*.4 if n % 2 else r
        points.append((x+math.cos(a)*d, y+math.sin(a)*d))
    p.fillPath(curve(*points), QColor(fill))


def cape(p, half, spread, beat, air):
    w, lift, reach, low = math.sin(beat)*4, air*24, half+spread, 38+(spread-25)*.35
    c = curve((-half+5, -4), (-half-9, 6, -reach-2, 20-lift*.5, -reach-w-air*7, low-2-lift),
              (-reach*.72, low+8-w-lift*.6, -reach*.5, low-3+w-lift*.4, -reach*.3, low+4-lift*.2),
              (-reach*.1, low+9+w, reach*.12, low+9-w, reach*.3, low+4-lift*.2),
              (reach*.5, low-3-w-lift*.4, reach*.72, low+8+w-lift*.6, reach-w+air*7, low-2-lift),
              (reach+2, 20-lift*.5, half+9, 6, half-5, -4), (-half+5, -4))
    night = QLinearGradient(0, -5, 0, low+6)
    night.setColorAt(0, QColor("#33407c"))
    night.setColorAt(1, QColor("#6b6fc0"))
    p.save()
    p.setClipPath(c, Qt.ClipOperation.IntersectClip)
    p.fillPath(c, night)
    p.strokePath(c, pen("#f5d983", 8.6))
    for s in (-1, 1):
        p.strokePath(curve((s*(half+1), 8), (s*(half+7), 20-lift*.4, s*(half+8), low-lift)), pen("#2b3669", 2.2))
        glow = .75+.25*math.sin(beat+s)
        twinkle(p, s*(half+spread*.62)-w*.5, 25-lift*.75, 6.2*glow)
        twinkle(p, s*(half+4), 12-lift*.3, 3.4*(1.7-glow), "#fff4cf")
        twinkle(p, s*(half-3), 31-lift*.3, 3.6, "#fff4cf")
    p.restore()
    p.strokePath(c, pen(INK, 3.2))


def clasp(p, half, band):
    """The front of the cape. Friends with a scarf of their own only get the buckle."""
    y = 13
    if band:
        y = 8
        cord(p, curve((-half, -1), (0, 15, half, -1)), 12.5, "#46549a", 6.4)
        p.strokePath(curve((-half+7, .2), (-half*.4, 6.5, -9, 6.3)), pen("#7d8ad0", 1.8))
    disc, moon = QPainterPath(), QPainterPath()
    disc.addEllipse(QPointF(0, y), 9, 9)
    moon.addEllipse(QPointF(-.6, y), 5.6, 5.6)
    shape(p, disc, "#ffd25a", 2.8)
    p.save()
    p.setClipPath(moon, Qt.ClipOperation.IntersectClip)
    p.fillPath(moon, QColor("#fffbe6"))
    p.setPen(Qt.PenStyle.NoPen)
    p.setBrush(QColor("#ffd25a"))
    p.drawEllipse(QPointF(2.3, y-1.4), 4.8, 4.8)
    p.restore()


def layer(item, part, tick=0, air=0, neck=(0, 0, 51, 25, 1)):
    """One costume picture, kept because friends are redrawn many times a second."""
    beat = 0 if part == "front" and item == "cape" else tick % BEATS
    key = item, part, beat, air, tuple(neck[2:]) if item == "cape" else ()
    if key not in _layers:
        pix = QPixmap(*CANVAS)
        pix.fill(Qt.GlobalColor.transparent)
        with QPainter(pix) as p:
            p.setRenderHint(QPainter.RenderHint.Antialiasing)
            p.translate(*PIN)
            turn = beat*math.tau/BEATS
            if item == "cape":
                cape(p, neck[2], neck[3], turn, AIR[air]) if part == "back" else clasp(p, neck[2], neck[4])
            else:
                (sprout if item == "sprout" else acorn)(p, turn, AIR[air])
        _layers[key] = pix
    return _layers[key]


def paint(p, area, sheet, source, item, key, cell=(0, 0), tick=0, air=0):
    """Draw a picture into area with its costume. key names the character, cell the row and column shown."""
    fit = FIT.get(key)
    if not item or not fit:
        p.drawPixmap(area, sheet, source)
        return
    rows = fit.get("cells", {}).get(str(cell[0]))
    dx, dy, tilt, nx, ny, *bare = rows[cell[1]] if rows else (0,)*5  # A sixth number leaves the clasp out.
    spot = fit["neck" if item == "cape" else "pin" if item == "sprout" else "hat"]
    k = 1 if item == "cape" else spot[2]
    # Hats and pins turn with the head, capes with the neck.
    ax, ay = (spot[0]+nx, spot[1]+ny) if item == "cape" else (fit["hat"][0]+dx, fit["hat"][1]+dy)
    bx, by = (0, 0) if item == "cape" else (spot[0]-fit["hat"][0], spot[1]-fit["hat"][1])

    def put(pix, x, y, w, h):
        p.save()
        p.translate(area.x(), area.y())
        p.scale(area.width()/192, area.height()/208)
        p.translate(ax, ay)
        p.rotate(tilt)
        p.translate(bx, by)
        p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
        p.drawPixmap(QRectF(x, y, w, h), pix, QRectF(pix.rect()))
        p.restore()

    mine = own.get(item)
    if mine:
        wide = 2*(spot[2]+spot[3]) if item == "cape" else k*(56 if item == "sprout" else 92)
        high = wide*mine.height()/mine.width()
        if item == "cape":
            put(mine, -wide/2, -4, wide, high)
            p.drawPixmap(area, sheet, source)
        else:
            p.drawPixmap(area, sheet, source)
            put(mine, -wide/2, 12*k-high, wide, high)
        return
    whole = -PIN[0]*k, -PIN[1]*k, CANVAS[0]*k, CANVAS[1]*k
    if item == "cape":
        put(layer(item, "back", tick, air, spot), *whole)
    p.drawPixmap(area, sheet, source)
    if item != "cape" or not bare:
        put(layer(item, "front", tick, air, spot), *whole)


def load(folder):
    """Transparent pictures in Sprites/costumes replace the drawn ones on this computer only."""
    own.clear()
    for item in ("sprout", "acorn", "cape"):
        pix = QPixmap(str(folder / "costumes" / f"{item}.png"))
        if not pix.isNull():
            own[item] = pix


def dressed(pix, item, key, cell=(0, 0)):
    """A friend on a 256 x 256 canvas, with room for hats above and capes at the sides."""
    out = QPixmap(256, 256)
    out.fill(Qt.GlobalColor.transparent)
    with QPainter(out) as p:
        p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform, pix.width() > 60)
        paint(p, QRectF(32, 48, 192, 208), pix, QRectF(pix.rect()), item, key, cell, 2)
    return out


def hanger(item):
    """The costume alone in the middle of a 192 x 208 cell."""
    out = QPixmap(192, 208)
    out.fill(Qt.GlobalColor.transparent)
    k, x, y = {"sprout": (2.3, 90, 146), "acorn": (1.75, 96, 130), "cape": (1.4, 96, 72)}[item]
    with QPainter(out) as p:
        p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
        mine = own.get(item)
        if mine:
            s = min(160/mine.width(), 160/mine.height())
            p.drawPixmap(QRectF(96-mine.width()*s/2, 104-mine.height()*s/2, mine.width()*s, mine.height()*s), mine, QRectF(mine.rect()))
            return out
        area = QRectF(x-PIN[0]*k, y-PIN[1]*k, CANVAS[0]*k, CANVAS[1]*k)
        for part in ("back", "front") if item == "cape" else ("front",):
            pix = layer(item, part, 2, 0, (0, 0, 24, 38, 1))
            p.drawPixmap(area, pix, QRectF(pix.rect()))
    return out

"""A whole hunt drawn on one stage, 30 times a second while it lasts.

The foe's feet are the origin and y grows downwards. Numbers match Stage.swift.
"""
import math

from PySide6.QtCore import QPointF, QRectF, Qt
from PySide6.QtGui import QColor, QFont, QPainter, QPainterPath, QPen, QPolygonF

from hunt import CONTACT, ease_out, pose
import wear

INK, DARK = "#4a352a", "#2f4a33"
WIDTH, HEIGHT, FEET = 640, 330, (320, 260)


def tint(fill, alpha=1.0):
    fill = QColor(fill)
    fill.setAlphaF(max(0, min(1, alpha)))
    return fill


def noise(seed, n):
    """Repeatable jitter, so shapes look hand-made without flickering."""
    v = math.sin(seed*12.9898+n*78.233)*43758.5453
    return v-math.floor(v)


def oval(p, x, y, rx, ry, fill, alpha=1.0):
    p.setPen(Qt.PenStyle.NoPen)
    p.setBrush(tint(fill, alpha))
    p.drawEllipse(QPointF(x, y), rx, ry)


def line(p, points, width, ink, fill=None):
    p.setPen(QPen(QColor(ink), width, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
    p.setBrush(QColor(fill) if fill else Qt.BrushStyle.NoBrush)
    points = QPolygonF([QPointF(*q) for q in points])
    p.drawPolygon(points) if fill else p.drawPolyline(points)


def label(p, s, bottom, size, ink):
    """bottom is the distance of the text's lower edge above the ground."""
    font = QFont("Jua")
    font.setPixelSize(size)
    path = QPainterPath()
    path.addText(0, 0, font, s)
    path.translate(-path.boundingRect().center().x(), -bottom-size*.22)
    p.strokePath(path, QPen(Qt.GlobalColor.white, 5, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
    p.fillPath(path, QColor(ink))


def mark(p, s, x, y, size, ink, alpha=1.0, turn=0):
    """Bare lettering with a thin white edge, readable on any wallpaper. x is its middle and y its lower edge."""
    font = QFont("Jua")
    font.setPixelSize(round(size))
    path = QPainterPath()
    path.addText(0, 0, font, s)
    path.translate(-path.boundingRect().center().x(), -size*.22)
    p.save()
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.translate(x, y)
    p.rotate(turn)
    p.strokePath(path, QPen(tint("#ffffff", alpha), 3.4, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
    p.fillPath(path, tint(ink, alpha))
    p.restore()


def note(p, x, y, turn):
    p.save()
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.translate(x, y)
    p.rotate(turn)
    stem = QPainterPath(QPointF(4.5, -5))
    stem.lineTo(4.5, -24)
    stem.cubicTo(5.5, -18, 13, -19, 12, -13)
    for grow, fill in ((2.2, "#ffffff"), (0, "#f0913a")):
        p.strokePath(stem, QPen(QColor(fill), 3+grow*2, Qt.PenStyle.SolidLine, Qt.PenCapStyle.RoundCap, Qt.PenJoinStyle.RoundJoin))
        oval(p, -.25, -4.5, 5.75+grow, 4.5+grow, fill)
    p.restore()


def shadow(p, x, y, rx, lift=0, alpha=1.0):
    k = max(.45, 1-lift/130)
    oval(p, x, y, rx*k, rx*.17*k, "#1f3338", .26*k*alpha)


def streak(p, x, y, angle, length, width, fill, alpha=1.0):
    """A brush-like stroke: thin at both ends, widest near its head."""
    p.save()
    p.translate(x, y)
    p.rotate(math.degrees(angle))
    s = QPainterPath(QPointF(0, 0))
    s.quadTo(length*.72, -width, length, 0)
    s.quadTo(length*.72, width, 0, 0)
    p.fillPath(s, tint(fill, alpha))
    p.restore()


def puff(p, x, y, size, seed):
    if size <= 4:
        return
    blobs = []
    for n in range(4):
        a = n*math.pi/2+(noise(seed, n)-.5)*.8
        blobs.append((x+math.cos(a)*size*.5, y+math.sin(a)*size*.38, size*(.52+noise(seed, n+9)*.2)))
    edge = QPainterPath()
    edge.setFillRule(Qt.FillRule.WindingFill)
    for bx, by, r in blobs:
        oval(p, bx, by, r+1.1, r+1.1, INK)
        edge.addEllipse(QPointF(bx, by), r-1.1, r-1.1)
    p.save()
    p.fillPath(edge, QColor("#ead9c0"))
    p.setClipPath(edge, Qt.ClipOperation.IntersectClip)
    for bx, by, r in blobs:
        oval(p, bx-size*.13, by-size*.24, r-1.1, r-1.1, "#fffaf0")
    p.restore()


def flash(p, x, y, size, seed):
    """Uneven spikes in four layers, so the outline swells and thins like ink."""
    spikes = [(n*math.tau/11+(noise(seed, n)-.5)*.26, .72+noise(seed, n+20)*.46) for n in range(11)]
    p.setPen(Qt.PenStyle.NoPen)
    for grow, inner, fill in ((1.13, .56, INK), (1, .5, "#f58a3c"), (.8, .42, "#ffd95e"), (.52, .3, "#fffdf3")):
        points = []
        for n, (a, far) in enumerate(spikes):
            b = (a+spikes[(n+1) % 11][0]+(math.tau if n == 10 else 0))/2
            points += [QPointF(x+math.cos(a)*size*far*grow, y+math.sin(a)*size*far*grow),
                       QPointF(x+math.cos(b)*size*inner*grow, y+math.sin(b)*size*inner*grow)]
        p.setBrush(QColor(fill))
        p.drawPolygon(QPolygonF(points))


def star(p, x, y, size, turn):
    if size > 1:
        line(p, [(x+math.cos(turn+n*math.pi/5)*size*(.5 if n % 2 else 1), y+math.sin(turn+n*math.pi/5)*size*(.5 if n % 2 else 1))
                 for n in range(10)], 2, INK, "#ffd95e")


def sprite(p, sheet, cell, x, y, w, h, turn=0, sx=1, sy=1, alpha=1.0, outfit=()):
    """x, y is the middle of the feet; the picture leans around its own middle. cell None means a whole pixmap.
    outfit is costume, character, tick and air."""
    p.save()
    p.setOpacity(max(0, min(1, alpha)))
    p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform, cell is not None)
    p.translate(x, y)
    p.scale(sx, sy)
    p.translate(0, -h*.45)
    p.rotate(turn)
    area = QRectF(-w/2, -h*.55, w, h)
    source = QRectF(cell[1]*192, cell[0]*208, 192, 208) if cell else QRectF(sheet.rect())
    item, key, tick, air = outfit or ("", "", 0, 0)
    wear.paint(p, area, sheet, source, item, key, cell or (0, 0), tick, air)
    p.restore()


def bush(p, tired):
    """Drawn with y up; callers flip it."""
    for sx in (-20, 20):
        oval(p, sx, 6, 14, 8.5, DARK)
        oval(p, sx, 6, 11.5, 6, "#8a6242")
    for width, ink in ((9, DARK), (4.5, "#a9794f")):
        for twig in (((-20, 100), (-34, 128)), ((-27, 114), (-43, 118)), ((20, 100), (30, 126)), ((25, 113), (41, 120))):
            line(p, twig, width, ink)
    for cx, cy, rx, ry, fill in ((-36, 131, 10, 6, DARK), (-36, 131, 7.5, 3.8, "#8dbb74"),
                                 (31, 130, 7.5, 7.5, DARK), (31, 130, 5, 5, "#e0605e")):
        oval(p, cx, cy, rx, ry, fill)
    for grow, fill in ((3, DARK), (0, "#6f9f5c")):
        for cx, cy, r in ((-46, 30, 20), (-50, 56, 20), (-36, 80, 20), (-12, 94, 20), (14, 94, 20),
                          (38, 80, 20), (50, 56, 20), (46, 30, 20), (22, 18, 18), (-22, 18, 18)):
            oval(p, cx, cy, r+grow, r+grow, fill)
    oval(p, 0, 55, 48, 46, "#6f9f5c")
    for cx, cy in ((-44, 62), (-30, 86), (4, 100), (34, 84), (47, 50), (-40, 30), (30, 22)):
        oval(p, cx, cy, 6, 3.5, "#8dbb74")
    for s in (-1, 1):
        if tired:
            line(p, [(s*28, 64), (s*13, 57), (s*28, 50)], 4, DARK)
        else:
            line(p, [(s*31, 65), (s*10, 57), (s*13, 48), (s*28, 50)], 2.5, DARK, "#ffe27a")
            oval(p, s*18, 54, 3, 3.6, DARK)
            line(p, [(s*35, 75), (s*8, 63)], 5, DARK)
    line(p, [(-18, 32), (-11, 39), (-4, 32), (4, 39), (11, 32), (18, 38)], 3.5, DARK)


def paint(p, desk):
    foe, clock = desk.foe, desk.clock()
    cast = sorted((i for i in range(desk.s.friends) if desk.staged(i)), key=lambda i: -foe.posts[i][1])
    hits = [(v, i) for v, i in ((foe.phase(i, clock)-CONTACT, i) for i in cast) if 0 <= v < 26]
    since = None if foe.won is None else clock-(foe.won-foe.born)*3
    p.save()
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.translate(round(foe.x), round(desk.height()-foe.y))
    if since is None:
        stand(p, desk, clock, min(hits, default=None))
    else:
        leave(p, desk, since, clock)
    for v, i in hits:
        behind(p, foe.posts[i], v, i)
    for i in cast:
        friend(p, desk, i, foe.phase(i, clock), clock)
    for v, i in hits:
        front(p, foe.posts[i], v, i)
    if since is None:
        gauge(p, desk, clock)
    else:
        label(p, f"물리쳤다!  +{desk.s.prize}잎", 120+since*.6, 22, "#4d8a3f")
    p.restore()


def stand(p, desk, clock, hit):
    foe = desk.foe
    v, side = (hit[0], 1 if foe.posts[hit[1]][0] < 0 else -1) if hit else (99, 1)
    held = v < 4
    e, wave = 0 if held else math.exp(-(v-3)/5), math.cos(max(0, v-3)*.95)
    dx = side*(4 if int(v) % 2 == 0 else 8) if held else side*17*e*wave
    breath = math.sin(clock*math.pi/24)*.014
    sx, sy = 1+(.1 if held else .1*e*wave)+breath, 1-(.12 if held else .12*e*wave)-breath
    # Springs out of the ground with a small overshoot.
    k = min(1, clock/18)-1
    rise, tired = max(.05, 1+2.7*k**3+1.7*k*k), v < 19 or foe.health < .3
    shadow(p, dx*.6, 0, 60)
    if desk.foe_sheet:
        cell = (5, 4+int(v/4 if v < 19 else clock/8) % 3) if tired else (0, int(clock/6) % 6)
        sprite(p, desk.foe_sheet, cell, dx, 8, 162, 176, side*8*e*wave, sx, sy*rise)
    else:
        p.save()
        p.translate(dx, 0)
        p.rotate(side*8*e*wave)
        p.scale(sx, -sy*rise)
        bush(p, tired)
        p.restore()
    if clock < 24:
        t = clock/24
        for s in (-1, 1):
            puff(p, s*(46+44*ease_out(t)), -4-8*t, 17*(1-t), 3 if s > 0 else 4)


def leave(p, desk, since, clock):
    """A beaten character is not hurt: it just runs away. The bush falls apart into leaves."""
    way, t = desk.foe.exit, min(1, since/66)
    if desk.foe_sheet:
        k = max(0, (since-5)/61)
        x = way*200*(.55*k+.45*k*k)
        shadow(p, x, 0, 60, alpha=1-t)
        if since > 5:
            for n in range(3):
                puff(p, -way*(20+n*22)+x*.4, -5-n*4*k, (17-n*3)*(1-k*1.6), n)
        cell = (5, 5) if since < 5 else (1 if way > 0 else 2, int(clock/2.2) % 8)
        sprite(p, desk.foe_sheet, cell, x, 8-(0 if since < 5 else abs(math.sin(since*.45))*6), 162, 176, alpha=(1-t)*2.5)
        return
    for n in range(10):
        a, far = n*.628, 20+t*78
        oval(p, math.cos(a)*far, -55-math.sin(a)*far*.8, 9*(1-t)+1, 5*(1-t)+1, ("#8dbb74", "#ffe27a", "#6f9f5c")[n % 3], 1-t*.6)
    if t < .6:
        k = max(.05, 1-t*1.6)
        p.save()
        p.translate(0, -t*70)
        p.rotate(-t*260)
        p.scale(k, -k)
        bush(p, True)
        p.restore()


def friend(p, desk, i, u, clock):
    dx, dy, hx, hy, _ = desk.foe.posts[i]
    travel, back, lift, turn, sx, sy, face = pose(u, clock)
    side = 1 if dx < 0 else -1
    x, y = dx+(hx-dx)*travel-side*back, -(dy+(hy-dy)*travel)
    sheet = desk.sprites.get((i, "sheet"))
    if sheet is None:
        sheet, cell, w, h, flip = desk.sprites[i, 1 if face == "dash" else 0], None, 72, 72, side
    else:
        # Tailed friends facing right are mirrored left pictures, so the tail stays behind.
        tailed = desk.sprites[i, "tailed"]
        w, h, flip = 84, 91, -side if tailed else 1
        right = side > 0 and not tailed
        ahead = (9, 4) if right else (10, 4)
        run = (1 if right else 2, int(u) % 8 if u < CONTACT else 5)
        cell = {"glare": ahead, "dash": ahead if desk.sprites[i, "glides"] else run, "hurt": (5, 3), "daze": (5, 5)}[face]
    look = dict(turn=side*turn*flip, sx=sx*flip, sy=sy)
    shadow(p, x, y+1, 28, lift)
    if 9 <= u < CONTACT:
        for n, alpha in ((2, .14), (1, .3)):
            sprite(p, sheet, cell, x-side*n*25, y-lift+n*4, w, h, alpha=alpha, **look)
        for n, up in enumerate((-60, -38, -18)):
            streak(p, x-side*(108+n % 2*12), y-lift+up+8, 0 if side > 0 else math.pi, 66+n*5, 3.4, "#ffffff", .88)
    sprite(p, sheet, cell, x, y-lift, w, h, outfit=(*desk.outfit(i), desk.tick, {"glare": 0, "daze": 1}.get(face, 2)), **look)
    if 9 <= u < 20:
        t = (u-9)/11
        for n in range(3):
            puff(p, dx-side*(18+n*(13+6*ease_out(t))+t*8), -dy-3-n*5*t, (13-n*2.6)*(1-t), i*7+n)
    if 31 <= u < 41:
        t = (u-31)/10
        for s in (-1, 1):
            puff(p, x+s*(24+30*ease_out(t)), y-3-7*t, 12*(1-t), i*7+(4 if s > 0 else 5))


def behind(p, post, v, i):
    """The flash bursts behind whoever leapt, so it never covers a face."""
    side = 1 if post[0] < 0 else -1
    x, y = post[2]+side*30, -post[3]-56
    if v < 16:
        t = ease_out(v/16)
        p.setBrush(Qt.BrushStyle.NoBrush)
        p.setPen(QPen(tint("#ffffff", .9*(1-t)), 7*(1-t)+.5))
        p.drawEllipse(QPointF(x, y), 22+60*t, (22+60*t)*.86)
    if v < 5:
        flash(p, x, y, (34, 54, 60, 56, 38)[int(v)], i*31+int(v)//2)


def front(p, post, v, i):
    side = 1 if post[0] < 0 else -1
    x, y = post[2]+side*30, -post[3]-56
    if 2 <= v < 13:
        t = (v-2)/11
        far = 40+58*ease_out(t)
        for n in range(9):
            a = n*math.tau/9+(noise(i, n)-.5)*.4
            streak(p, x+math.cos(a)*far, y+math.sin(a)*far, a, 30*(1-t)+4, 4.4*(1-t), "#fff3bf")
    if 3 <= v < 24:
        t, d = (v-3)/21, v-3
        for n in range(3):
            vx, vy = -side*(1.6+noise(i, n+30)*3)*(1 if n else -.5), -7.5+noise(i, n+40)*2.5
            star(p, x+vx*d, y+vy*d+.36*d*d, 11*(1-t**3), v*.24+n)
        for n in range(4):
            a = -math.pi*(.12+n*.25)
            puff(p, x+math.cos(a)*(26+34*ease_out(t)), y+12+math.sin(a)*(16+24*ease_out(t)), 13*(1-t), i*7+n+50)


def gauge(p, desk, clock):
    _, name, cry, top = desk.foe_kind
    health = desk.foe.health
    label(p, cry if clock < 90 else name, top+13, 19 if clock < 90 else 15, DARK)
    p.setPen(QPen(QColor("#5a4332"), 1.8))
    p.setBrush(QColor("#fff8e9"))
    p.drawRoundedRect(QRectF(-46, -top-10, 92, 10), 5, 5)
    p.setPen(Qt.PenStyle.NoPen)
    p.setBrush(QColor("#e0605e" if health < .3 else "#f6a55c"))
    p.drawRoundedRect(QRectF(-44, -top-8, max(6, 88*health), 6), 3, 3)

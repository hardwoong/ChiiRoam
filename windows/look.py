"""Two hand-drawn dashboard looks. Scenery and gadgets are original; characters come from the user's pack."""
import math
import sys
from datetime import datetime
from pathlib import Path

from PySide6.QtCore import QPointF, QRectF, Qt
from PySide6.QtGui import (QColor, QFont, QFontDatabase, QImage, QLinearGradient, QPainter, QPainterPath, QPen, QPixmap)
from PySide6.QtWidgets import QAbstractButton, QWidget

from meadow import COSTUMES, NAMES, SHEET_IDS, SHEET_NAMES

W, H = 340, 568
INK, MUTED, PAPER, CARD, LINE = "#5a4332", "#a08d78", "#fff8e9", "#ffffff", "#ead9bd"
PINK, PEACH, SKY, MINT, BUTTER, LILAC, GREEN = "#f9b4bf", "#ffd3ac", "#bfe3f2", "#c4e6b8", "#ffe59a", "#dccff2", "#7dbb6b"
LCD, LCD_DARK, LCD_MID, LCD_LIGHT = "#c9d6a3", "#2f3b2c", "#7d8f68", "#e3ecc4"
ROOT = Path(__file__).resolve().parent
FONTS = (ROOT if getattr(sys, "frozen", False) else ROOT.parent / "assets") / "fonts"
TITLES = {"diary": "숲 일기장", "egg": "알 게임기"}


def load_fonts():
    for name in ("Jua-Regular.ttf", "Galmuri11.ttf"):
        QFontDatabase.addApplicationFont(str(FONTS / name))


class Ink:
    """Small drawing vocabulary shared by both looks."""
    def __init__(self, painter, family="Jua"):
        self.p, self.family = painter, family
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)
        painter.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)

    def brush(self, fill, line=None, lw=2.0):
        self.p.setBrush(QColor(fill) if isinstance(fill, str) else fill or Qt.NoBrush)
        self.p.setPen(QPen(QColor(line), lw, Qt.SolidLine, Qt.RoundCap, Qt.RoundJoin) if line else Qt.NoPen)

    def box(self, x, y, w, h, r=0, fill=None, line=None, lw=2.0):
        self.brush(fill, line, lw)
        self.p.drawRoundedRect(QRectF(x, y, w, h), r, r)

    def oval(self, cx, cy, rx, ry, fill=None, line=None, lw=2.0):
        self.brush(fill, line, lw)
        self.p.drawEllipse(QPointF(cx, cy), rx, ry)

    def path(self, path, fill=None, line=None, lw=2.0):
        self.brush(fill, line, lw)
        self.p.drawPath(path)

    def text(self, s, x, y, w, h, size=13, color=INK, align="left", wrap=False):
        font = QFont(self.family)
        font.setPixelSize(size)
        self.p.setFont(font)
        self.p.setPen(QColor(color))
        side = {"left": Qt.AlignLeft, "center": Qt.AlignHCenter, "right": Qt.AlignRight}[align]
        self.p.drawText(QRectF(x, y, w, h), int(side | Qt.AlignVCenter) | (int(Qt.TextWordWrap) if wrap else int(Qt.TextSingleLine)), s)

    def width(self, s, size):
        font = QFont(self.family)
        font.setPixelSize(size)
        self.p.setFont(font)
        return self.p.fontMetrics().horizontalAdvance(s)

    def bar(self, x, y, w, h, value, fill, line=INK, back="#f3e8d2"):
        self.box(x, y, w, h, h/2, back)
        if value > 0:
            self.p.save()
            clip = QPainterPath()
            clip.addRoundedRect(QRectF(x, y, w, h), h/2, h/2)
            self.p.setClipPath(clip, Qt.IntersectClip)
            self.box(x, y, max(h, w*min(1, value)), h, h/2, fill)
            self.p.restore()
        self.box(x, y, w, h, h/2, None, line, 1.6)

    def heart(self, cx, cy, s, fill, line=INK):
        q = QPainterPath(QPointF(cx, cy+s*0.9))
        q.cubicTo(cx-s*1.7, cy-s*0.2, cx-s*0.8, cy-s*1.2, cx, cy-s*0.4)
        q.cubicTo(cx+s*0.8, cy-s*1.2, cx+s*1.7, cy-s*0.2, cx, cy+s*0.9)
        self.path(q, fill, line, 1.5)

    def paw(self, cx, cy, s, fill):
        self.oval(cx, cy+s*0.35, s*0.55, s*0.45, fill)
        for dx, dy in ((-0.7, -0.15), (-0.25, -0.6), (0.25, -0.6), (0.7, -0.15)):
            self.oval(cx+dx*s, cy+dy*s, s*0.2, s*0.26, fill)

    def image(self, pix, x, y, w, h, alpha=1.0):
        if pix.width() in (256, 64):  # Dressed friends carry a margin for hats and capes.
            x, y, w, h = x-w/6, y-h*48/208, w*256/192, h*256/208
        self.p.setOpacity(alpha)
        self.p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform, pix.width() > 64)
        self.p.drawPixmap(QRectF(x, y, w, h), pix, QRectF(pix.rect()))
        self.p.setOpacity(1)


class Tap(QAbstractButton):
    """A real button, so keyboard focus and screen readers keep working."""
    def __init__(self, board):
        super().__init__(board)
        self.setCursor(Qt.PointingHandCursor)
        self.setAttribute(Qt.WA_Hover)
        self.action = self.look = None
        self.clicked.connect(lambda: self.action())

    def paintEvent(self, event):
        with QPainter(self) as p:
            ink = Ink(p, self.parent().family)
            if self.look:
                self.look(ink, self.width(), self.height(), self)
            if self.hasFocus() and self.focusReason in (Qt.TabFocusReason, Qt.BacktabFocusReason):
                ink.box(1, 1, self.width()-2, self.height()-2, 8, None, "#3b82c4", 2)

    focusReason = Qt.OtherFocusReason

    def focusInEvent(self, event):
        self.focusReason = event.reason()
        super().focusInEvent(event)


class Board(QWidget):
    def __init__(self, panel):
        super().__init__(panel)
        self.d = panel
        self.setFixedSize(W, H)
        self.taps, self.used = {}, set()
        self.looks = {"diary": Diary(panel), "egg": Egg(panel)}

    @property
    def look(self):
        return self.looks[self.d.s.theme]

    @property
    def family(self):
        return self.look.family

    def sync(self):
        self.used = set()
        self.look.build(self)
        for key, tap in self.taps.items():
            tap.setVisible(key in self.used)
            tap.update()
        self.update()

    def tap(self, key, x, y, w, h, label, action, look=None, on=True):
        tap = self.taps.get(key)
        if tap is None:
            tap = self.taps[key] = Tap(self)
        self.used.add(key)
        tap.setGeometry(round(x), round(y), round(w), round(h))
        tap.setAccessibleName(label)
        tap.setToolTip(label if look is None else "")
        tap.action, tap.look = action, look
        tap.setEnabled(on)
        tap.show()

    def paintEvent(self, event):
        with QPainter(self) as p:
            self.look.paint(Ink(p, self.look.family))


def sticker(text, fill, icon="", size=13):
    """A chunky button with a thick lower edge that sinks when pressed."""
    def draw(ink, w, h, b):
        on, down = b.isEnabled(), b.isDown()
        line = INK if on else "#cdbda5"
        if not down:
            ink.box(1.5, 4, w-3, h-5.5, 12, line, line)
        y = 3 if down else 1.5
        color = QColor(fill if on else "#f4ecdc")
        ink.box(1.5, y, w-3, h-7, 12, color.lighter(104) if on and b.underMouse() else color, line)
        tone = INK if on else "#b9a88f"
        if icon:
            ink.p.setOpacity(1 if on else 0.4)
            ink.text(icon, 0, y+3, w, h*0.42, 19, tone, "center")
            ink.p.setOpacity(1)
            ink.text(text, 0, y+h*0.47, w, h*0.33, size, tone, "center")
        else:
            ink.text(text, 0, y, w, h-7, size, tone, "center")
    return draw


def clock(seconds):
    return f"{int(seconds)//60}분 {int(seconds)%60:02}초"


class Look:
    """Shared settings page and quest facts."""
    family = "Jua"

    def __init__(self, panel):
        self.d = panel
        self.page = "home"
        self.log_page = 0

    def go(self, page):
        self.page = page
        self.d.refresh()

    def needs(self):
        s = self.d.s
        steps, coins, love = s.quest
        return (("발자국", s.footprints, steps, PEACH), ("잎", s.coins, coins, MINT), ("애정 합계", s.bond, love, PINK))

    def settings(self, board, y):
        d = self.d
        for i, (key, title) in enumerate(TITLES.items()):
            board.tap("theme-"+key, 16+158*i, y, 150, 92, f"{title} 화면으로 바꾸기",
                      lambda k=key: d.set_theme(k), self.preview(key, title))
        y += 102

        def row(key, text, fill, action, x=16, w=308, on=True):
            board.tap(key, x, y, w, 38, text, action, sticker(text, fill, size=13), on)
        def switch(ink, w, h, b):
            on = d.s.tracking
            ink.box(1.5, 1.5, w-3, h-3, 12, CARD, LINE)
            ink.text("AI 토큰으로 자동 밥 주기", 14, 0, 200, h*0.58, 13)
            ink.text("100만 토큰마다 주먹밥 1개", 14, h*0.46, 200, h*0.45, 10, MUTED)
            ink.box(w-56, h/2-11, 42, 22, 11, GREEN if on else "#e2d6c2", INK, 1.6)
            ink.oval(w-25 if on else w-45, h/2, 8, 8, CARD, INK, 1.6)
        board.tap("track", 16, y, 308, 44, "AI 토큰으로 자동 밥 주기 " + ("끄기" if d.s.tracking else "켜기"),
                  lambda: d.tracking(not d.s.tracking), switch)
        y += 50
        if len(d.available) < len(SHEET_IDS):
            row("pack-get", "1. 캐릭터 팩 받기", BUTTER, d.open_pack_page, 16, 150)
            row("pack-add", "2. 팩 가져오기", PINK, d.pick_pack, 174, 150)
            y += 42
        row("toggle", "친구들 숨기기" if d.desktop.isVisible() else "친구들 보이기", SKY, d.toggle_desktop, 16, 150)
        row("range", "화면 전체 산책 중" if d.s.wide else "아래쪽만 산책 중", MINT, d.toggle_range, 174, 150)
        y += 42
        row("check", "확인 중…" if d.checking else "업데이트 확인", CARD, d.check_updates, 16, 150, not d.checking)
        row("releases", "릴리스 목록", CARD, d.open_releases, 174, 150)
        y += 42
        row("folder", "그림 폴더", CARD, d.open_folder, 16, 150)
        row("restart", "처음부터 다시", CARD, d.restart, 174, 150)
        y += 42
        row("quit", "종료", PEACH, d.quit)
        self.notes_y = y + 42

    def settings_notes(self, ink):
        d = self.d
        note = d.save_error or d.scan_error or d.update_text or f"ChiiRoam v{d.version} · 비공식 팬 프로젝트"
        ink.text(note, 20, self.notes_y, 300, 30, 11, "#d75842" if d.save_error or d.scan_error else MUTED, "center", True)

    def preview(self, key, title):
        def draw(ink, w, h, b):
            chosen = self.d.s.theme == key
            ink.box(2, 2, w-4, h-4, 14, SKY if key == "diary" else LILAC, INK if chosen else LINE, 3 if chosen else 2)
            if key == "diary":
                hill = QPainterPath(QPointF(8, 56))
                hill.cubicTo(50, 36, 100, 40, w-8, 52)
                hill.lineTo(w-8, 64)
                hill.lineTo(8, 64)
                ink.path(hill, MINT)
                ink.oval(w-30, 22, 8, 8, BUTTER)
                ink.oval(40, 24, 14, 6, CARD)
            else:
                ink.oval(w/2, 34, 21, 26, PINK, INK, 1.8)
                ink.box(w/2-12, 22, 24, 18, 4, LCD, INK, 1.4)
                for dx in (-9, 0, 9):
                    ink.oval(w/2+dx, 49, 2.5, 2.5, BUTTER, INK, 1)
            ink.box(8, h-27, w-16, 20, 10, CARD)
            ink.text(("✓ " if chosen else "") + title, 8, h-27, w-16, 20, 12, INK, "center")
        return draw


class Diary(Look):
    TABS = (("home", "🏡", "집"), ("dex", "🐾", "동료"), ("wear", "👒", "옷장"), ("log", "📖", "기록"), ("set", "⚙️", "설정"))

    def build(self, board):
        d, s = self.d, self.d.s
        for i, (key, icon, name) in enumerate(self.TABS):
            def draw(ink, w, h, b, key=key, icon=icon, name=name):
                on = self.page == key
                ink.box(1.5, 1.5 if on else 6, w-3, h+16, 13, BUTTER if on else CARD, INK if on else LINE)
                ink.text(f"{icon} {name}", 0, 4 if on else 8, w, h-8, 12, INK if on else MUTED, "center")
            board.tap("tab-"+key, 14+62.6*i, 526, 61, 42, name, lambda k=key: self.go(k), draw)
        getattr(self, "build_"+self.page)(board, d, s)

    def paint(self, ink):
        d, s = self.d, self.d.s
        ink.box(0, 0, W, H, 0, PAPER)
        for x in range(10, W, 20):
            for y in range(10, H, 20):
                ink.oval(x, y, 0.8, 0.8, "#f0e2c6")
        title = {"home": "숲 일기장", "dex": "동료 도감", "wear": "옷장", "log": "산책 기록", "set": "설정"}[self.page]
        ink.text(title, 20, 12, 190, 32, 23)
        ink.box(232, 14, 92, 28, 14, CARD, INK)
        ink.text(f"🍃 {s.coins}", 232, 14, 92, 28, 14, INK, "center")
        ink.box(0, 552, W, 16, 0, BUTTER)
        getattr(self, "paint_"+self.page)(ink, d, s)

    # ---- home
    SPOTS = (76, 170, 264)

    def build_home(self, board, d, s):
        for i in range(3):
            if i < s.friends:
                board.tap(f"friend{i}", self.SPOTS[i]-42, 112, 84, 104, f"{d.names[i]} 돌보기", lambda i=i: d.select(i))
        c = s.care[d.selected]
        rice = s.riceTokens >= 1_000_000
        def meal(ink, w, h, b):
            sticker("밥 주기" if rice else "간식 주기", PEACH, "🍙")(ink, w, h, b)
            if rice:
                ink.oval(w-13, 13, 9, 9, "#ef6f6f", INK, 1.5)
                ink.text(str(s.riceTokens//1_000_000), w-22, 4, 18, 18, 11, CARD, "center")
        for i, (key, name, look, action, on) in enumerate((
                ("feed", "밥 주기" if rice else "간식 주기", meal, d.feed, s.fullness <= 99 and not s.all_sleeping),
                ("wash", "씻기기", sticker("씻기기", SKY, "🫧"), lambda: d.tend("wash"), not c.nap and c.clean <= 99),
                ("pat", "쓰다듬기", sticker("쓰다듬기", PINK, "💗"), lambda: d.tend("pat"), not c.nap),
                ("nap", "깨우기" if c.nap else "재우기", sticker("깨우기" if c.nap else "재우기", LILAC, "☀️" if c.nap else "🌙"),
                 lambda: d.tend("nap"), True))):
            board.tap(key, 16+78.7*i, 330, 72, 60, name, action, look, on)
        if s.target(d.available):
            board.tap("seek", 246, 416, 68, 38, "동료 찾으러 가기", d.welcome, sticker("찾기", BUTTER), s.ready(d.available))

    def scene(self, ink, x, y, w, h):
        d, s, tick = self.d, self.d.s, self.d.desktop.tick
        hour = d.hour if d.hour is not None else datetime.now().hour
        top, low = (("#ffc9a8", "#ffe9c9") if 16 <= hour < 19 else ("#aedcf0", "#e9f7f3") if 6 <= hour < 16
                    else ("#4a5580", "#8d91bd"))
        night = not 6 <= hour < 19
        p = ink.p
        p.save()
        clip = QPainterPath()
        clip.addRoundedRect(QRectF(x, y, w, h), 20, 20)
        p.setClipPath(clip)
        sky = QLinearGradient(0, y, 0, y+h)
        sky.setColorAt(0, QColor(top))
        sky.setColorAt(1, QColor(low))
        ink.box(x, y, w, h, 0, sky)
        if night:
            ink.oval(x+266, y+30, 14, 14, "#fff2c2")
            ink.oval(x+260, y+26, 12, 12, "#565f8b")
            for sx, sy in ((40, 22), (92, 40), (150, 18), (206, 34), (24, 58), (226, 62)):
                ink.oval(x+sx, y+sy, 1.6, 1.6, "#fff6d8")
        else:
            ink.oval(x+266, y+30, 15, 15, "#fff0b8" if hour < 16 else "#ff9f7a")
            drift = (tick/6) % 380
            for sx, sy, k in ((60, 30, 1), (210, 48, 0.8)):
                cx = x + (sx+drift) % 380 - 40
                for dx, dy, r in ((-14, 3, 9), (0, -2, 13), (15, 3, 10)):
                    ink.oval(cx+dx*k, y+sy+dy*k, r*k*1.2, r*k*0.8, "#ffffff")
        shade = (lambda c: QColor(c).darker(150)) if night else QColor
        ink.oval(x+72, y+160, 150, 84, shade("#b5dca3"))
        ink.oval(x+262, y+160, 130, 80, shade("#aad797"))
        if s.house:
            hx, hy = x+36, y+66
            ink.box(hx-17, hy, 34, 24, 3, shade("#fff0d2"), INK, 1.8)
            ink.box(hx-5, hy+8, 10, 16, 5, shade("#d99a6a"), INK, 1.6)
            roof = QPainterPath(QPointF(hx-24, hy+3))
            roof.quadTo(hx-14, hy-20, hx, hy-23)
            roof.quadTo(hx+14, hy-20, hx+24, hy+3)
            roof.closeSubpath()
            ink.path(roof, shade("#ee9a86"), INK, 1.8)
        near = QPainterPath(QPointF(x, y+130))
        near.cubicTo(x+90, y+108, x+200, y+120, x+w, y+126)
        near.lineTo(x+w, y+h)
        near.lineTo(x, y+h)
        ink.path(near, shade("#93cc82"))
        for i, gx in enumerate(range(10, int(w), 27)):
            gy = y+h-8-(i*37 % 26)
            sway = math.sin(tick/9+i)*1.5
            for lean in (-3, 0, 3):
                ink.brush(None, shade("#6fae61"), 1.8)
                p.drawLine(QPointF(x+gx, gy), QPointF(x+gx+lean+sway, gy-7))
            if i % 3 == 1:
                ink.oval(x+gx+10, gy-5, 2.8, 2.8, shade("#ffffff"))
                ink.oval(x+gx+10, gy-5, 1.2, 1.2, shade("#ffd257"))
        p.restore()
        ink.box(x, y, w, h, 20, None, INK, 2.5)

    def paint_home(self, ink, d, s):
        tick = d.desktop.tick
        self.scene(ink, 16, 54, 308, 176)
        for i, cx in enumerate(self.SPOTS):
            chosen = i == d.selected
            if i >= s.friends:
                ink.box(cx-3, 188, 6, 26, 2, "#c99b6d", INK, 1.6)
                ink.box(cx-21, 164, 42, 28, 7, "#eac796", INK, 1.8)
                ink.text("?", cx-21, 163, 42, 28, 18, INK, "center")
                continue
            asleep = s.care[i].nap > 0
            hop = abs(math.sin(tick*0.55))*5 if chosen and not asleep else 0
            ink.oval(cx, 215, 25-hop, 4.5, QColor(40, 70, 40, 60))
            w, h = (88, 95) if chosen else (76, 82)
            ink.image(d.face(i, asleep, tick), cx-w/2, 218-h-hop, w, h)
            if asleep:
                ink.text("z Z", cx+18, 118, 30, 16, 13, "#ffffff")
        c = s.care[d.selected]
        cx = self.SPOTS[d.selected]
        words = c.feeling(s.fullness)
        bw = max(58, ink.width(words, 12)+20)
        bx = min(max(cx-bw/2, 24), 316-bw)
        tail = QPainterPath(QPointF(cx-5, 88))
        tail.lineTo(cx, 97)
        tail.lineTo(cx+5, 88)
        ink.box(bx, 66, bw, 24, 12, CARD, INK)
        ink.path(tail, CARD, INK)
        ink.box(cx-4, 85, 8, 4, 0, CARD)
        ink.text(words, bx, 66, bw, 24, 12, INK, "center")

        ink.text(d.names[d.selected], 20, 238, 150, 26, 19)
        for n in range(5):
            full = c.love >= (n+1)*20
            half = c.love > n*20
            ink.heart(222+n*19, 251, 6.8, "#f58a9b" if full else "#fbd0d6" if half else CARD)
        for i, (icon, name, value, color) in enumerate((
                ("🍙", "포만감", s.fullness, "#f6a55c"), ("🫧", "청결", c.clean, "#7fc6e6"), ("✨", "기운", c.energy, "#f2cd4e"))):
            x = 16+104.5*i
            ink.box(x, 272, 99, 48, 13, CARD, LINE)
            ink.text(f"{icon} {name}", x+9, 276, 70, 20, 12)
            ink.text(str(int(value)), x+9, 276, 81, 20, 12, MUTED, "right")
            ink.bar(x+9, 301, 81, 10, value/100, color)

        ink.box(16, 400, 308, 66, 15, CARD, LINE)
        if s.target(d.available):
            steps, have = s.quest[0], s.footprints
            ink.text("다음 동료의 발자국", 28, 405, 150, 22, 13)
            for n in range(10):
                x = 35+n*20.5
                ink.paw(x, 436+(3 if n % 2 else -3), 7, "#e58f5a" if have >= steps*(n+1)/10 else "#eee1ca")
            ink.text(" · ".join(f"{name} {min(have, need)}/{need}" for name, have, need, _ in self.needs()),
                     28, 446, 212, 18, 10, MUTED)
        else:
            done = len(s.found) == len(SHEET_IDS)
            ink.text("모든 동료를 만났어요!" if done else "설정에서 캐릭터 팩을 가져와 보세요", 16, 405, 308, 30, 14, INK, "center")
            ink.text("이제 느긋하게 함께 지내요" if done else "더 많은 동료를 만날 수 있어요", 16, 430, 308, 24, 11, MUTED, "center")
        warning = d.save_error or d.scan_error
        if warning:
            ink.text(warning, 20, 474, 300, 36, 12, "#d75842", "center", True)
            return
        ink.text("숲 토벌" if s.jobs % 4 == 3 else "풀 뽑기", 20, 474, 70, 36, 13)
        ink.bar(82, 486, 158, 12, s.progress/s.goal, GREEN)
        ink.text("🌱", 74+158*min(1, s.progress/s.goal), 478, 22, 22, 15)
        ink.text(clock(max(0, s.goal-s.progress)), 246, 474, 78, 36, 12, MUTED, "right")

    # ---- companions
    def cell(self, n):
        return 16+78.7*(n % 4), 54+92*(n//4)

    def build_dex(self, board, d, s):
        for n, key in enumerate(SHEET_IDS):
            x, y = self.cell(n)
            if key in s.found and key in d.available:
                name = SHEET_NAMES[n]
                board.tap("dex-"+key, x, y, 72, 86, f"{name}를 {d.names[d.selected]} 자리로 부르기", lambda k=key: d.choose_key(k))
        if s.target(d.available):
            board.tap("seek", 16, 478, 308, 42, "동료 찾으러 가기", d.welcome,
                      sticker("발자국을 따라가기" if s.ready(d.available) else "아직 준비가 더 필요해요", BUTTER, size=15), s.ready(d.available))

    def paint_dex(self, ink, d, s):
        ink.text(f"{len(s.found)}/{len(SHEET_IDS)}", 118, 15, 60, 28, 14, MUTED)
        tints = (PINK, SKY, BUTTER, MINT, LILAC, PEACH)
        for n, key in enumerate(SHEET_IDS):
            x, y = self.cell(n)
            found = key in s.found
            ink.box(x, y, 72, 86, 14, CARD if found else "#f8eed9", INK if key in d.slots and found else LINE)
            ink.oval(x+36, y+37, 28, 27, tints[n % 6] if found else "#efe2c8")
            ink.image(d.portrait(key, found), x+8, y+5, 56, 61)
            ink.text(d.label(key) if found else "???", x, y+65, 72, 18, 11, INK if found else MUTED, "center")
            if found and key in d.slots:
                ink.oval(x+63, y+9, 9, 9, "#f58a9b", INK, 1.5)
                ink.text(str(d.slots.index(key)+1), x+54, y, 18, 18, 11, CARD, "center")
        x, y = self.cell(11)
        ink.text("동료를 누르면\n지금 고른 자리로\n와요", x-2, y, 78, 86, 10, MUTED, "center", True)
        ink.box(16, 334, 308, 138, 15, CARD, LINE)
        if not s.target(d.available):
            ink.text("지금 찾을 수 있는 동료를 모두 만났어요!", 16, 334, 308, 138, 14, INK, "center")
            return
        ink.text("다음 동료를 만나려면", 30, 341, 200, 24, 14)
        for i, (name, have, need, color) in enumerate(self.needs()):
            yy = 368+25*i
            ink.text(name, 30, yy, 70, 22, 12)
            ink.bar(96, yy+5, 140, 12, have/need, color)
            ink.text(("✓ " if have >= need else "") + f"{have}/{need}", 240, yy, 72, 22, 12, GREEN if have >= need else MUTED, "right")
        ink.text("일을 마칠 때마다 발자국을 찾아요. 배부르고 깨끗하면 하나 더!", 26, 446, 290, 20, 10, MUTED)

    # ---- closet
    def build_wear(self, board, d, s):
        for i in range(s.friends):
            board.tap(f"friend{i}", 16+104.5*i, 54, 99, 118, f"{d.names[i]} 옷 갈아입히기", lambda i=i: d.select(i))
        for n, c in enumerate(COSTUMES):
            owned, mine = c.key in s.closet, s.wear[d.selected] == c.key
            text = "벗기" if mine else "입히기" if owned else f"{c.cost}잎"
            board.tap("wear-"+c.key, 238, 203+96*n, 74, 42, f"{c.name} " + ("벗기" if mine else "입히기" if owned else "사기"),
                      lambda k=c.key: d.dress(k), sticker(text, CARD if mine else MINT if owned else BUTTER, size=14), s.can_dress(c.key))

    def paint_wear(self, ink, d, s):
        for i in range(3):
            x, on = 16+104.5*i, i < s.friends
            chosen = on and i == d.selected
            ink.box(x, 54, 99, 118, 15, CARD if on else "#f8eed9", INK if chosen else LINE)
            ink.oval(x+49.5, 137, 30, 7, (PINK, SKY, MINT)[i] if on else "#efe2c8")
            if on:
                ink.image(d.face(i, s.care[i].nap > 0, d.desktop.tick), x+17.5, 72, 64, 69)
            ink.text(d.names[i] if on else "???", x, 148, 99, 20, 12, INK if on else MUTED, "center")
        for n, c in enumerate(COSTUMES):
            y = 180+96*n
            ink.box(16, y, 308, 90, 15, CARD, LINE)
            ink.oval(62, y+45, 34, 34, (MINT, PEACH, LILAC)[n])
            ink.image(d.costume(c.key), 28, y+8, 68, 74)
            ink.text(c.name, 108, y+13, 126, 22, 16)
            ink.text(" · ".join(c.perks), 108, y+37, 128, 18, 10, "#7a6650")
            who = s.wear.index(c.key) if c.key in s.wear else None
            ink.text(f"{d.names[who]} 착용 중" if who is not None else "옷장에 있어요" if c.key in s.closet else "아직 없어요",
                     108, y+57, 126, 18, 11, GREEN if who is not None else MUTED)
        ink.box(16, 470, 308, 50, 15, "#fdf1d6")
        ink.text(f"지금 풀 뽑기 {s.grass}잎 · 숲 토벌 {s.prize}잎", 16, 473, 308, 24, 13, INK, "center")
        ink.text("한 벌씩이라 친구끼리 나눠 입어요", 16, 495, 308, 20, 10, MUTED, "center")

    # ---- diary
    def build_log(self, board, d, s):
        exam = f"풀 뽑기 {3-s.rank}급 시험" if s.rank < 3 else "풀 뽑기 1급"
        board.tap("exam", 16, 54, 150, 46, exam, lambda: d.buy("exam"), sticker(exam, MINT, size=13), s.can_buy("exam"))
        home = "오두막 완성!" if s.house else "오두막 짓기 · 25잎"
        board.tap("cottage", 174, 54, 150, 46, home, lambda: d.buy("cottage"), sticker(home, PEACH, size=13), s.can_buy("cottage"))
        pages = max(1, math.ceil(len(s.diary)/self.LINES))
        self.log_page = min(self.log_page, pages-1)
        def turn(step):
            self.log_page = min(max(0, self.log_page+step), pages-1)
            d.refresh()
        board.tap("newer", 96, 484, 38, 34, "최근 기록", lambda: turn(-1), sticker("‹", CARD, size=18), self.log_page > 0)
        board.tap("older", 206, 484, 38, 34, "지난 기록", lambda: turn(1), sticker("›", CARD, size=18), self.log_page < pages-1)

    LINES = 9

    def paint_log(self, ink, d, s):
        note = f"시험은 일 {(s.rank+1)*3}회와 10잎이 필요해요" if s.rank < 3 else "풀 뽑기 시험을 모두 통과했어요"
        ink.text(f"{note} · 지금까지 {s.jobs}회", 20, 100, 300, 20, 11, MUTED, "center")
        ink.box(16, 124, 308, 354, 14, CARD, LINE)
        for i in range(self.LINES):
            ink.box(28, 162+38*i, 284, 1, 0, "#f0e2c6")
        ink.box(40, 126, 1.5, 350, 0, "#f7c3cb")
        for i, line in enumerate(s.diary[self.log_page*self.LINES:][:self.LINES]):
            when, _, what = d.display(line).partition("  ")
            if not what:
                when, what = "", when
            ink.text(when, 50, 126+38*i, 264, 15, 10, MUTED)
            ink.text(what, 50, 140+38*i, 264, 20, 13)
        ink.text(f"{self.log_page+1} / {max(1, math.ceil(len(s.diary)/self.LINES))}", 134, 482, 72, 34, 13, MUTED, "center")

    def build_set(self, board, d, s):
        self.settings(board, 54)

    def paint_set(self, ink, d, s):
        self.settings_notes(ink)


GLYPHS = {
    "feed": ("....#....", "...###...", "..#####..", "..#####..", ".#######.", ".##...##.", "###...###", "###...###", "........."),
    "wash": ("....#....", "...###...", "..#####..", ".#######.", ".##.####.", ".##.####.", ".#######.", "..#####..", "........."),
    "pat": (".........", ".##...##.", "####.####", "#########", "#########", ".#######.", "..#####..", "...###...", "....#...."),
    "nap": ("...###...", ".###.....", ".##......", "###......", "###......", "###.....#", ".###..##.", "..#####..", "........."),
    "stat": (".......##", ".......##", "....##.##", "....##.##", ".##.##.##", ".##.##.##", ".##.##.##", ".##.##.##", "........."),
    "dex": ("..#...#..", ".###.###.", ".###.###.", "#.#...#.#", "##.###.##", "#.#####.#", "..#####..", "..#####..", "........."),
    "work": (".......##", "....####.", "..######.", ".#######.", ".######..", ".#####...", ".####....", "#........", "........."),
    "set": ("...###...", ".#.###.#.", ".#######.", "###...###", "###...###", "###...###", ".#######.", ".#.###.#.", "...###..."),
}


class Egg(Look):
    """An original pocket pet gadget: three buttons, eight icons and a tiny screen."""
    family = "Galmuri11"
    ICONS = (("feed", "밥 주기"), ("wash", "씻기기"), ("pat", "쓰다듬기"), ("nap", "재우기"),
             ("stat", "상태 보기"), ("dex", "동료 찾기"), ("work", "할 일과 옷장"), ("set", "설정"))

    def __init__(self, panel):
        super().__init__(panel)
        self.cursor, self.index = 0, 0

    def spot(self, n):
        return 94+50.7*(n % 4), 158 if n < 4 else 316

    def build(self, board):
        d, s = self.d, self.d.s
        if self.page == "set":
            board.tap("back", 16, 12, 78, 34, "게임기로 돌아가기", lambda: self.go("home"), sticker("‹ 뒤로", BUTTER, size=11))
            self.settings(board, 54)
            return
        for n, (key, name) in enumerate(self.ICONS):
            x, y = self.spot(n)
            board.tap("icon-"+key, x-18, y-13, 36, 26, name, lambda n=n: self.press(n))
        for key, x, y, name, action in (("a", 112, 392, "고르기", self.select), ("b", 170, 404, "확인", self.confirm),
                                        ("c", 228, 392, "뒤로", self.back)):
            def draw(ink, w, h, b):
                if not b.isDown():
                    ink.oval(w/2, h/2+3, 17, 17, "#c98a3d", INK)
                ink.oval(w/2, h/2+(2 if b.isDown() else 0), 17, 17, BUTTER, INK)
                ink.oval(w/2-5, h/2-6+(2 if b.isDown() else 0), 5, 3, "#fff6d2")
            board.tap("egg-"+key, x-21, y-21, 42, 44, name, action, draw)
        for i in range(3):
            on = i < s.friends
            def chip(ink, w, h, b, i=i, on=on):
                chosen = i == d.selected and on
                ink.box(1.5, 1.5, w-3, h-3, 15, BUTTER if chosen else CARD, INK if chosen else LINE)
                if on:
                    ink.image(d.face(i, s.care[i].nap > 0, 0), 6, 3, 28, 30)
                ink.text(d.names[i] if on else "???", 34 if on else 0, 0, w-40 if on else w, h, 11, INK if on else MUTED, "left" if on else "center")
            board.tap(f"friend{i}", 14+105.3*i, 508, 101, 38, d.names[i] if on else "아직 만나지 못한 동료", lambda i=i: d.select(i), chip, on)

    # A moves, B does, C goes back.
    def items(self):
        return {"dex": len(SHEET_IDS), "work": 3+len(COSTUMES), "stat": 2}.get(self.page, 1)

    def select(self):
        if self.page == "home":
            self.cursor = (self.cursor+1) % 8
        else:
            self.index = (self.index+1) % self.items()
        self.d.refresh()

    def confirm(self):
        d, s = self.d, self.d.s
        if self.page == "home":
            self.press(self.cursor)
        elif self.page == "dex":
            key = SHEET_IDS[self.index]
            if key in s.found:
                d.choose_key(key)
            elif key == s.target(d.available):
                d.welcome()
        elif self.page == "work" and self.index in (1, 2):
            d.buy(("exam", "cottage")[self.index-1])
        elif self.page == "work" and self.index > 2:
            d.dress(COSTUMES[self.index-3].key)

    def back(self):
        if self.page == "home":
            self.d.select((self.d.selected+1) % self.d.s.friends)
        else:
            self.go("home")

    def press(self, n):
        self.cursor = n
        key, d, s = self.ICONS[n][0], self.d, self.d.s
        if key in ("stat", "dex", "work", "set"):
            self.index = 0
            if key == "dex" and s.target(d.available):
                self.index = SHEET_IDS.index(s.target(d.available))
            self.go("home" if self.page == key else key)
            return
        self.page = "home"
        d.feed() if key == "feed" else d.tend(key)
        d.refresh()

    def paint(self, ink):
        d, s, p = self.d, self.d.s, ink.p
        back = QLinearGradient(0, 0, W, H)
        back.setColorAt(0, QColor("#d9f0ea"))
        back.setColorAt(1, QColor("#e6dcf6"))
        ink.box(0, 0, W, H, 0, back)
        for i, x in enumerate(range(12, W, 28)):
            for y in range(12+(i % 2)*14, H, 28):
                ink.oval(x, y, 3, 3, QColor(255, 255, 255, 120))
        if self.page == "set":
            ink.text("설정", 110, 12, 120, 34, 16, INK, "center")
            self.settings_notes(ink)
            return
        for i in range(12):
            ink.oval(184+i*14.5, 25-math.sin(i/2.6)*9, 4.5, 4.5, (BUTTER, PINK, SKY)[i % 3], INK, 1.6)
        ink.oval(170, 30, 12, 12, None, INK, 7)
        ink.oval(170, 30, 12, 12, None, "#e9c46a", 3.5)
        egg = QPainterPath(QPointF(170, 38))
        egg.cubicTo(258, 38, 326, 170, 326, 292)
        egg.cubicTo(326, 416, 258, 482, 170, 482)
        egg.cubicTo(82, 482, 14, 416, 14, 292)
        egg.cubicTo(14, 170, 82, 38, 170, 38)
        shell = QLinearGradient(40, 40, 300, 480)
        shell.setColorAt(0, QColor("#ffd9df"))
        shell.setColorAt(1, QColor("#f294a8"))
        p.save()
        p.translate(0, 5)
        ink.path(egg, "#c9677d", INK, 3)
        p.restore()
        ink.path(egg, shell, INK, 3)
        shine = QPainterPath(QPointF(62, 176))
        shine.cubicTo(76, 122, 100, 86, 126, 68)
        ink.path(shine, None, QColor(255, 255, 255, 170), 8)
        ink.text("CHIIROAM", 100, 88, 140, 24, 16, "#a8475e", "center")
        ink.box(52, 124, 236, 228, 38, "#fff3dc", INK, 3)
        ink.box(70, 142, 200, 192, 12, LCD, INK, 3)
        p.save()
        clip = QPainterPath()
        clip.addRoundedRect(QRectF(71.5, 143.5, 197, 189), 10, 10)
        p.setClipPath(clip)
        for n, (key, _) in enumerate(self.ICONS):
            x, y = self.spot(n)
            self.glyph(ink, GLYPHS[key], x-9, y-9, 2, LCD_DARK if (n == self.cursor or key == self.page) else "#adbb88")
        ink.box(78, 174, 184, 1.5, 0, "#b3c18f")
        ink.box(78, 300, 184, 1.5, 0, "#b3c18f")
        getattr(self, "lcd_"+self.page)(ink, d, s)
        p.restore()
        for text, x, y in (("고르기", 112, 418), ("확인", 170, 430), ("친구" if self.page == "home" else "뒤로", 228, 418)):
            ink.text(text, x-30, y, 60, 16, 11, "#8f3a4f", "center")
        ink.text(f"🍃 {s.coins}", 120, 450, 100, 18, 11, "#8f3a4f", "center")
        warning = d.save_error or d.scan_error
        if warning:
            ink.text(warning, 10, 548, 320, 18, 11, "#c4452f", "center")

    def glyph(self, ink, rows, x, y, k, color):
        ink.p.setRenderHint(QPainter.RenderHint.Antialiasing, False)
        for j, row in enumerate(rows):
            for i, c in enumerate(row):
                if c == "#":
                    ink.p.fillRect(QRectF(round(x)+i*k, round(y)+j*k, k, k), QColor(color))
        ink.p.setRenderHint(QPainter.RenderHint.Antialiasing, True)

    def say(self, ink, s, y, size=11, align="center", color=LCD_DARK):
        ink.text(s, 82, y, 176, 18, size, color, align)

    def meter(self, ink, name, value, y):
        self.say(ink, name, y, 11, "left")
        for n in range(10):
            ink.box(134+n*12, y+4, 9, 9, 0, LCD_DARK if value >= (n+1)*10 else "#adbb88")

    def lcd_home(self, ink, d, s):
        tick, c = d.desktop.tick, s.care[d.selected]
        asleep = c.nap > 0
        busy = tick < d.desktop.effect_until[d.selected]
        eating = tick < d.desktop.meal_until
        x = 170 if asleep or busy or eating else 170+round(math.sin(tick/14)*30/4)*4
        y = 4 if tick % 8 < 4 and not asleep else 0
        ink.image(d.pixels(d.selected, asleep, tick), x-48, 198-y, 96, 104)
        self.say(ink, d.names[d.selected], 177, 11, "left")
        self.say(ink, c.feeling(s.fullness).split(" · ")[0], 177, 11, "right")
        if asleep:
            self.say(ink, "z Z", 204, 22, "right")
        elif eating:
            self.glyph(ink, GLYPHS["feed"], 224, 236-y, 3, LCD_DARK)
        elif busy:
            self.glyph(ink, GLYPHS["wash" if d.desktop.marks[d.selected] == "🫧" else "pat"], 226, 206-y, 3, LCD_DARK)

    def lcd_stat(self, ink, d, s):
        c = s.care[d.selected]
        self.say(ink, d.names[d.selected], 178)
        if self.index == 0:
            for i, (name, v) in enumerate((("배부름", s.fullness), ("청결", c.clean), ("기운", c.energy), ("애정", c.love))):
                self.meter(ink, name, v, 200+22*i)
        else:
            self.say(ink, f"주먹밥 {s.riceTokens//1_000_000}/5개", 206)
            self.say(ink, f"먹은 끼니 {s.meals}번", 230)
            self.say(ink, "낮잠 " + (clock(c.nap) if c.nap else "안 자는 중"), 254)

    def lcd_dex(self, ink, d, s):
        key = SHEET_IDS[self.index]
        found, target = key in s.found, key == s.target(d.available)
        ink.image(d.lcd_portrait(key, found), 80, 196, 84, 91)
        self.say(ink, f"{self.index+1}/{len(SHEET_IDS)}", 178, 11, "left")
        self.say(ink, d.label(key) if found else "???", 178, 11, "right")
        if target:
            for i, (name, have, need, _) in enumerate(self.needs()):
                self.say(ink, f"{name.split()[0]} {have}/{need}", 200+20*i, 11, "right")
            self.say(ink, "확인: 찾기" if s.ready(d.available) else "더 모으기", 272, 11, "right")
        elif found:
            self.say(ink, "함께 있어요" if key in d.slots else "확인: 부르기", 236, 11, "right")
        else:
            self.say(ink, "아직 멀리", 226, 11, "right")
            self.say(ink, "있어요", 246, 11, "right")

    def lcd_work(self, ink, d, s):
        if self.index > 2:
            c = COSTUMES[self.index-3]
            ink.image(d.costume(c.key, True), 80, 196, 84, 91)
            self.say(ink, c.name, 178)
            for n, perk in enumerate(c.perks):
                self.say(ink, perk, 200+20*n, 11, "right")
            owned, mine = c.key in s.closet, s.wear[d.selected] == c.key
            self.say(ink, "확인: 벗기" if mine else "확인: 입히기" if owned else f"확인: {c.cost}잎" if s.can_dress(c.key) else f"{c.cost}잎 필요", 272, 11, "right")
            return
        self.say(ink, ("하는 일", "시험", "오두막")[self.index], 178)
        if self.index == 0:
            self.say(ink, "숲 토벌" if s.jobs % 4 == 3 else "풀 뽑기", 202)
            self.meter(ink, "진행", s.progress/s.goal*100, 226)
            self.say(ink, f"{clock(max(0, s.goal-s.progress))} 남음", 250)
            self.say(ink, f"발자국 {s.footprints}개", 274)
        elif self.index == 1:
            if s.rank == 3:
                self.say(ink, "풀 뽑기 1급!", 226)
            else:
                self.say(ink, f"풀 뽑기 {3-s.rank}급", 206)
                self.say(ink, f"일 {s.jobs}/{(s.rank+1)*3}회 · 10잎", 230)
                self.say(ink, "확인: 시험 보기" if s.can_buy("exam") else "아직 부족해요", 262)
        else:
            self.say(ink, "완성했어요!" if s.house else "25잎이 필요해요", 214)
            if not s.house:
                self.say(ink, "확인: 짓기" if s.can_buy("cottage") else "잎을 더 모아요", 246)


def tint(pix, color):
    """Silhouette of a companion nobody has met yet."""
    out = QPixmap(pix)
    with QPainter(out) as p:
        p.setCompositionMode(QPainter.CompositionMode.CompositionMode_SourceIn)
        p.fillRect(out.rect(), QColor(color))
    return out


def dots(pix, silhouette=False):
    """Reduce a frame to the three shades of the pocket screen."""
    small = pix.toImage().scaled(*((64, 64) if pix.width() == 256 else (48, 52)), Qt.IgnoreAspectRatio, Qt.SmoothTransformation).convertToFormat(QImage.Format_ARGB32)
    dark, mid, light = (QColor(c).rgba() for c in (LCD_DARK, LCD_MID, LCD_LIGHT))
    for y in range(small.height()):
        for x in range(small.width()):
            c = small.pixelColor(x, y)
            if c.alpha() < 120:
                small.setPixel(x, y, 0)
            else:
                v = c.lightnessF()
                small.setPixel(x, y, mid if silhouette else dark if v < 0.5 else mid if v < 0.8 else light)
    return QPixmap.fromImage(small)

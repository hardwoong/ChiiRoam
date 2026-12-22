"""ChiiRoam Windows desktop and notification-area dashboard."""
import ctypes
import json
import math
import os
import queue
import sys
import tempfile
import threading
import time
import zipfile
from datetime import datetime
from pathlib import Path

from PySide6.QtCore import QLockFile, QPointF, QRect, QRectF, QSize, Qt, QTimer, QUrl
from PySide6.QtGui import (QColor, QDesktopServices, QFont, QFontDatabase, QIcon, QImageReader, QPainter, QPainterPath,
    QPen, QPixmap, QPolygonF)
from PySide6.QtWidgets import (QApplication, QFileDialog, QFrame, QMenu, QMessageBox, QScrollArea,
    QSystemTrayIcon, QVBoxLayout, QWidget)

import look
import pack
import stage
import updates
import wear
from hunt import BUSH, Hunt, LANDED, order
from meadow import GLIDERS, Meadow, NAMES, SHEET_IDS, SHEET_NAMES, TAILED, choose, resolve
from token_tracker import TokenTracker
from walker import Walker, cell


LENGTHS = (6, 8, 8, 4, 5, 8, 6, 6, 6)


def frames(folder, slots):
    source = json.loads(Path(__file__).with_name("frames.json").read_text())
    result = {}
    for i, poses in enumerate(source):
        for j, pixels in enumerate(poses):
            path = folder / f"{i}-{j}.png"
            pix = QPixmap(str(path)) if path.is_file() else QPixmap()
            if pix.isNull():
                pix = QPixmap(20, 20)
                pix.fill(Qt.transparent)
                with QPainter(pix) as p:
                    for n, color in enumerate(pixels):
                        if color >= 0:
                            p.fillRect(n % 20, n // 20, 1, 1, QColor.fromRgb(color))
            result[i, j] = pix
    wear.load(folder)
    for i, key in enumerate(slots):
        path = folder / key / "spritesheet.png"
        if not path.is_file():
            continue
        sheet = QPixmap(str(path))
        if sheet.size() != QSize(1536, 2288):
            continue
        result[i, "sheet"] = sheet
        result[i, "key"] = key
        result[i, "glides"] = key in GLIDERS
        result[i, "tailed"] = key in TAILED
        for j, (row, col) in enumerate(((0, 0), (1, 0), (2, 0), (0, 2))):
            result[i, j] = sheet.copy(col*192, row*208, 192, 208)
    return result


class Desktop(QWidget):
    """Transparent, click-through window over the desktop. Only the areas around friends are repainted."""
    def __init__(self, state, sprites):
        super().__init__(None, Qt.Tool | Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus |
                         Qt.WindowTransparentForInput | Qt.WindowStaysOnBottomHint)
        self.setAttribute(Qt.WA_TranslucentBackground)
        self.setAttribute(Qt.WA_ShowWithoutActivating)
        self.s = state
        self.sprites = sprites
        self.tick = self.cheer = self.meal_until = 0
        self.effect_until = [0, 0, 0]
        self.marks = ["", "", ""]
        self.walkers = None
        self.range = self.housed = None
        self.before = [(0, 0)]*3
        self.shown = [QRect()]*4
        self.foe = None
        self.foe_kind, self.foe_sheet = BUSH, None
        self.pick_foe = lambda: (BUSH, None)
        self.stepped = 0.0
        self.screen_ref = None
        self.reposition()
        QApplication.instance().primaryScreenChanged.connect(self.reposition)
        self.glide = QTimer(self)
        self.glide.timeout.connect(self.blend)

    def reposition(self, *_):
        screen = QApplication.primaryScreen()
        if not screen:
            return
        if screen is not self.screen_ref:
            self.screen_ref = screen
            screen.availableGeometryChanged.connect(self.reposition)
        self.setGeometry(screen.availableGeometry())

    def showEvent(self, event):
        super().showEvent(event)
        self.glide.start(33)
        if sys.platform == "win32":
            # Layered, click-through tool window that never activates or steals focus.
            user = ctypes.windll.user32
            hwnd = ctypes.c_void_p(int(self.winId()))
            style = user.GetWindowLongW(hwnd, -20)
            user.SetWindowLongW(hwnd, -20, style | 0x80000 | 0x20 | 0x80 | 0x08000000)
            user.SetWindowPos(hwnd, 1, 0, 0, 0, 0, 0x33)

    def hideEvent(self, event):
        self.glide.stop()
        super().hideEvent(event)

    def free(self, i):
        return not self.s.care[i].nap and self.tick >= max(self.effect_until[i], self.meal_until, self.cheer)

    def outfit(self, i):
        """Costume and the name its fit is stored under."""
        return self.s.wear[i], self.sprites.get((i, "key"), str(i))

    def step(self):
        self.tick += 1
        w, h = self.width(), self.height() if self.s.wide else min(172, self.height())
        if self.walkers is None or self.range != self.s.wide:
            self.range = self.s.wide
            self.walkers = [Walker(i, w, h) for i in range(3)]
            self.foe = None
        self.track(w, h)
        for i in range(self.s.friends):
            one = self.walkers[i]
            self.before[i] = one.x, one.y
            post = self.foe.posts[i] if self.foe and self.foe.won is None and i < len(self.foe.posts) else None
            if post and self.free(i):
                one.rush(self.foe.x+post[0], self.foe.y+post[1], w, h)
            elif self.free(i):
                one.step(w, h, [(o.x, o.y) for n, o in enumerate(self.walkers[:self.s.friends]) if n != i])
        self.stepped = time.monotonic()
        if self.housed != self.s.house:
            self.housed = self.s.house
            self.update()
        for rect in self.shown:
            self.update(rect)

    def track(self, w, h):
        """Bring the foe in, keep its health current and clear it away afterwards."""
        left = self.s.hunt_left
        if self.foe and self.foe.won is not None:
            if self.tick > self.foe.won+22:
                self.foe = None
        elif left is None:
            self.foe = None
        else:
            group = [None if self.s.care[i].nap else (self.walkers[i].x, self.walkers[i].y) for i in range(self.s.friends)]
            if self.foe is None and any(group):
                self.foe = Hunt(self.tick, left, group, w, h)
                self.foe_kind, self.foe_sheet = self.pick_foe()
            if self.foe:
                self.foe.left = left
                called = [i for i in range(min(self.s.friends, len(self.foe.posts))) if self.foe.posts[i]]
                ready = sum(map(self.staged, called))
                if self.foe.start is None and ready and (ready == len(called) or self.tick > self.foe.born+150):
                    self.foe.start = (self.tick-self.foe.born)*3
        if not self.foe:
            self.foe_sheet = None  # Only kept in memory while its owner is on screen.

    def finish_hunt(self):
        if self.foe and self.foe.won is None:
            self.foe.won = self.tick

    def clock(self):
        """Frames since the foe turned up, 30 a second."""
        return (self.tick-self.foe.born+min(1, max(0, (time.monotonic()-self.stepped)/0.1)))*3

    def staged(self, i):
        """Friends in place are drawn on the stage. After the win a leap still gets to finish."""
        f = self.foe
        if not f or i >= min(len(f.posts), self.s.friends) or not f.posts[i] or self.s.care[i].nap:
            return False
        if f.won is None:
            return self.free(i) and not self.walkers[i].moving
        end = (f.won-f.born)*3
        u = f.phase(i, end)
        return u >= 1 and u+self.clock()-end < LANDED

    def spot(self, i):
        """Position blended between two steps, so walking looks smooth."""
        part = min(1, (time.monotonic()-self.stepped)/0.1)
        (x, y), one = self.before[i], self.walkers[i]
        return x+(one.x-x)*part, y+(one.y-y)*part

    def blend(self):
        if self.walkers is None:
            return
        for i in range(3):
            old = self.shown[i]
            x, y = self.spot(i) if i < self.s.friends else (-999, -999)
            self.shown[i] = QRect(round(x)-80, round(self.height()-y)-144, 160, 150)
            if old != self.shown[i]:
                self.update(old.united(self.shown[i]))
        old = self.shown[3]
        self.shown[3] = QRect(round(self.foe.x)-stage.FEET[0], round(self.height()-self.foe.y)-stage.FEET[1],
                              stage.WIDTH, stage.HEIGHT) if self.foe else QRect()
        if self.foe or old != self.shown[3]:
            self.update(old.united(self.shown[3]))

    def paintEvent(self, event):
        with QPainter(self) as p:
            p.setCompositionMode(QPainter.CompositionMode.CompositionMode_Source)
            p.fillRect(event.rect(), Qt.transparent)
            p.setCompositionMode(QPainter.CompositionMode.CompositionMode_SourceOver)
            if self.s.house and event.rect().intersects(QRect(0, self.height()-110, 120, 110)):
                font = QFont("Segoe UI Emoji")
                font.setPixelSize(75)
                p.setFont(font)
                p.drawText(10, self.height()-15, "🛖")
            if self.walkers is None:
                return
            # Lower on screen means closer, so those are painted last.
            cast = [(-self.walkers[i].y, i) for i in range(self.s.friends) if not self.staged(i)]
            cast += ([(-self.foe.y, 3)] if self.foe else [])
            for _, i in sorted(cast):
                stage.paint(p, self) if i == 3 else self.paint_friend(p, i)

    def paint_friend(self, p, i):
        one, tick = self.walkers[i], self.tick
        x, y = self.spot(i)
        x = round(x)-36
        asleep = self.s.care[i].nap > 0 or (one.dozing and self.free(i))
        reacting = not self.s.care[i].nap and tick < self.effect_until[i]
        eating = not self.s.care[i].nap and not reacting and tick < self.meal_until
        cheering = tick < self.cheer
        walking = one.moving and self.free(i)
        row, gaze = cell(one.dx, one.dy)
        t = tick/10
        bob = 0 if asleep else abs(math.sin(t*8))*18 if cheering or reacting else \
            abs(math.sin(t*7))*(4 if gaze is None else 9) if walking else 0
        bottom = round(self.height()-y-bob)
        air = 0 if asleep else 2 if cheering or reacting else 1 if walking else 0
        text = "zZ" if asleep else "♪" if cheering and i == 0 and not reacting and not eating else ""
        if not text and self.s.fullness < 30 and i == 0 and tick % 200 < 36 and self.free(i):
            text = "배고파요"
        if walking and self.foe and self.foe.won is None and i < len(self.foe.posts) and self.foe.posts[i]:
            text = "!"
        p.save()
        p.translate(x+36, bottom)
        sheet = self.sprites.get((i, "sheet"))
        if sheet is None:
            p.scale(-1 if one.dx < 0 else 1, 1)
            pix = self.sprites[i, 3 if asleep else 1+tick//3 % 2 if walking else 0]
            wear.paint(p, QRectF(-36, -72, 72, 72), pix, QRectF(pix.rect()), *self.outfit(i), (0, 0), tick, air)
        else:
            if asleep:
                row, col = 0, 2
            elif walking and gaze is not None:
                if self.sprites[i, "tailed"] and 0 < gaze < 8:
                    # Looks to the right are mirrored left ones, so the tail stays behind.
                    p.scale(-1, 1)
                    gaze = 16-gaze
                row, col = 9+gaze//8, gaze % 8
            else:
                row = (3 if self.marks[i] == "♥" else 4) if reacting else 7 if eating else 4 if cheering else row if walking else 0
                col = (tick // (2 if row == 0 else 1)) % LENGTHS[row]
                if row in (1, 2) and self.sprites[i, "glides"]:
                    # Walk upright with the left gaze cell, mirrored to the right so the tail stays behind.
                    if row == 1:
                        p.scale(-1, 1)
                    row, col = 10, 4
            p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
            wear.paint(p, QRectF(-42, -91, 84, 91), sheet, QRectF(192*col, 208*row, 192, 208), *self.outfit(i), (row, col), tick, air)
        p.restore()
        if reacting or eating:
            bite = tick % 8 < 4
            font = QFont("Segoe UI Emoji")
            font.setPixelSize(21 if reacting else 20 if bite else 16)
            p.setFont(font)
            p.setPen(QColor("#ec5279"))
            if reacting:
                p.drawText(x+26, bottom-54-round((24-self.effect_until[i]+tick)*0.65), self.marks[i])
            else:
                p.drawText(x+42, bottom-(18 if bite else 12), "🍙" if self.meal_until-tick > 10 else "♥")
        if text and not reacting and not eating:
            if text == "zZ":
                for n in range(3):
                    k = (t/3+n/3) % 1
                    stage.mark(p, "z", x+60+k*16+math.sin(k*7)*3, bottom-58-k*40, 11+k*9, "#7288c4", min(1, math.sin(k*math.pi)*1.8), 8-k*16)
            elif text == "♪":
                stage.note(p, x+70+math.sin(t*5)*4, bottom-72, math.sin(t*5)*-14)
            elif text == "!":
                stage.mark(p, text, x+70, bottom-66-abs(math.sin(t*9))*7, 27, "#f0635f", turn=10)
            else:
                stage.mark(p, text, x+36, bottom-92-math.sin(t*4)*1.5, 14, "#b0692f")


class Dashboard(QWidget):
    """Rules and side effects. Everything visible lives in look.py."""
    def __init__(self, root, smoke=False):
        super().__init__(None, Qt.Tool | Qt.WindowStaysOnTopHint)
        look.load_fonts()
        self.setWindowTitle("ChiiRoam")
        self.root = root
        self.file = root / "state.json"
        self.skins = root / "Sprites"
        self.skins.mkdir(parents=True, exist_ok=True)
        self.s = Meadow.load(self.file)
        self.version = updates.CURRENT
        self.shown_meals = self.s.meals
        self.available = self.find_sheets()
        self.slots = resolve(self.s.characters, self.usable())
        self.desktop = Desktop(self.s, frames(self.skins, self.slots))
        self.desktop.pick_foe = self.pick_foe
        self.names = self.slot_names()
        self.cache = {}
        self.hour = None
        self.selected = 0
        self.checking = False
        self.update_text = self.save_error = self.scan_error = ""
        self.update_results = queue.Queue()
        self.tracker = TokenTracker()
        self.scans = queue.Queue()
        self.busy = False
        self.generation = 0
        self.next_scan = 0
        self.last = self.saved = time.monotonic()
        self.desktop.show()
        self.scroll = QScrollArea(self)
        self.scroll.setFrameShape(QFrame.Shape.NoFrame)
        self.scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        outer = QVBoxLayout(self)
        outer.setContentsMargins(0, 0, 0, 0)
        outer.addWidget(self.scroll)
        self.board = look.Board(self)
        self.scroll.setWidget(self.board)
        self.tray = QSystemTrayIcon(QIcon(self.desktop.sprites[0, 0]), self)
        self.menu = QMenu(self)
        self.menu.addAction("ChiiRoam 열기", self.open_panel)
        self.menu.addAction("숨기기 / 보이기", self.toggle_desktop)
        self.menu.addAction("종료", self.quit)
        self.tray.setContextMenu(self.menu)
        self.tray.activated.connect(self.activated)
        self.fit()
        self.refresh()
        if not smoke:
            self.tray.show()
            self.timer = QTimer(self)
            self.timer.timeout.connect(self.step)
            self.timer.start(100)
            QApplication.instance().aboutToQuit.connect(self.save)
            if not QSystemTrayIcon.isSystemTrayAvailable():
                self.open_panel()

    # ---- window
    def activated(self, reason):
        if reason == QSystemTrayIcon.ActivationReason.Trigger:
            if self.isVisible():
                self.hide()
            else:
                self.open_panel()

    def fit(self):
        r = QApplication.primaryScreen().availableGeometry()
        height = min(r.height()-48, look.H)
        self.setFixedSize(look.W + (0 if height == look.H else 16), height)
        self.move(r.right()-self.width()-12, max(r.top(), r.bottom()-self.height()-12))

    def open_panel(self):
        self.fit()
        self.show()
        self.refresh()
        self.raise_()
        self.activateWindow()

    def refresh(self):
        self.board.sync()
        self.tray.setToolTip(f"ChiiRoam · {self.names[0]}와 산책 중")

    def quit(self):
        QApplication.instance().quit()

    def toggle_desktop(self):
        self.desktop.setVisible(not self.desktop.isVisible())
        self.refresh()

    def open_folder(self):
        QDesktopServices.openUrl(QUrl.fromLocalFile(str(self.skins)))

    def open_releases(self):
        QDesktopServices.openUrl(QUrl(updates.RELEASES))

    def open_pack_page(self):
        QDesktopServices.openUrl(QUrl(pack.PAGE))

    def toggle_range(self):
        self.s.wide = not self.s.wide
        self.save()

    def set_theme(self, theme):
        self.s.theme = theme
        self.board.look.page = "home"
        self.save()

    # ---- pictures
    def pick_foe(self):
        for kind in order(self.s.jobs//4, self.slots):
            if kind[0] in self.available:
                sheet = QPixmap(str(self.skins/kind[0]/"spritesheet.png"))
                if not sheet.isNull():
                    return kind, sheet
        return BUSH, None

    def usable(self):
        return [key for key in self.available if key in self.s.found]

    def label(self, key):
        n = SHEET_IDS.index(key)
        return SHEET_NAMES[n] if key in self.available or n > 2 else NAMES[n]

    def art(self, key):
        """Neutral frame of a companion, or a built-in spirit when the pack is missing."""
        if ("art", key) not in self.cache:
            if key in self.available:
                sheet = QPixmap(str(self.skins / key / "spritesheet.png"))
                pix = sheet.copy(0, 0, 192, 208)
            else:
                pix = frames(self.skins, ["", "", ""])[SHEET_IDS.index(key) % 3, 0]
            self.cache["art", key] = pix
        return self.cache["art", key]

    def portrait(self, key, found):
        name = "found" if found else "shadow"
        if (name, key) not in self.cache:
            self.cache[name, key] = self.art(key) if found else look.tint(self.art(key), "#cbb893")
        return self.cache[name, key]

    def lcd_portrait(self, key, found):
        if ("lcd", key, found) not in self.cache:
            self.cache["lcd", key, found] = look.dots(self.art(key), not found)
        return self.cache["lcd", key, found]

    def face(self, i, asleep, tick):
        sheet = self.desktop.sprites.get((i, "sheet"))
        if sheet is None:
            col, make = 3 if asleep else 0, lambda: self.desktop.sprites[i, col]
        else:
            col = 2 if asleep else (tick//3) % LENGTHS[0]
            make = lambda: sheet.copy(192*col, 0, 192, 208)
        item, key = self.desktop.outfit(i)
        if ("face", i, col, item) not in self.cache:
            pix = make()
            self.cache["face", i, col, item] = wear.dressed(pix, item, key, (0, col)) if item else pix
        return self.cache["face", i, col, item]

    def pixels(self, i, asleep, tick):
        col = 2 if asleep else (tick//3) % LENGTHS[0]
        item = self.s.wear[i]
        if ("pixels", i, col, item) not in self.cache:
            self.cache["pixels", i, col, item] = look.dots(self.face(i, asleep, tick))
        return self.cache["pixels", i, col, item]

    def costume(self, key, lcd=False):
        """A costume on its own, for the closet."""
        if ("costume", key, lcd) not in self.cache:
            pix = wear.hanger(key)
            self.cache["costume", key, lcd] = look.dots(pix) if lcd else pix
        return self.cache["costume", key, lcd]

    def slot_names(self):
        return [SHEET_NAMES[SHEET_IDS.index(key)] if (i, "sheet") in self.desktop.sprites else NAMES[i]
                for i, key in enumerate(self.slots)]

    def display(self, line):
        for before, after in zip(NAMES, self.names):
            line = line.replace(before, after)
        return line

    def find_sheets(self):
        return [key for key in SHEET_IDS if
                QImageReader(str(self.skins / key / "spritesheet.png")).size() == QSize(1536, 2288)]

    # ---- companions
    def pick_pack(self):
        source, _ = QFileDialog.getOpenFileName(
            self, "캐릭터 팩 가져오기", str(Path.home() / "Downloads"), "캐릭터 팩 (*.zip)")
        if not source:
            return
        try:
            self.import_pack(source)
        except pack.PackError as error:
            QMessageBox.warning(self, "ChiiRoam", str(error))
        else:
            QMessageBox.information(self, "ChiiRoam", f"{self.names[0]}가 놀러 왔어요!\n다른 동료는 발자국을 모아 찾아보세요.")

    def import_pack(self, source):
        added = pack.install(source, self.skins)
        self.available = self.find_sheets()
        self.use(resolve(self.slots if any(self.slots) else self.s.characters, self.usable()))
        self.celebrate()
        return added

    def choose_key(self, key):
        if key not in self.usable() or key == self.slots[self.selected]:
            return
        self.s.diary = [self.display(line) for line in self.s.diary]
        self.use(choose(self.slots, self.selected, key))

    def use(self, slots):
        self.slots = slots
        self.s.characters = self.slots.copy()
        self.desktop.sprites = frames(self.skins, self.slots)
        self.names = self.slot_names()
        self.cache = {}
        self.tray.setIcon(QIcon(self.desktop.sprites[0, 0]))
        self.desktop.update()
        self.save()

    def welcome(self):
        key = self.s.welcome(self.available)
        if key:
            self.use(resolve(self.slots if any(self.slots) else self.s.characters, self.usable()))
            self.celebrate()

    def restart(self):
        answer = QMessageBox.question(self, "ChiiRoam", "치이카와 한 명과 처음부터 시작할까요?\n지금 기록은 백업 파일로 남겨 둡니다.")
        if answer == QMessageBox.StandardButton.Yes:
            self.start_over()

    def start_over(self):
        self.save()
        backup = self.root / f"state-backup-{datetime.now():%Y%m%d-%H%M%S}.json"
        try:
            backup.write_bytes(self.file.read_bytes())
        except OSError:
            self.save_error = "백업을 만들지 못해 그대로 두었어요."
            self.refresh()
            return
        theme, self.s = self.s.theme, Meadow(theme=self.s.theme)
        self.generation += 1
        self.desktop.s = self.s
        self.shown_meals = self.selected = 0
        self.use(resolve([], self.usable()))
        self.board.looks[theme].page = "home"
        self.celebrate()

    # ---- care
    def select(self, i):
        self.selected = i
        self.refresh()

    def tend(self, action):
        i = self.selected
        if self.s.tend(i, action):
            self.desktop.effect_until[i] = self.desktop.tick + 24
            self.desktop.marks[i] = {"wash": "🫧", "pat": "♥", "nap": "☀️"}[action]
            self.save()

    def feed(self):
        self.s.feed()
        self.save()

    def save(self):
        if self.s.meals != self.shown_meals:
            self.desktop.meal_until = self.desktop.tick + 36
            self.desktop.cheer = self.desktop.tick + 10
            self.shown_meals = self.s.meals
        try:
            self.s.save(self.file)
            self.save_error = ""
        except OSError:
            self.save_error = "진행 기록을 저장하지 못했어요."
        self.saved = time.monotonic()
        self.refresh()

    def celebrate(self):
        won = self.desktop.foe and self.desktop.foe.won is not None
        self.desktop.cheer = self.desktop.tick + (34 if won else 17)
        self.save()

    def dress(self, key):
        bought = key not in self.s.closet
        if self.s.dress(self.selected, key):
            self.celebrate() if bought else self.save()

    def buy(self, key):
        if self.s.buy(key):
            self.celebrate()

    # ---- background work
    def tracking(self, enabled):
        self.generation += 1
        self.s.tracking = enabled
        self.s.totals = []
        self.scan_error = ""
        self.next_scan = 0
        self.save()

    def scan(self, generation):
        try:
            result = self.tracker.scan_today()
        except Exception:
            result = None
        self.scans.put((generation, result))

    def check_updates(self):
        self.checking = True
        self.update_text = ""
        self.refresh()
        threading.Thread(target=lambda: self.update_results.put(updates.check()), daemon=True).start()

    def step(self):
        if not self.update_results.empty():
            self.checking = False
            self.update_text = self.update_results.get_nowait()
            self.refresh()
        self.desktop.step()
        if self.isVisible():
            self.board.update()
        now = time.monotonic()
        if now-self.last < 1:
            return
        jobs = self.s.jobs
        sleeping = [c.nap > 0 for c in self.s.care]
        self.s.advance(now-self.last)
        self.last = now
        changed = sleeping != [c.nap > 0 for c in self.s.care]
        if not self.scans.empty():
            generation, snapshot = self.scans.get_nowait()
            self.busy = False
            if generation == self.generation and self.s.tracking:
                self.scan_error = "" if snapshot else "사용량을 읽지 못했어요. 잠시 후 다시 시도해요."
                changed = True
                if snapshot:
                    self.s.apply(snapshot)
        if self.s.tracking and not self.busy and now >= self.next_scan:
            self.busy = True
            self.next_scan = now+25
            threading.Thread(target=self.scan, args=(self.generation,), daemon=True).start()
        if jobs != self.s.jobs:
            self.desktop.finish_hunt()
            self.celebrate()
        elif changed or self.s.meals != self.shown_meals or now-self.saved >= 30:
            self.save()
        elif self.isVisible():
            self.refresh()


def smoke_test(app):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        panel = Dashboard(root, smoke=True)
        taps = panel.board.taps
        assert panel.names == list(NAMES) and panel.s.found == ["chiikawa"]
        assert {"Jua", "Galmuri11"} <= set(QFontDatabase.families())
        # Synthetic fixture, never include local artwork in a build.
        sheet = QPixmap(1536, 2288)
        sheet.fill(Qt.green)
        assert sheet.save(str(root / "sheet.png"))
        with zipfile.ZipFile(root / "pack.zip", "w") as z:
            for key in SHEET_IDS:
                z.write(root / "sheet.png", f"{key}/spritesheet.png")
        panel.open_panel()
        app.processEvents()
        taps["tab-set"].click()
        assert taps["pack-add"].isEnabled()
        assert len(panel.import_pack(root / "pack.zip")) == len(SHEET_IDS)
        assert taps["pack-add"].isHidden()
        assert panel.names == [SHEET_NAMES[0], NAMES[1], NAMES[2]] and panel.slots == ["chiikawa", "", ""]
        taps["tab-home"].click()
        taps["feed"].click()
        assert panel.s.meals == 1
        assert not taps["seek"].isEnabled()
        for n, key in enumerate(SHEET_IDS[1:], 1):
            panel.s.footprints, panel.s.coins = panel.s.quest[:2]
            for c in panel.s.care:
                c.love = 100
            panel.refresh()
            taps["seek"].click()
            assert panel.s.found[-1] == key and panel.s.friends == min(3, n+1)
        assert panel.slots == list(SHEET_IDS[:3]) and taps["seek"].isHidden()
        taps["friend1"].click()
        taps["tab-dex"].click()
        taps["dex-momonga"].click()
        assert panel.slots[1] == "momonga" and panel.desktop.sprites[1, "glides"]
        taps["tab-home"].click()
        panel.s.care[1].love = 0
        taps["wash"].click()
        taps["pat"].click()
        taps["nap"].click()
        assert panel.s.care[1].love == 3 and panel.s.care[1].nap == 600
        assert not taps["pat"].isEnabled()
        taps["nap"].click()
        panel.s.advance(3600)
        panel.s.coins = 100
        taps["tab-log"].click()
        taps["exam"].click()
        taps["cottage"].click()
        assert panel.s.rank == 1 and panel.s.house
        taps["tab-wear"].click()
        panel.s.coins = 0
        panel.refresh()
        assert not taps["wear-acorn"].isEnabled()
        panel.s.coins = 310
        panel.refresh()
        for i, key in enumerate(("sprout", "acorn", "cape")):
            taps[f"friend{i}"].click()
            taps["wear-"+key].click()
            assert not panel.grab().isNull()
        assert panel.s.wear == ["sprout", "acorn", "cape"] and panel.s.coins == 0
        taps["wear-acorn"].click()
        assert panel.s.wear == ["sprout", "", "acorn"]
        taps["wear-acorn"].click()
        taps["wear-cape"].click()
        taps["friend1"].click()
        taps["wear-acorn"].click()
        assert panel.s.wear == ["sprout", "acorn", "cape"]
        taps["tab-set"].click()
        taps["toggle"].click()
        assert not panel.desktop.isVisible()
        taps["toggle"].click()
        taps["track"].click()
        taps["track"].click()
        assert updates.components(updates.CURRENT)
        panel.update_results.put(updates.compare(updates.CURRENT, "v" + updates.CURRENT))
        panel.step()
        assert panel.update_text == "최신 버전이에요."
        taps["theme-egg"].click()
        egg = panel.board.look
        for n in range(8):
            taps["icon-"+egg.ICONS[n][0]].click()
            assert not panel.grab().isNull()
            if egg.page != "set":
                for _ in range(egg.items()):
                    taps["egg-a"].click()
                    assert not panel.grab().isNull()
                taps["egg-b"].click()
        taps["back"].click()
        assert egg.page == "home"
        for page in ("home", "dex", "wear", "log", "set"):
            panel.s.theme = "diary"
            panel.board.look.go(page)
            assert not panel.grab().isNull()
        for wide in (True, False):
            assert panel.s.wide == wide
            for _ in range(60):
                panel.desktop.step()
                panel.desktop.blend()
            assert not panel.desktop.grab().isNull()
            panel.toggle_range()
        panel.s.jobs, panel.s.progress = 39, 556
        for n in range(420):
            panel.desktop.step()
            panel.desktop.blend()
            panel.s.progress = min(575, panel.s.progress+0.1)
            if n % 40 == 0:
                assert not panel.desktop.grab().isNull()
        assert all(panel.desktop.staged(i) for i in range(3))
        assert panel.desktop.foe_kind[0] == "anoko" and panel.desktop.foe_sheet
        assert panel.s.goal == 576 and panel.s.prize == 12
        coins, panel.s.progress, panel.last = panel.s.coins, 575.9, time.monotonic()-1
        panel.step()
        assert panel.s.jobs == 40 and panel.s.coins == coins+12 and panel.desktop.foe.won is not None
        assert not panel.desktop.grab().isNull()
        for _ in range(24):
            panel.desktop.step()
        assert panel.desktop.foe is None and panel.desktop.foe_sheet is None
        panel.available, panel.s.jobs, panel.s.progress = [], 43, 560
        panel.desktop.step()
        assert panel.desktop.foe_kind[1] == "심술덤불" and not panel.desktop.grab().isNull()
        panel.desktop.finish_hunt()
        assert not panel.desktop.grab().isNull()
        panel.available, panel.s.progress = panel.find_sheets(), 0
        panel.save()
        state = Meadow.load(panel.file)
        assert state.house and state.friends == 3 and state.rank == 1 and state.found == list(SHEET_IDS)
        assert state.wear == ["sprout", "acorn", "cape"]
        assert panel.desktop.isVisible() and not state.tracking
        panel.start_over()
        assert panel.s.found == ["chiikawa"] and panel.slots == ["chiikawa", "", ""] and not panel.s.closet
        assert Meadow.load(next(root.glob("state-backup-*.json"))).found == list(SHEET_IDS)
        panel.desktop.close()
        panel.close()


def main():
    app = QApplication(sys.argv)
    app.setQuitOnLastWindowClosed(False)
    if "--smoke-test" in sys.argv:
        smoke_test(app)
        return 0
    root = Path(os.environ["LOCALAPPDATA"]) / "ChiiRoam"
    root.mkdir(parents=True, exist_ok=True)
    lock = QLockFile(str(root / "app.lock"))
    lock.setStaleLockTime(0)
    if not lock.tryLock(0):
        QMessageBox.information(None, "ChiiRoam", "이미 실행 중이거나 저장 폴더를 사용할 수 없어요.")
        return 1
    try:
        panel = Dashboard(root)
    except (OSError, ValueError, TypeError):
        QMessageBox.warning(None, "ChiiRoam", f"저장 파일을 열지 못했어요. 원본을 유지합니다.\n{root}")
        return 1
    return app.exec()


if __name__ == "__main__":
    sys.exit(main())

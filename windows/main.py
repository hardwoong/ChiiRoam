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
from pathlib import Path

from PySide6.QtCore import QLockFile, QSize, Qt, QTimer, QUrl
from PySide6.QtGui import QColor, QDesktopServices, QFont, QIcon, QImageReader, QPainter, QPixmap
from PySide6.QtWidgets import (QApplication, QCheckBox, QComboBox, QFrame, QHBoxLayout, QLabel,
    QListWidget, QMenu, QMessageBox, QProgressBar, QPushButton, QSystemTrayIcon,
    QScrollArea, QVBoxLayout, QWidget)

import updates
from meadow import Meadow, NAMES, pose, SHEET_IDS, SHEET_NAMES, choose, resolve
from token_tracker import TokenTracker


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
    for i, key in enumerate(slots):
        path = folder / key / "spritesheet.png"
        if not path.is_file():
            continue
        sheet = QPixmap(str(path))
        if sheet.size() != QSize(1536, 2288):
            continue
        result[i, "sheet"] = sheet
        for j, (row, col) in enumerate(((0, 0), (1, 0), (2, 0), (0, 2))):
            result[i, j] = sheet.copy(col*192, row*208, 192, 208)
    return result


class Desktop(QWidget):
    def __init__(self, state, sprites):
        super().__init__(None, Qt.Tool | Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus |
                         Qt.WindowTransparentForInput | Qt.WindowStaysOnBottomHint)
        self.setAttribute(Qt.WA_TranslucentBackground)
        self.setAttribute(Qt.WA_ShowWithoutActivating)
        self.s = state
        self.sprites = sprites
        self.tick = self.cheer = self.meal_until = 0
        self.walk_tick = [0, 0, 0]
        self.effect_until = [0, 0, 0]
        self.marks = ["", "", ""]
        self.screen_ref = None
        self.reposition()
        QApplication.instance().primaryScreenChanged.connect(self.reposition)

    def reposition(self, *_):
        screen = QApplication.primaryScreen()
        if not screen:
            return
        if screen is not self.screen_ref:
            self.screen_ref = screen
            screen.availableGeometryChanged.connect(self.reposition)
        rect = screen.availableGeometry()
        self.setGeometry(rect.x(), rect.bottom()+1-172, rect.width(), 172)

    def showEvent(self, event):
        super().showEvent(event)
        if sys.platform == "win32":
            # Layered, click-through tool window that never activates or steals focus.
            user = ctypes.windll.user32
            hwnd = ctypes.c_void_p(int(self.winId()))
            style = user.GetWindowLongW(hwnd, -20)
            user.SetWindowLongW(hwnd, -20, style | 0x80000 | 0x20 | 0x80 | 0x08000000)
            user.SetWindowPos(hwnd, 1, 0, 0, 0, 0, 0x33)

    def paintEvent(self, event):
        with QPainter(self) as p:
            p.setCompositionMode(QPainter.CompositionMode.CompositionMode_Source)
            p.fillRect(self.rect(), Qt.transparent)
            p.setCompositionMode(QPainter.CompositionMode.CompositionMode_SourceOver)
            if self.s.house:
                font = QFont("Segoe UI Emoji")
                font.setPixelSize(75)
                p.setFont(font)
                p.drawText(10, 157, "🛖")
            for i in range(self.s.friends):
                x, y, frame, flip, text = pose(
                    i, self.tick, self.cheer, self.width(), self.s.house, self.walk_tick[i])
                asleep = self.s.care[i].nap > 0
                reacting = not asleep and self.tick < self.effect_until[i]
                eating = not asleep and not reacting and self.tick < self.meal_until
                if asleep:
                    y, frame, text = 6+i*28, 3, " zZ "
                elif reacting:
                    y, frame, text = 6+i*28+round(abs(math.sin(self.tick*0.8))*18), 0, ""
                elif eating:
                    frame, text = 0, ""
                elif self.s.fullness < 30 and i == 0 and frame != 3 and self.tick % 200 < 36:
                    text = "배고파요"
                bottom = self.height()-y
                p.save()
                p.translate(x+36, bottom)
                sheet = self.sprites.get((i, "sheet"))
                if sheet is None:
                    p.scale(-1 if flip else 1, 1)
                    p.drawPixmap(-36, -72, 72, 72, self.sprites[i, frame])
                else:
                    if reacting:
                        row = 3 if self.marks[i] == "♥" else 4
                    elif eating:
                        row = 7
                    elif self.tick < self.cheer and frame != 3:
                        row = 4
                    elif frame in (1, 2):
                        row = 2 if flip else 1
                    else:
                        row = 0
                    col = 2 if frame == 3 else (self.tick // (2 if row == 0 else 1)) % LENGTHS[row]
                    p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
                    p.drawPixmap(-42, -91, 84, 91, sheet, 192*col, 208*row, 192, 208)
                p.restore()
                if reacting:
                    font = QFont("Segoe UI Emoji")
                    font.setPixelSize(21)
                    p.setFont(font)
                    p.setPen(QColor("#ec5279"))
                    rise = round((24-self.effect_until[i]+self.tick)*0.65)
                    p.drawText(x+26, bottom-54-rise, self.marks[i])
                if eating:
                    bite = self.tick % 8 < 4
                    font = QFont("Segoe UI Emoji")
                    font.setPixelSize(20 if bite else 16)
                    p.setFont(font)
                    p.setPen(QColor("#ec5279"))
                    p.drawText(x+(5 if flip else 42), bottom-(18 if bite else 12),
                               "🍙" if self.meal_until-self.tick > 10 else "♥")
                if text:
                    p.setFont(QFont("Segoe UI", 10, QFont.Weight.Bold))
                    width = 68 if text == "배고파요" else 30
                    p.fillRect(x+72-width, bottom-84, width, 19, QColor(0, 0, 0, 138))
                    p.setPen(Qt.white)
                    p.drawText(x+72-width, bottom-84, width, 19, Qt.AlignCenter, text)


class Dashboard(QWidget):
    def __init__(self, root, smoke=False):
        super().__init__(None, Qt.Tool | Qt.WindowStaysOnTopHint)
        self.setWindowTitle("ChiiRoam")
        self.setFixedWidth(360)
        self.setStyleSheet("""
            QWidget { font-family: 'Malgun Gothic'; font-size: 13px; }
            QLabel#title { font-size: 20px; font-weight: bold; }
            QLabel#balance { color: #389f70; font-size: 17px; font-weight: bold; }
            QWidget#roster { background: rgba(90,182,120,32); border-radius: 14px; }
            QPushButton { padding: 6px; }
            QProgressBar { background: #cadbd3; border-radius: 4px; max-height: 8px; }
            QProgressBar::chunk { background: #42a975; border-radius: 4px; }
        """)
        self.file = root / "state.json"
        self.skins = root / "Sprites"
        self.skins.mkdir(parents=True, exist_ok=True)
        self.s = Meadow.load(self.file)
        self.shown_meals = self.s.meals
        self.available = [key for key in SHEET_IDS if
                          QImageReader(str(self.skins / key / "spritesheet.png")).size() == QSize(1536, 2288)]
        self.slots = resolve(self.s.characters, self.available)
        self.desktop = Desktop(self.s, frames(self.skins, self.slots))
        self.names = self.slot_names()
        heading = "먼작귀 일지" if self.names != list(NAMES) else "작은 숲 일지"
        self.tracker = TokenTracker()
        self.scans = queue.Queue()
        self.busy = False
        self.generation = 0
        self.next_scan = 0
        self.last = self.saved = time.monotonic()
        self.save_error = self.scan_error = ""
        self.desktop.show()
        self.selected = 0
        self.scroll = QScrollArea()
        self.scroll.setFrameShape(QFrame.Shape.NoFrame)
        self.scroll.setWidgetResizable(True)
        self.scroll.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        outer = QVBoxLayout(self)
        outer.setContentsMargins(0, 0, 0, 0)
        outer.addWidget(self.scroll)
        self.content = QWidget()
        layout = QVBoxLayout(self.content)
        self.scroll.setWidget(self.content)
        layout.setContentsMargins(20, 16, 20, 16)
        layout.setSpacing(10)
        head = QHBoxLayout()
        title = QLabel(heading)
        title.setObjectName("title")
        self.balance = QLabel()
        self.balance.setObjectName("balance")
        head.addWidget(title)
        head.addStretch()
        head.addWidget(self.balance)
        layout.addLayout(head)
        roster = QWidget()
        roster.setObjectName("roster")
        row = QHBoxLayout(roster)
        self.portraits = []
        self.captions = []
        for index, name in enumerate(self.names):
            col = QVBoxLayout()
            pic = QPushButton()
            pic.setCheckable(True)
            pic.setIconSize(QSize(48, 48))
            pic.setAccessibleName(name)
            pic.setStyleSheet("QPushButton {border: 0; border-radius: 10px;} QPushButton:checked {background: rgba(72,180,111,64);}")
            pic.clicked.connect(lambda checked=False, i=index: self.select(i))
            self.portraits.append(pic)
            col.addWidget(pic, alignment=Qt.AlignCenter)
            self.captions.append(QLabel(name))
            col.addWidget(self.captions[-1], alignment=Qt.AlignCenter)
            row.addLayout(col)
        layout.addWidget(roster)
        self.switcher = QComboBox()
        if self.available:
            row = QHBoxLayout()
            row.addWidget(QLabel("캐릭터 변경"))
            row.addWidget(self.switcher, 1)
            layout.addLayout(row)
            self.switcher.activated.connect(self.choose_slot)
            self.update_switcher()
        self.feeling = QLabel()
        self.stats = QLabel()
        layout.addWidget(self.feeling)
        layout.addWidget(self.stats)
        buttons = QHBoxLayout()
        self.actions = {}
        for action, caption in [("wash", "씻기기"), ("pat", "쓰다듬기"), ("nap", "재우기")]:
            btn = QPushButton(caption)
            btn.clicked.connect(lambda checked=False, key=action: self.tend(key))
            buttons.addWidget(btn)
            self.actions[action] = btn
        layout.addLayout(buttons)
        care = QHBoxLayout()
        self.belly = QLabel()
        self.feed_button = QPushButton()
        self.feed_button.clicked.connect(self.feed)
        care.addWidget(self.belly)
        care.addStretch()
        care.addWidget(self.feed_button)
        layout.addLayout(care)
        self.food_bar = QProgressBar()
        self.food_bar.setTextVisible(False)
        self.food_bar.setStyleSheet("QProgressBar::chunk {background: #ee9732;}")
        self.pantry = QLabel()
        layout.addWidget(self.food_bar)
        layout.addWidget(self.pantry)
        self.detail = QLabel()
        self.bar = QProgressBar()
        self.bar.setRange(0, 600)
        self.bar.setTextVisible(False)
        layout.addWidget(self.detail)
        layout.addWidget(self.bar)
        self.buttons = {}
        for item in ("invite", "exam", "cottage"):
            button = QPushButton()
            button.clicked.connect(lambda checked=False, key=item: self.buy(key))
            layout.addWidget(button)
            self.buttons[item] = button
        self.history = QListWidget()
        self.history.setFixedHeight(126)
        self.history.setWordWrap(True)
        self.history.hide()
        log_button = QPushButton("산책 기록")
        log_button.setCheckable(True)
        log_button.toggled.connect(self.history.setVisible)
        log_button.toggled.connect(lambda _: self.fit())
        layout.addWidget(log_button)
        layout.addWidget(self.history)
        self.track = QCheckBox("AI 토큰으로 자동 밥 주기")
        self.track.setChecked(self.s.tracking)
        self.track.toggled.connect(self.tracking)
        layout.addWidget(self.track)
        note = QLabel("100만 토큰당 주먹밥 1개. 포만감이 80% 이하면 함께 먹어요.")
        note.setWordWrap(True)
        layout.addWidget(note)
        self.update_results = queue.Queue()
        version_row = QHBoxLayout()
        version_row.addWidget(QLabel(f"v{updates.CURRENT}"))
        version_row.addStretch()
        self.check_button = QPushButton("업데이트 확인")
        self.check_button.clicked.connect(self.check_updates)
        version_row.addWidget(self.check_button)
        releases = QPushButton("릴리스 목록")
        releases.clicked.connect(lambda: QDesktopServices.openUrl(QUrl(updates.RELEASES)))
        version_row.addWidget(releases)
        layout.addLayout(version_row)
        self.update_status = QLabel()
        self.update_status.setWordWrap(True)
        self.update_status.hide()
        layout.addWidget(self.update_status)
        self.warning = QLabel()
        self.warning.setWordWrap(True)
        self.warning.setStyleSheet("color: #d75842")
        layout.addWidget(self.warning)
        actions = QHBoxLayout()
        self.toggle = QPushButton("숨기기")
        self.toggle.clicked.connect(self.toggle_desktop)
        actions.addWidget(self.toggle)
        folder = QPushButton("그림 폴더")
        folder.clicked.connect(lambda: QDesktopServices.openUrl(QUrl.fromLocalFile(str(self.skins))))
        actions.addWidget(folder)
        close = QPushButton("종료")
        close.clicked.connect(QApplication.instance().quit)
        actions.addWidget(close)
        layout.addLayout(actions)
        self.tray = QSystemTrayIcon(QIcon(self.desktop.sprites[0, 0]), self)
        self.menu = QMenu(self)
        self.menu.addAction(heading, self.open_panel)
        self.menu.addAction("숨기기 / 보이기", self.toggle_desktop)
        self.menu.addAction("종료", QApplication.instance().quit)
        self.tray.setContextMenu(self.menu)
        self.tray.activated.connect(self.activated)
        self.refresh()
        if not smoke:
            self.tray.show()
            self.timer = QTimer(self)
            self.timer.timeout.connect(self.step)
            self.timer.start(100)
            QApplication.instance().aboutToQuit.connect(self.save)
            if not QSystemTrayIcon.isSystemTrayAvailable():
                self.open_panel()

    def activated(self, reason):
        if reason == QSystemTrayIcon.ActivationReason.Trigger:
            if self.isVisible():
                self.hide()
            else:
                self.open_panel()

    def fit(self):
        r = QApplication.primaryScreen().availableGeometry()
        self.content.layout().activate()
        self.setFixedHeight(min(r.height()-24, self.content.sizeHint().height()+4))
        self.move(r.right()-self.width()-12, max(r.top(), r.bottom()-self.height()-12))

    def open_panel(self):
        self.show()
        self.fit()
        self.raise_()
        self.activateWindow()

    def toggle_desktop(self):
        self.desktop.setVisible(not self.desktop.isVisible())
        self.toggle.setText("숨기기" if self.desktop.isVisible() else "보이기")

    def refresh(self):
        s = self.s
        self.balance.setText(f"{s.coins}잎")
        for i, pic in enumerate(self.portraits):
            icon = QPixmap(56, 56)
            icon.fill(Qt.transparent)
            with QPainter(icon) as p:
                p.setOpacity(1 if i < s.friends else 0.3)
                p.drawPixmap(0, 0, 56, 56, self.desktop.sprites[i, 3 if s.care[i].nap else 0])
            pic.setIcon(QIcon(icon))
            pic.setEnabled(i < s.friends)
            pic.setChecked(i == self.selected)
        invite = self.buttons["invite"]
        invite.setVisible(s.friends < 3)
        if s.friends < 3:
            invite.setText(f"{self.names[s.friends]} 초대 · {5*s.friends}잎")
        self.buttons["exam"].setText(f"풀 뽑기 {3-s.rank}급 시험 · 일 {(s.rank+1)*3}회 + 10잎"
                                     if s.rank < 3 else "풀 뽑기 1급 · 매번 3잎 추가")
        self.buttons["cottage"].setText("오두막 짓기 · 25잎")
        self.buttons["cottage"].setVisible(not s.house)
        for item, button in self.buttons.items():
            button.setEnabled(s.can_buy(item))
        self.history.clear()
        for line in s.diary:
            for before, after in zip(NAMES, self.names):
                line = line.replace(before, after)
            self.history.addItem(line)
        self.warning.setText(self.save_error or self.scan_error)
        self.warning.setVisible(bool(self.warning.text()))
        self.update_progress()
        if self.isVisible():
            self.fit()

    def slot_names(self):
        return [SHEET_NAMES[SHEET_IDS.index(key)] if (i, "sheet") in self.desktop.sprites else NAMES[i]
                for i, key in enumerate(self.slots)]

    def update_switcher(self):
        self.switcher.clear()
        if not self.slots[self.selected]:
            self.switcher.addItem(self.names[self.selected], "")
        for key in self.available:
            self.switcher.addItem(SHEET_NAMES[SHEET_IDS.index(key)], key)
        self.switcher.setCurrentIndex(self.switcher.findData(self.slots[self.selected]))

    def choose_slot(self, index):
        key = self.switcher.itemData(index)
        if key not in self.available or key == self.slots[self.selected]:
            return
        for before, after in zip(NAMES, self.names):
            self.s.diary = [line.replace(before, after) for line in self.s.diary]
        self.slots = choose(self.slots, self.selected, key)
        self.s.characters = self.slots.copy()
        self.desktop.sprites = frames(self.skins, self.slots)
        self.names = self.slot_names()
        for i, name in enumerate(self.names):
            self.captions[i].setText(name)
            self.portraits[i].setAccessibleName(name)
        self.tray.setIcon(QIcon(self.desktop.sprites[0, 0]))
        self.update_switcher()
        self.desktop.update()
        self.save()

    def select(self, i):
        self.selected = i
        self.update_switcher()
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

    def update_progress(self):
        s = self.s
        c = s.care[self.selected]
        self.feeling.setText(f"{c.feeling(s.fullness)}     ♥ 애정 {c.love}")
        self.stats.setText(f"청결 {int(c.clean)}%     기운 {int(c.energy)}%")
        self.actions["wash"].setEnabled(not c.nap and c.clean <= 99)
        self.actions["pat"].setEnabled(not c.nap)
        self.actions["nap"].setText("깨우기" if c.nap else "재우기")
        self.belly.setText(f"공동 포만감 {int(s.fullness)}%")
        self.food_bar.setValue(int(s.fullness))
        self.feed_button.setText("🍙 밥 주기" if s.riceTokens >= 1_000_000 else "간식 주기")
        self.feed_button.setEnabled(s.fullness <= 99 and not s.all_sleeping)
        percent = 100 if s.riceTokens == 5_000_000 else s.riceTokens % 1_000_000 // 10_000
        self.pantry.setText(f"🍙 {s.riceTokens//1_000_000} / 5개 저장 · 다음 한 끼 {percent}%")
        job = "숲 토벌" if self.s.jobs % 4 == 3 else "풀 뽑기"
        self.detail.setText(f"{job}     {600-int(self.s.progress)}초 남음 · 완료 {self.s.jobs}회")
        self.bar.setValue(int(self.s.progress))
        self.tray.setToolTip(f"ChiiRoam · {self.detail.text()}")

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
        self.desktop.cheer = self.desktop.tick + 17
        self.save()

    def buy(self, key):
        if self.s.buy(key):
            self.celebrate()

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
        self.check_button.setEnabled(False)
        self.check_button.setText("확인 중…")
        self.update_status.hide()
        threading.Thread(target=lambda: self.update_results.put(updates.check()), daemon=True).start()

    def step(self):
        if not self.update_results.empty():
            self.check_button.setText("업데이트 확인")
            self.check_button.setEnabled(True)
            self.update_status.setText(self.update_results.get_nowait())
            self.update_status.show()
            self.fit()
        self.desktop.tick += 1
        if self.desktop.tick >= self.desktop.meal_until:
            for i in range(self.s.friends):
                if not self.s.care[i].nap and self.desktop.tick >= self.desktop.effect_until[i]:
                    self.desktop.walk_tick[i] += 1
        if self.desktop.isVisible():
            self.desktop.update()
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
            self.celebrate()
        elif changed or self.s.meals != self.shown_meals or now-self.saved >= 30:
            self.save()
        else:
            self.update_progress()


def smoke_test(app):
    with tempfile.TemporaryDirectory() as tmp:
        # Synthetic fixture, never include local artwork in a build.
        fixture = Path(tmp) / "Sprites" / SHEET_IDS[0]
        fixture.mkdir(parents=True)
        sheet = QPixmap(1536, 2288)
        sheet.fill(Qt.green)
        assert sheet.save(str(fixture / "spritesheet.png"))
        panel = Dashboard(Path(tmp), smoke=True)
        assert panel.names == [SHEET_NAMES[0], NAMES[1], NAMES[2]]
        panel.open_panel()
        app.processEvents()
        panel.feed_button.click()
        assert panel.s.meals == 1
        panel.s.advance(3600)
        panel.refresh()
        panel.buttons["invite"].click()
        panel.buttons["invite"].click()
        panel.buttons["exam"].click()
        panel.portraits[1].click()
        panel.actions["wash"].click()
        panel.actions["pat"].click()
        panel.actions["nap"].click()
        assert panel.s.care[1].love == 3 and panel.s.care[1].nap == 600
        assert not panel.actions["pat"].isEnabled()
        panel.actions["nap"].click()
        panel.s.advance(2400)
        panel.refresh()
        panel.buttons["cottage"].click()
        panel.toggle.click()
        assert not panel.desktop.isVisible()
        panel.toggle.click()
        panel.track.click()
        panel.track.click()
        assert updates.components(updates.CURRENT)
        panel.update_results.put(updates.compare(updates.CURRENT, "v" + updates.CURRENT))
        panel.step()
        assert panel.update_status.text() == "최신 버전이에요."
        for tick in (0, 150, 400):
            panel.desktop.tick = tick
            panel.desktop.walk_tick = [tick]*3
            assert not panel.desktop.grab().isNull()
        state = Meadow.load(panel.file)
        assert state.house and state.friends == 3 and state.rank == 1
        assert panel.desktop.isVisible() and not state.tracking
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

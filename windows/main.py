"""ChiiRoam Windows desktop and notification-area dashboard."""
import ctypes
import json
import os
import queue
import sys
import tempfile
import threading
import time
from pathlib import Path

from PySide6.QtCore import QLockFile, Qt, QTimer, QUrl
from PySide6.QtGui import QColor, QDesktopServices, QFont, QIcon, QPainter, QPixmap
from PySide6.QtWidgets import (QApplication, QCheckBox, QHBoxLayout, QLabel,
    QListWidget, QMenu, QMessageBox, QProgressBar, QPushButton, QSystemTrayIcon,
    QVBoxLayout, QWidget)

from meadow import Meadow, NAMES, pose
from token_tracker import TokenTracker


def frames(folder):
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
    return result


class Desktop(QWidget):
    def __init__(self, state, sprites):
        super().__init__(None, Qt.Tool | Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus |
                         Qt.WindowTransparentForInput | Qt.WindowStaysOnBottomHint)
        self.setAttribute(Qt.WA_TranslucentBackground)
        self.setAttribute(Qt.WA_ShowWithoutActivating)
        self.s = state
        self.sprites = sprites
        self.tick = self.walk_tick = self.cheer = self.meal_until = 0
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
                    i, self.tick, self.cheer, self.width(), self.s.house, self.walk_tick)
                eating = self.tick < self.meal_until
                if eating:
                    frame, text = 0, ""
                elif self.s.fullness < 30 and i == 0 and frame != 3 and self.tick % 200 < 36:
                    text = "배고파요"
                bottom = self.height()-y
                p.save()
                p.translate(x+36, bottom)
                p.scale(-1 if flip else 1, 1)
                p.drawPixmap(-36, -72, 72, 72, self.sprites[i, frame])
                p.restore()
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
        self.desktop = Desktop(self.s, frames(self.skins))
        self.tracker = TokenTracker()
        self.scans = queue.Queue()
        self.busy = False
        self.generation = 0
        self.next_scan = 0
        self.last = self.saved = time.monotonic()
        self.save_error = self.scan_error = ""
        self.desktop.show()
        layout = QVBoxLayout(self)
        layout.setContentsMargins(20, 16, 20, 16)
        layout.setSpacing(10)
        head = QHBoxLayout()
        title = QLabel("작은 숲 일지")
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
        for name in NAMES:
            col = QVBoxLayout()
            pic = QLabel()
            self.portraits.append(pic)
            col.addWidget(pic, alignment=Qt.AlignCenter)
            col.addWidget(QLabel(name), alignment=Qt.AlignCenter)
            row.addLayout(col)
        layout.addWidget(roster)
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
        self.menu.addAction("작은 숲 일지", self.open_panel)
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
        self.adjustSize()
        r = QApplication.primaryScreen().availableGeometry()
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
                p.drawPixmap(0, 0, 56, 56, self.desktop.sprites[i, 0])
            pic.setPixmap(icon)
        invite = self.buttons["invite"]
        invite.setVisible(s.friends < 3)
        if s.friends < 3:
            invite.setText(f"{NAMES[s.friends]} 초대 · {5*s.friends}잎")
        self.buttons["exam"].setText(f"풀 뽑기 {3-s.rank}급 시험 · 일 {(s.rank+1)*3}회 + 10잎"
                                     if s.rank < 3 else "풀 뽑기 1급 · 매번 3잎 추가")
        self.buttons["cottage"].setText("오두막 짓기 · 25잎")
        self.buttons["cottage"].setVisible(not s.house)
        for item, button in self.buttons.items():
            button.setEnabled(s.can_buy(item))
        self.history.clear()
        self.history.addItems(s.diary)
        self.warning.setText(self.save_error or self.scan_error)
        self.warning.setVisible(bool(self.warning.text()))
        self.update_progress()
        if self.isVisible():
            self.fit()

    def feed(self):
        self.s.feed()
        self.save()

    def update_progress(self):
        s = self.s
        self.belly.setText(f"포만감 {int(s.fullness)}% · {s.mood}")
        self.food_bar.setValue(int(s.fullness))
        self.feed_button.setText("🍙 밥 주기" if s.riceTokens >= 1_000_000 else "간식 주기")
        self.feed_button.setEnabled(s.fullness <= 99)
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

    def step(self):
        self.desktop.tick += 1
        if self.desktop.tick >= self.desktop.meal_until:
            self.desktop.walk_tick += 1
        if self.desktop.isVisible():
            self.desktop.update()
        now = time.monotonic()
        if now-self.last < 1:
            return
        jobs = self.s.jobs
        self.s.advance(now-self.last)
        self.last = now
        changed = False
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
        panel = Dashboard(Path(tmp), smoke=True)
        panel.open_panel()
        app.processEvents()
        panel.feed_button.click()
        assert panel.s.meals == 1
        panel.s.advance(3600)
        panel.refresh()
        panel.buttons["invite"].click()
        panel.buttons["invite"].click()
        panel.buttons["exam"].click()
        panel.s.advance(2400)
        panel.refresh()
        panel.buttons["cottage"].click()
        panel.toggle.click()
        assert not panel.desktop.isVisible()
        panel.toggle.click()
        panel.track.click()
        panel.track.click()
        panel.step()
        for tick in (0, 150, 400):
            panel.desktop.tick = panel.desktop.walk_tick = tick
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

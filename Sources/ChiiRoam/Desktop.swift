import AppKit

/// Transparent, click-through window over the desktop. Only the small friend views ever redraw.
final class Desktop: NSView {
    var count = 1 { didSet { arrange() } }
    var cottage = false { didSet { if cottage != oldValue { home.isHidden = !cottage } } }
    var wide = true { didSet { if wide != oldValue { (walkers, foe) = (nil, nil) } } }
    var tick = 0 { didSet { walk() } }
    var pets = Array(repeating: Care(), count: 3)
    var effectUntil = [0, 0, 0]
    var marks = ["", "", ""]
    var cheer = 0
    var mealUntil = 0
    var hungry = false
    var sheets = [Sheet?](repeating: nil, count: 3)
    var names = Meadow.names
    var frames = (0..<3).map { id in (0..<4).map { Art.frame(id, $0) } }
    var hunt: Double?
    var turn = 0
    var wear = ["", "", ""]
    var prize = Meadow.prize
    private(set) var foe: Hunt?
    private(set) var foeKind = Hunt.bush
    private(set) var foeSheet: Sheet?
    private var source: (folder: URL, slots: [String])?
    private(set) var walkers: [Walker]?
    private var before = [NSPoint](repeating: .zero, count: 3)
    private var stepped = 0.0
    private var glide: Timer?
    private lazy var friends = (0..<3).map { FriendView(desk: self, index: $0) }
    private lazy var foeView = StageView(desk: self)
    private lazy var home = HomeView(frame: NSRect(x: 8, y: 2, width: 100, height: 100))
    lazy var panel = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)

    func react(_ i: Int, _ action: Meadow.Action) {
        effectUntil[i] = tick + 24
        marks[i] = action == .wash ? "🫧" : action == .pat ? "♥" : "☀️"
    }
    func display(_ text: String) -> String {
        var result = text
        for i in names.indices {
            result = result.replacingOccurrences(of: Meadow.names[i], with: names[i])
        }
        return result
    }

    func setup(folder: URL, slots: [String]) {
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        wantsLayer = true
        home.isHidden = !cottage
        addSubview(home)
        friends.forEach(addSubview)
        addSubview(foeView)
        panel.contentView = self
        load(folder: folder, slots: slots)
        resize()
        panel.orderFrontRegardless()
        // Positions are blended between steps, which moves layers without redrawing them.
        let timer = Timer(timeInterval: 1/30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.blend() }
        }
        RunLoop.main.add(timer, forMode: .common)
        glide = timer
    }

    func load(folder: URL, slots: [String]) {
        source = (folder, slots)
        Wear.load(folder)
        for i in 0..<3 {
            if let id = Sheet.folders.firstIndex(of: slots[i]),
               let sheet = Sheet(folder.appendingPathComponent(slots[i]).appendingPathComponent("spritesheet.png")) {
                sheets[i] = sheet
                names[i] = Sheet.names[id]
                frames[i] = [sheet.rows[0][0], sheet.rows[1][0], sheet.rows[2][0], sheet.rows[0][2]]
                continue
            }
            sheets[i] = nil
            names[i] = Meadow.names[i]
            frames[i] = (0..<4).map { Art.frame(i, $0) }
            for j in 0..<4 {
                let path = folder.appendingPathComponent("\(i)-\(j).png")
                if let image = NSImage(contentsOf: path), image.isValid { frames[i][j] = image }
            }
        }
        redraw()
    }

    func resize() {
        guard let screen = NSScreen.screens.first else { return }
        panel.setFrame(screen.visibleFrame, display: true)
    }

    func free(_ i: Int) -> Bool { !pets[i].sleeping && tick >= effectUntil[i] && tick >= mealUntil && tick >= cheer }

    private func walk() {
        guard bounds.width > 200 else { return }
        let w = bounds.width, h = wide ? bounds.height : min(172, bounds.height)
        var all = walkers ?? (0..<3).map { Walker($0, w, h) }
        if walkers == nil { before = all.map { NSPoint(x: $0.x, y: $0.y) } }
        track(all, w, h)
        for i in 0..<count {
            before[i] = NSPoint(x: all[i].x, y: all[i].y)
            if let foe, foe.won == nil, i < foe.posts.count, let post = foe.posts[i], free(i) {
                all[i].rush(foe.x+post.dx, foe.y+post.dy, w, h)
            } else if free(i) { all[i].step(w, h, friends: (0..<count).filter { $0 != i }.map { (all[$0].x, all[$0].y) }) }
        }
        walkers = all
        stepped = ProcessInfo.processInfo.systemUptime
    }

    /// Bring the foe in, keep its health current and clear it away afterwards.
    private func track(_ all: [Walker], _ w: Double, _ h: Double) {
        if let won = foe?.won {
            if tick > won+22 { foe = nil }
        } else if let hunt {
            if foe == nil {
                foe = Hunt(tick: tick, left: hunt, friends: (0..<count).map { pets[$0].sleeping ? nil : (all[$0].x, all[$0].y) }, w, h)
                if foe != nil { castFoe() }
            }
            foe?.left = hunt
            if let foe, foe.start == nil {
                let called = (0..<count).filter { $0 < foe.posts.count && foe.posts[$0] != nil }
                let ready = called.filter(staged)
                if !ready.isEmpty && (ready.count == called.count || tick > foe.born+150) { self.foe?.start = Double(tick-foe.born)*3 }
            }
        } else { foe = nil }
        foeView.isHidden = foe == nil
        guard let foe else { return foeSheet = nil }
        foeView.setFrameOrigin(NSPoint(x: foe.x-StageView.feet.x, y: foe.y-StageView.size.height+StageView.feet.y))
        foeView.layer?.zPosition = 10000-foe.y
    }
    /// The sheet is only kept in memory while its owner is on screen.
    private func castFoe() {
        (foeKind, foeSheet) = (Hunt.bush, nil)
        guard let source else { return }
        for kind in Hunt.order(turn, slots: source.slots) {
            if let sheet = Sheet(source.folder.appendingPathComponent(kind.key).appendingPathComponent("spritesheet.png")) {
                (foeKind, foeSheet) = (kind, sheet)
                return
            }
        }
    }
    func finishHunt() { if foe?.won == nil { foe?.won = tick } }
    /// Frames since the foe turned up, 30 a second.
    var clock: Double {
        guard let foe else { return 0 }
        return (Double(tick-foe.born)+min(1, max(0, (ProcessInfo.processInfo.systemUptime-stepped)/0.1)))*3
    }
    /// Friends in place are drawn on the stage. After the win a leap still gets to finish.
    func staged(_ i: Int) -> Bool {
        guard let foe, i < foe.posts.count, foe.posts[i] != nil, !pets[i].sleeping, let walkers else { return false }
        guard let won = foe.won else { return free(i) && !walkers[i].moving }
        let end = Double(won-foe.born)*3, u = foe.phase(i, end)
        return u >= 1 && u+clock-end < Hunt.landed
    }

    /// Costume of a friend on one picture of its sheet.
    func outfit(_ i: Int, _ row: Int, _ col: Int, _ level: Int) -> Wear.Outfit {
        Wear.Outfit(item: wear[i], key: sheets[i] == nil ? String(i) : source?.slots[i] ?? "", row: row, col: col, tick: tick, level: level)
    }

    func redraw() { for i in 0..<count { friends[i].needsDisplay = true } }

    private func arrange() { for (i, view) in friends.enumerated() { view.isHidden = i >= count } }

    private func blend() {
        guard panel.isVisible, let walkers else { return }
        let part = min(1, (ProcessInfo.processInfo.systemUptime-stepped)/0.1)
        if foe != nil { foeView.needsDisplay = true }
        for i in 0..<count {
            friends[i].isHidden = staged(i)
            let x = before[i].x + (walkers[i].x-before[i].x)*part, y = before[i].y + (walkers[i].y-before[i].y)*part
            let origin = NSPoint(x: x-FriendView.feet.x, y: y-FriendView.feet.y)
            if friends[i].frame.origin != origin { friends[i].setFrameOrigin(origin) }
            friends[i].layer?.zPosition = 10000-y // Lower on screen means closer, and always in front of the cottage.
        }
    }
}

private final class HomeView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        ("🛖" as NSString).draw(at: NSPoint(x: 4, y: 5), withAttributes: [.font: NSFont.systemFont(ofSize: 75)])
    }
}

final class FriendView: NSView {
    static let feet = NSPoint(x: 80, y: 6)
    private unowned let desk: Desktop
    private let i: Int

    init(desk: Desktop, index: Int) {
        (self.desk, i) = (desk, index)
        super.init(frame: NSRect(x: 0, y: 0, width: 160, height: 150))
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        isHidden = index > 0
    }
    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let walker = desk.walkers?[i] else { return }
        let tick = desk.tick, t = Double(tick)/10, pet = desk.pets[i]
        let reacting = tick < desk.effectUntil[i] && !pet.sleeping
        let eating = tick < desk.mealUntil && !pet.sleeping && !reacting
        let sleeping = pet.sleeping || (walker.dozing && desk.free(i))
        let walking = walker.moving && desk.free(i)
        let cell = Walker.cell(walker.dx, walker.dy)
        let bob = sleeping ? 0 : tick < desk.cheer || reacting ? abs(sin(t*8))*18
            : walking ? abs(sin(t*7))*(cell.gaze == nil ? 4 : 9) : 0
        let x = Self.feet.x-36, y = Self.feet.y+bob
        NSGraphicsContext.saveGraphicsState()
        let tr = NSAffineTransform()
        tr.translateX(by: Self.feet.x, yBy: y)
        let hopping = tick < desk.cheer || reacting, level = sleeping ? 0 : hopping ? 2 : walking ? 1 : 0
        var row = reacting ? (desk.marks[i] == "♥" ? 3 : 4) : eating ? 7 : tick < desk.cheer ? 4 : walking ? cell.row : 0
        var col = tick/(row == 0 ? 2 : 1) % Sheet.lengths[row], turned = desk.sheets[i] == nil && walker.dx < 0
        if let sheet = desk.sheets[i] {
            if sleeping { (row, col) = (0, 2) } else if walking, var gaze = cell.gaze {
                if sheet.tailed && (1...7).contains(gaze) { (turned, gaze) = (true, 16-gaze) }
                (row, col) = (9+gaze/8, gaze % 8)
            } else if sheet.glides && (1...2).contains(row) { (turned, row, col) = (row == 1, 10, 4) }
        }
        if turned { tr.scaleX(by: -1, yBy: 1) }
        tr.concat()
        if let sheet = desk.sheets[i] {
            NSGraphicsContext.current?.imageInterpolation = .high
            Wear.paint(sheet.cell(row, col), in: NSRect(x: -42, y: 0, width: 84, height: 91), desk.outfit(i, row, col, level))
        } else {
            NSGraphicsContext.current?.imageInterpolation = .none
            Wear.paint(desk.frames[i][sleeping ? 3 : walking ? 1 + tick/3%2 : 0], in: NSRect(x: -36, y: 0, width: 72, height: 72), desk.outfit(i, 0, 0, level))
        }
        NSGraphicsContext.restoreGraphicsState()
        if reacting {
            let rise = Double(24 - desk.effectUntil[i] + tick) * 0.65
            (desk.marks[i] as NSString).draw(at: NSPoint(x: x+26, y: y+54+rise),
                withAttributes: [.font: NSFont.systemFont(ofSize: 21), .foregroundColor: NSColor.systemPink])
        } else if eating {
            let bite = tick % 8 < 4
            ((desk.mealUntil - tick > 10 ? "🍙" : "♥") as NSString).draw(at: NSPoint(x: x+42, y: y + (bite ? 18 : 12)),
                withAttributes: [.font: NSFont.systemFont(ofSize: bite ? 20 : 16), .foregroundColor: NSColor.systemPink])
        } else if walking, let foe = desk.foe, foe.won == nil, i < foe.posts.count, foe.posts[i] != nil {
            mark("!", x+70, y+66+abs(sin(t*9))*7, 27, 0xf0635f, turn: -10)
        } else if desk.hungry && i == 0 && !sleeping && tick % 200 < 36 {
            mark("배고파요", x+36, y+92+sin(t*4)*1.5, 14, 0xb0692f)
        } else if sleeping || (tick < desk.cheer && i == 0) {
            if sleeping {
                for n in 0..<3 {
                    let k = (t/3+Double(n)/3).truncatingRemainder(dividingBy: 1)
                    mark("z", x+60+k*16+sin(k*7)*3, y+58+k*40, 11+k*9, 0x7288c4, alpha: min(1, sin(k*Double.pi)*1.8), turn: -8+k*16)
                }
            } else { note(x+70+sin(t*5)*4, y+72, turn: sin(t*5)*14) }
        }
    }

    private func tint(_ hex: Int, _ alpha: Double = 1) -> NSColor {
        NSColor(srgbRed: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255, alpha: alpha)
    }
    private func tilted(_ x: Double, _ y: Double, _ turn: Double, _ body: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        let tr = NSAffineTransform()
        tr.translateX(by: x, yBy: y)
        tr.rotate(byDegrees: turn)
        tr.concat()
        body()
        NSGraphicsContext.restoreGraphicsState()
    }
    /// Bare lettering with a thin white edge, readable on any wallpaper. x is its middle and y its lower edge.
    private func mark(_ text: String, _ x: Double, _ y: Double, _ size: Double, _ hex: Int, alpha: Double = 1, turn: Double = 0) {
        let font = NSFont(name: "Jua-Regular", size: size) ?? .boldSystemFont(ofSize: size)
        let edge = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: tint(0xffffff, alpha),
            .strokeColor: tint(0xffffff, alpha), .strokeWidth: 340/size])
        let body = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: tint(hex, alpha)])
        tilted(x, y, turn) {
            let at = NSPoint(x: -body.size().width/2, y: 0)
            edge.draw(at: at)
            body.draw(at: at)
        }
    }
    private func note(_ x: Double, _ y: Double, turn: Double) {
        tilted(x, y, turn) {
            let stem = NSBezierPath()
            stem.move(to: NSPoint(x: 4.5, y: 5)); stem.line(to: NSPoint(x: 4.5, y: 24))
            stem.curve(to: NSPoint(x: 12, y: 13), controlPoint1: NSPoint(x: 5.5, y: 18), controlPoint2: NSPoint(x: 13, y: 19))
            stem.lineCapStyle = .round
            stem.lineJoinStyle = .round
            for (grow, fill) in [(2.2, tint(0xffffff)), (0, tint(0xf0913a))] {
                fill.set()
                stem.lineWidth = 3+grow*2
                stem.stroke()
                NSBezierPath(ovalIn: NSRect(x: -6-grow, y: -grow, width: 11.5+grow*2, height: 9+grow*2)).fill()
            }
        }
    }
}

import AppKit

final class Desktop: NSView {
    var count = 1
    var cottage = false
    var tick = 0 {
        didSet {
            for i in 0..<count where tick >= mealUntil && !pets[i].sleeping && tick >= effectUntil[i] {
                walkTick[i] += 1
            }
        }
    }
    var pets = Array(repeating: Care(), count: 3)
    private var walkTick = [0, 0, 0]
    private var effectUntil = [0, 0, 0]
    private var marks = ["", "", ""]
    func react(_ i: Int, _ action: Meadow.Action) {
        effectUntil[i] = tick + 24
        marks[i] = action == .wash ? "🫧" : action == .pat ? "♥" : "☀️"
    }
    var cheer = 0
    var mealUntil = 0
    var hungry = false
    var sheets = [Sheet?](repeating: nil, count: 3)
    var names = Meadow.names
    func display(_ text: String) -> String {
        var result = text
        for i in names.indices {
            result = result.replacingOccurrences(of: Meadow.names[i], with: names[i])
        }
        return result
    }
    var frames = (0..<3).map { id in (0..<4).map { Art.frame(id, $0) } }
    lazy var panel = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)

    func setup(folder: URL, slots: [String]) {
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        panel.contentView = self
        load(folder: folder, slots: slots)
        resize()
        panel.orderFrontRegardless()
    }

    func load(folder: URL, slots: [String]) {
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
        needsDisplay = true
    }

    func resize() {
        guard let screen = NSScreen.screens.first else { return }
        var rect = screen.visibleFrame
        rect.size.height = 172
        panel.setFrame(rect, display: true)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        dirtyRect.fill(using: .copy)
        NSGraphicsContext.current?.imageInterpolation = .none
        let t = Double(tick)/10
        if cottage {
            let home = "🛖" as NSString
            home.draw(at: NSPoint(x: 12, y: 7), withAttributes: [.font: NSFont.systemFont(ofSize: 75)])
        }
        for i in 0..<count {
            let period = [43.0, 53.0, 35.0][i]
            let cycle = (Double(walkTick[i])/10 / period + Double(i)*0.36).truncatingRemainder(dividingBy: 1)
            let angle = min(1, cycle/0.75) * 2 * Double.pi
            let reacting = tick < effectUntil[i] && !pets[i].sleeping
            let eating = tick < mealUntil && !pets[i].sleeping && !reacting
            let free = tick >= cheer && !reacting && !eating && !pets[i].sleeping
            let sleeping = pets[i].sleeping || (cycle > 0.82 && free)
            let walking = cycle < 0.75 && free
            let left = cottage ? 102.0 : 12.0
            let x = left + max(0, bounds.width-left-85) * (0.5-0.48*cos(angle))
            let bob = sleeping ? 0 : (tick < cheer || reacting) ? abs(sin(t*8))*18 : walking ? abs(sin(t*7))*4 : 0
            let y = 6 + Double(i)*28 + bob
            let pose = sleeping ? 3 : walking ? 1 + tick/3%2 : 0
            NSGraphicsContext.saveGraphicsState()
            let tr = NSAffineTransform()
            tr.translateX(by: x+36, yBy: y)
            if sheets[i] == nil && cycle > 0.375 { tr.scaleX(by: -1, yBy: 1) }
            tr.concat()
            if let sheet = sheets[i] {
                let row: Int
                if reacting { row = marks[i] == "♥" ? 3 : 4 }
                else if eating { row = 7 }
                else if tick < cheer && !sleeping { row = 4 }
                else if walking { row = cycle > 0.375 ? 2 : 1 }
                else { row = 0 }
                let sprite = sleeping ? frames[i][3] : sheet.frame(row: row, tick: tick)
                NSGraphicsContext.current?.imageInterpolation = .high
                sprite.draw(in: NSRect(x: -42, y: 0, width: 84, height: 91))
            } else {
                frames[i][pose].draw(in: NSRect(x: -36, y: 0, width: 72, height: 72))
            }
            NSGraphicsContext.restoreGraphicsState()
            if reacting {
                let rise = Double(24 - effectUntil[i] + tick) * 0.65
                (marks[i] as NSString).draw(at: NSPoint(x: x+26, y: y+54+rise),
                    withAttributes: [.font: NSFont.systemFont(ofSize: 21), .foregroundColor: NSColor.systemPink])
            } else if eating {
                let bite = tick % 8 < 4
                let treat = (mealUntil - tick > 10 ? "🍙" : "♥") as NSString
                treat.draw(at: NSPoint(x: x + (cycle > 0.375 ? 5 : 42), y: y + (bite ? 18 : 12)),
                           withAttributes: [.font: NSFont.systemFont(ofSize: bite ? 20 : 16), .foregroundColor: NSColor.systemPink])
            } else if hungry && i == 0 && !sleeping && tick % 200 < 36 {
                ("배고파요" as NSString).draw(at: NSPoint(x: x+6, y: y+68),
                    withAttributes: [.font: NSFont.boldSystemFont(ofSize: 12), .foregroundColor: NSColor.white,
                                     .backgroundColor: NSColor.black.withAlphaComponent(0.6)])
            } else if sleeping || (tick < cheer && i == 0) {
                let label = (sleeping ? " zZ " : " ♪ ") as NSString
                label.draw(at: NSPoint(x:x+41, y:y+65), withAttributes: [
                    .foregroundColor: NSColor.white, .backgroundColor: NSColor.black.withAlphaComponent(0.54),
                    .font: NSFont.boldSystemFont(ofSize: 13)])
            }
        }
    }
}

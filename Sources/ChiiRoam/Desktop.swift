import AppKit

final class Desktop: NSView {
    var count = 1
    var cottage = false
    var tick = 0
    var cheer = 0
    var frames = (0..<3).map { id in (0..<4).map { Art.frame(id, $0) } }
    lazy var panel = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)

    func setup(folder: URL) {
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.level = .init(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        panel.contentView = self
        for i in 0..<3 {
            for j in 0..<4 {
                let path = folder.appendingPathComponent("\(i)-\(j).png")
                if let image = NSImage(contentsOf: path), image.isValid { frames[i][j] = image }
            }
        }
        resize()
        panel.orderFrontRegardless()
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
            let cycle = (t / period + Double(i)*0.36).truncatingRemainder(dividingBy: 1)
            let angle = min(1, cycle/0.75) * 2 * Double.pi
            let sleeping = cycle > 0.82 && tick >= cheer
            let walking = cycle < 0.75 && tick >= cheer
            let left = cottage ? 102.0 : 12.0
            let x = left + max(0, bounds.width-left-85) * (0.5-0.48*cos(angle))
            let bob = tick < cheer ? abs(sin(t*8))*18 : walking ? abs(sin(t*7))*4 : 0
            let y = 6 + Double(i)*28 + bob
            let pose = sleeping ? 3 : walking ? 1 + tick/3%2 : 0
            NSGraphicsContext.saveGraphicsState()
            let tr = NSAffineTransform()
            tr.translateX(by: x+36, yBy: y)
            if cycle > 0.375 { tr.scaleX(by: -1, yBy: 1) }
            tr.concat()
            frames[i][pose].draw(in: NSRect(x: -36, y: 0, width: 72, height: 72))
            NSGraphicsContext.restoreGraphicsState()
            if sleeping || (tick < cheer && i == 0) {
                let label = (sleeping ? " zZ " : " ♪ ") as NSString
                label.draw(at: NSPoint(x:x+41, y:y+65), withAttributes: [
                    .foregroundColor: NSColor.white, .backgroundColor: NSColor.black.withAlphaComponent(0.54),
                    .font: NSFont.boldSystemFont(ofSize: 13)])
            }
        }
    }
}

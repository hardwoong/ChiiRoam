import AppKit

// Pixel coordinates start at the top left. Four poses per spirit.
enum Art {
    static func frame(_ id: Int, _ pose: Int) -> NSImage {
        NSImage(size: NSSize(width: 20, height: 20), flipped: false) { _ in
            NSGraphicsContext.current?.shouldAntialias = false
            Spirit.draw(id, pose) { x, y, w, h, c in
                NSColor(srgbRed: CGFloat(c >> 16)/255, green: CGFloat((c>>8)&255)/255,
                        blue: CGFloat(c&255)/255, alpha: 1).setFill()
                NSRect(x: x, y: 20-y-h, width: w, height: h).fill()
            }
            return true
        }
    }
}

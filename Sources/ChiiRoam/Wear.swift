import AppKit

/// Where a character's head and neck are in its standing cell, and how far they move in every other cell.
/// Comes from assets/fit.json, shared with Windows.
struct Fit: Decodable {
    let hat, pin, neck: [Double]
    let cells: [String: [[Double]]]?
}

/// Costumes drawn for this app and worn over whatever picture a friend is using. Numbers match windows/wear.py.
enum Wear {
    static let fits: [String: Fit] = Bundle.main.url(forResource: "fit", withExtension: "json")
        .flatMap { try? JSONDecoder().decode([String: Fit].self, from: Data(contentsOf: $0)) } ?? [:]
    /// Standing, walking, leaping.
    static let air = [0, 0.45, 1], beats = 12
    // Every layer is drawn on one canvas size, with the head or neck at this point.
    static let canvas = CGSize(width: 240, height: 130), pin = CGPoint(x: 120, y: 62)
    /// The user's own pictures, by costume.
    private static var own = [String: NSImage]()
    private static var layers = [String: NSImage]()
    private static let ink = 0x4a352a

    /// Transparent pictures in Sprites/costumes replace the drawn ones on this computer only.
    static func load(_ folder: URL) {
        own = [:]
        for item in Meadow.costumes {
            let image = NSImage(contentsOf: folder.appendingPathComponent("costumes").appendingPathComponent(item.key+".png"))
            if let image, image.isValid, image.size.width > 0 { own[item.key] = image }
        }
    }

    // MARK: Brushes
    private static func color(_ hex: Int) -> CGColor {
        CGColor(srgbRed: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255, alpha: 1)
    }
    /// Start point, then 2, 4 or 6 numbers per segment.
    private static func curve(_ points: [Double]...) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: points[0][0], y: points[0][1]))
        for q in points.dropFirst() {
            let dots = stride(from: 0, to: q.count, by: 2).map { CGPoint(x: q[$0], y: q[$0+1]) }
            switch dots.count {
            case 1: path.addLine(to: dots[0])
            case 2: path.addQuadCurve(to: dots[1], control: dots[0])
            default: path.addCurve(to: dots[2], control1: dots[0], control2: dots[1])
            }
        }
        return path
    }
    private static func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> CGPath {
        CGPath(ellipseIn: CGRect(x: x-rx, y: y-ry, width: rx*2, height: ry*2), transform: nil)
    }
    private static func fill(_ c: CGContext, _ path: CGPath, _ hex: Int) {
        c.addPath(path); c.setFillColor(color(hex)); c.fillPath()
    }
    private static func stroke(_ c: CGContext, _ path: CGPath, _ hex: Int, _ width: Double) {
        c.addPath(path); c.setStrokeColor(color(hex)); c.setLineWidth(width); c.strokePath()
    }
    private static func cord(_ c: CGContext, _ path: CGPath, _ wide: Double, _ hex: Int, _ thin: Double) {
        stroke(c, path, ink, wide); stroke(c, path, hex, thin)
    }
    private static func scoped(_ c: CGContext, turn: Double = 0, clip: CGPath? = nil, _ body: () -> Void) {
        c.saveGState()
        c.rotate(by: turn*Double.pi/180)
        if let clip { c.addPath(clip); c.clip() }
        body()
        c.restoreGState()
    }

    // MARK: Costumes
    private static func leaf(_ c: CGContext, _ tx: Double, _ ty: Double, _ fat: Double, _ light: Int = 0x93d36a, _ dark: Int = 0x6cb74c) {
        let d = hypot(tx, ty), nx = -ty/d*fat, ny = tx/d*fat
        let body = curve([0, 0], [tx*0.25+nx, ty*0.25+ny, tx*0.75+nx, ty*0.75+ny, tx, ty], [tx*0.8-nx*0.9, ty*0.8-ny*0.9, tx*0.25-nx, ty*0.25-ny, 0, 0])
        let half = curve([0, 0], [tx*0.5+nx*0.12, ty*0.5+ny*0.12, tx, ty], [tx*0.8-nx*1.4, ty*0.8-ny*1.4, tx*0.25-nx*1.4, ty*0.25-ny*1.4, 0, 0])
        scoped(c, clip: body) {
            fill(c, body, ny < 0 ? light : dark)
            fill(c, half, ny < 0 ? dark : light)
        }
        stroke(c, curve([tx*0.1, ty*0.1], [tx*0.5+nx*0.12, ty*0.5+ny*0.12, tx*0.8, ty*0.8]), 0x4c8f38, 1.6)
        stroke(c, body, ink, 3.2)
    }
    private static func sprout(_ c: CGContext, _ beat: Double, _ air: Double) {
        c.translateBy(x: 0, y: 3)
        scoped(c, turn: sin(beat)*6-air*10) {
            cord(c, curve([0, 2], [-3, -9, 1, -18]), 8.4, 0x7cc258, 3.4)
            c.translateBy(x: 1, y: -18)
            let flap = sin(beat+0.8)*6+air*16
            scoped(c, turn: flap) { leaf(c, -25, -15, 10) }
            scoped(c, turn: -flap) { leaf(c, 30, -19, 12) }
        }
        c.rotate(by: 7*Double.pi/180)
        let clip = CGPath(roundedRect: CGRect(x: -12, y: -3, width: 24, height: 9.5), cornerWidth: 4.7, cornerHeight: 4.7, transform: nil)
        fill(c, clip, 0xffd25a)
        stroke(c, clip, ink, 2.8)
        stroke(c, curve([-6.5, 0.2], [1, 0.2]), 0xfff3c4, 2)
    }
    private static func acorn(_ c: CGContext, _ beat: Double, _ air: Double) {
        c.translateBy(x: 0, y: 7-air*3)
        c.rotate(by: (-5+sin(beat)*1.2)*Double.pi/180)
        cord(c, curve([1, -30], [1, -38, 5, -42, 11, -44]), 10.5, 0x8d5c36, 5)
        scoped(c) {
            c.translateBy(x: 3, y: -35)
            scoped(c, turn: sin(beat)*5-air*14) { leaf(c, -23, -9, 8, 0xa8d468, 0x84b94c) }
        }
        let dome = curve([-36, 2], [-37, -28, -17, -36, 0, -36], [17, -36, 37, -28, 36, 2], [0, 14, -36, 2])
        scoped(c, clip: dome) {
            fill(c, dome, 0xa2652f)
            fill(c, oval(-9, -13, 37, 31), 0xbf8046)
            for r in 0..<5 {
                let y = -31+Double(r)*8.4, reach = 3.1+Double(r)*0.93
                for n in -4..<5 {
                    let x = (Double(n)+Double(r % 2)*0.5)*(9+Double(r)*1.1)
                    stroke(c, curve([x-reach, y+1.3], [x, y+8, x+reach, y+1.3]), 0x87501f, 1.9)
                }
            }
            stroke(c, curve([-17, -29.5], [-24, -27.4, -27, -20]), 0xe2ab6f, 3)
        }
        stroke(c, dome, ink, 3.2)
        cord(c, curve([-36, 3], [0, 16, 36, 3]), 13.5, 0xd49a5a, 7.4)
        stroke(c, curve([-31, 3], [-16, 8, -3, 8.6]), 0xefc590, 2.2)
    }
    private static func twinkle(_ c: CGContext, _ x: Double, _ y: Double, _ r: Double, _ hex: Int = 0xffe07a) {
        let path = CGMutablePath()
        path.addLines(between: (0..<8).map { n in
            let a = Double(n)*Double.pi/4-Double.pi/2, d = n % 2 == 0 ? r : r*0.4
            return CGPoint(x: x+cos(a)*d, y: y+sin(a)*d)
        })
        fill(c, path, hex)
    }
    private static func cape(_ c: CGContext, _ half: Double, _ spread: Double, _ beat: Double, _ air: Double) {
        let w = sin(beat)*4, lift = air*24, reach = half+spread, low = 38+(spread-25)*0.35
        let cloth = curve([-half+5, -4], [-half-9, 6, -reach-2, 20-lift*0.5, -reach-w-air*7, low-2-lift],
                          [-reach*0.72, low+8-w-lift*0.6, -reach*0.5, low-3+w-lift*0.4, -reach*0.3, low+4-lift*0.2],
                          [-reach*0.1, low+9+w, reach*0.12, low+9-w, reach*0.3, low+4-lift*0.2],
                          [reach*0.5, low-3-w-lift*0.4, reach*0.72, low+8+w-lift*0.6, reach-w+air*7, low-2-lift],
                          [reach+2, 20-lift*0.5, half+9, 6, half-5, -4], [-half+5, -4])
        scoped(c, clip: cloth) {
            let night = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [color(0x33407c), color(0x6b6fc0)] as CFArray, locations: nil)!
            c.drawLinearGradient(night, start: CGPoint(x: 0, y: -5), end: CGPoint(x: 0, y: low+6), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            stroke(c, cloth, 0xf5d983, 8.6)
            for s in [-1.0, 1] {
                stroke(c, curve([s*(half+1), 8], [s*(half+7), 20-lift*0.4, s*(half+8), low-lift]), 0x2b3669, 2.2)
                let glow = 0.75+0.25*sin(beat+s)
                twinkle(c, s*(half+spread*0.62)-w*0.5, 25-lift*0.75, 6.2*glow)
                twinkle(c, s*(half+4), 12-lift*0.3, 3.4*(1.7-glow), 0xfff4cf)
                twinkle(c, s*(half-3), 31-lift*0.3, 3.6, 0xfff4cf)
            }
        }
        stroke(c, cloth, ink, 3.2)
    }
    /// The front of the cape. Friends with a scarf of their own only get the buckle.
    private static func clasp(_ c: CGContext, _ half: Double, band: Bool) {
        let y = band ? 8.0 : 13
        if band {
            cord(c, curve([-half, -1], [0, 15, half, -1]), 12.5, 0x46549a, 6.4)
            stroke(c, curve([-half+7, 0.2], [-half*0.4, 6.5, -9, 6.3]), 0x7d8ad0, 1.8)
        }
        let disc = oval(0, y, 9, 9), moon = oval(-0.6, y, 5.6, 5.6)
        fill(c, disc, 0xffd25a)
        stroke(c, disc, ink, 2.8)
        scoped(c, clip: moon) {
            fill(c, moon, 0xfffbe6)
            fill(c, oval(2.3, y-1.4, 4.8, 4.8), 0xffd25a)
        }
    }

    private static func bitmap(_ w: Int, _ h: Int, _ body: (CGContext) -> Void) -> NSImage {
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        body(c)
        return NSImage(cgImage: c.makeImage()!, size: NSSize(width: w, height: h))
    }
    /// One costume picture, kept because friends are redrawn many times a second.
    private static func layer(_ item: String, front: Bool, _ tick: Int = 0, _ level: Int = 0, _ neck: [Double] = []) -> NSImage {
        let beat = front && item == "cape" ? 0 : tick % beats
        let key = "\(item)-\(front)-\(beat)-\(level)-\(item == "cape" ? neck : [])"
        if let image = layers[key] { return image }
        let image = bitmap(Int(canvas.width), Int(canvas.height)) { c in
            c.translateBy(x: pin.x, y: canvas.height-pin.y)
            c.scaleBy(x: 1, y: -1)
            c.setLineCap(.round)
            c.setLineJoin(.round)
            let turn = Double(beat)*2*Double.pi/Double(beats)
            switch item {
            case "sprout": sprout(c, turn, air[level])
            case "acorn": acorn(c, turn, air[level])
            default: front ? clasp(c, neck[2], band: neck[4] > 0) : cape(c, neck[2], neck[3], turn, air[level])
            }
        }
        layers[key] = image
        return image
    }

    // MARK: Dressing
    /// What a friend has on and how it moves right now.
    struct Outfit {
        var item = "", key = "", row = 0, col = 0, tick = 0, level = 0
    }
    /// Draw a picture into area with its costume, in flipped and unflipped contexts alike.
    static func paint(_ image: NSImage, in area: NSRect, _ outfit: Outfit, alpha: Double = 1) {
        func put(_ image: NSImage, _ rect: NSRect) {
            image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: nil)
        }
        guard !outfit.item.isEmpty, let fit = fits[outfit.key] else { return put(image, area) }
        let item = outfit.item, isCape = item == "cape"
        let move = fit.cells?[String(outfit.row)]?[outfit.col] ?? [0, 0, 0, 0, 0]
        let spot = isCape ? fit.neck : item == "sprout" ? fit.pin : fit.hat, k = isCape ? 1 : spot[2]
        // Hats and pins turn with the head, capes with the neck.
        let anchor = isCape ? (spot[0]+move[3], spot[1]+move[4]) : (fit.hat[0]+move[0], fit.hat[1]+move[1])
        let shift = isCape ? (0, 0) : (spot[0]-fit.hat[0], spot[1]-fit.hat[1])
        let down = NSGraphicsContext.current?.isFlipped == true ? 1.0 : -1
        func wear(_ picture: NSImage, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
            NSGraphicsContext.saveGraphicsState()
            let old = NSGraphicsContext.current!.imageInterpolation
            NSGraphicsContext.current!.imageInterpolation = .high
            let tr = NSAffineTransform()
            tr.translateX(by: area.minX, yBy: down > 0 ? area.minY : area.maxY)
            tr.scaleX(by: area.width/192, yBy: area.height/208)
            tr.translateX(by: anchor.0, yBy: anchor.1*down)
            tr.rotate(byDegrees: move[2]*down)
            tr.concat()
            put(picture, NSRect(x: x+shift.0, y: down > 0 ? y+shift.1 : -(y+shift.1+h), width: w, height: h))
            NSGraphicsContext.current!.imageInterpolation = old
            NSGraphicsContext.restoreGraphicsState()
        }
        if let mine = own[item] {
            let wide = isCape ? 2*(spot[2]+spot[3]) : k*(item == "sprout" ? 56 : 92), high = wide*mine.size.height/mine.size.width
            if isCape { wear(mine, -wide/2, -4, wide, high) }
            put(image, area)
            if !isCape { wear(mine, -wide/2, 12*k-high, wide, high) }
            return
        }
        func whole(_ front: Bool) {
            wear(layer(item, front: front, outfit.tick, outfit.level, spot), -pin.x*k, -pin.y*k, canvas.width*k, canvas.height*k)
        }
        if isCape { whole(false) }
        put(image, area)
        if !isCape || move.count < 6 { whole(true) } // A sixth number leaves the clasp out.
    }

    /// A friend on a 256 x 256 canvas, with room for hats above and capes at the sides.
    static func dressed(_ image: NSImage, _ outfit: Outfit) -> NSImage {
        bitmap(256, 256) { c in
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
            NSGraphicsContext.current!.imageInterpolation = image.size.width > 60 ? .high : .none
            paint(image, in: NSRect(x: 32, y: 0, width: 192, height: 208), outfit)
            NSGraphicsContext.restoreGraphicsState()
        }
    }
    /// The costume alone in the middle of a 192 x 208 cell.
    static func hanger(_ item: String) -> NSImage {
        bitmap(192, 208) { c in
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
            NSGraphicsContext.current!.imageInterpolation = .high
            if let mine = own[item] {
                let s = min(160/mine.size.width, 160/mine.size.height), w = mine.size.width*s, h = mine.size.height*s
                mine.draw(in: NSRect(x: 96-w/2, y: 104-h/2, width: w, height: h))
            } else {
                let (k, x, y) = ["sprout": (2.3, 90.0, 146.0), "acorn": (1.75, 96, 130)][item] ?? (1.4, 96, 72)
                for front in item == "cape" ? [false, true] : [true] {
                    layer(item, front: front, 2, 0, [0, 0, 24, 38, 1])
                        .draw(in: NSRect(x: x-pin.x*k, y: 208-y-(canvas.height-pin.y)*k, width: canvas.width*k, height: canvas.height*k))
                }
            }
            NSGraphicsContext.restoreGraphicsState()
        }
    }
}

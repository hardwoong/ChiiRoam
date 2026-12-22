import AppKit

/// A whole hunt is drawn on this one view, 30 times a second while it lasts. The foe's feet are the origin
/// and y grows downwards. Numbers match windows/stage.py.
final class StageView: NSView {
    static let size = NSSize(width: 640, height: 330), feet = NSPoint(x: 320, y: 260)
    static let bumps: [(Double, Double, Double)] = [(-46, 30, 20), (-50, 56, 20), (-36, 80, 20), (-12, 94, 20), (14, 94, 20),
                                                    (38, 80, 20), (50, 56, 20), (46, 30, 20), (22, 18, 18), (-22, 18, 18)]
    private unowned let desk: Desktop
    private let ink = NSColor(srgbRed: 0.29, green: 0.208, blue: 0.165, alpha: 1)
    override var isFlipped: Bool { true }

    init(desk: Desktop) {
        self.desk = desk
        super.init(frame: NSRect(origin: .zero, size: Self.size))
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
        isHidden = true
    }
    required init?(coder: NSCoder) { nil }

    // MARK: Brushes
    private func color(_ hex: Int, _ alpha: Double = 1) -> NSColor {
        NSColor(srgbRed: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255, alpha: max(0, min(1, alpha)))
    }
    /// Repeatable jitter, so shapes look hand-made without flickering.
    private func noise(_ seed: Int, _ n: Int) -> Double {
        let v = sin(Double(seed)*12.9898+Double(n)*78.233)*43758.5453
        return v-floor(v)
    }
    private func scoped(_ x: Double = 0, _ y: Double = 0, turn: Double = 0, sx: Double = 1, sy: Double = 1, _ body: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        let tr = NSAffineTransform()
        tr.translateX(by: x, yBy: y)
        tr.rotate(byDegrees: turn)
        tr.scaleX(by: sx, yBy: sy)
        tr.concat()
        body()
        NSGraphicsContext.restoreGraphicsState()
    }
    private func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ fill: NSColor) {
        fill.setFill()
        NSBezierPath(ovalIn: NSRect(x: x-rx, y: y-ry, width: rx*2, height: ry*2)).fill()
    }
    private func line(_ points: [(Double, Double)], _ width: Double, _ ink: NSColor, fill: NSColor? = nil) {
        let path = NSBezierPath()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.move(to: NSPoint(x: points[0].0, y: points[0].1))
        points.dropFirst().forEach { path.line(to: NSPoint(x: $0.0, y: $0.1)) }
        if let fill { path.close(); fill.setFill(); path.fill() }
        ink.setStroke()
        path.stroke()
    }
    /// bottom is the distance of the text's lower edge above the ground.
    private func text(_ s: String, bottom: Double, _ size: Double, _ ink: NSColor) {
        let font = NSFont(name: "Jua-Regular", size: size) ?? .boldSystemFont(ofSize: size)
        let halo = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: NSColor.white, .strokeColor: NSColor.white, .strokeWidth: 28])
        let body = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: ink])
        let at = NSPoint(x: -body.size().width/2, y: -bottom-body.size().height)
        halo.draw(at: at)
        body.draw(at: at)
    }
    private func shadow(_ x: Double, _ y: Double, _ rx: Double, lift: Double = 0, alpha: Double = 1) {
        let k = max(0.45, 1-lift/130)
        oval(x, y, rx*k, rx*0.17*k, color(0x1f3338, 0.26*k*alpha))
    }
    /// A brush-like stroke: thin at both ends, widest near its head.
    private func streak(_ x: Double, _ y: Double, _ angle: Double, _ length: Double, _ width: Double, _ fill: NSColor) {
        scoped(x, y, turn: angle*180/Double.pi) {
            let s = NSBezierPath(), head = NSPoint(x: length, y: 0)
            s.move(to: .zero)
            s.curve(to: head, controlPoint1: NSPoint(x: length*0.48, y: -width*0.67), controlPoint2: NSPoint(x: length*0.81, y: -width*0.67))
            s.curve(to: .zero, controlPoint1: NSPoint(x: length*0.81, y: width*0.67), controlPoint2: NSPoint(x: length*0.48, y: width*0.67))
            fill.setFill()
            s.fill()
        }
    }
    private func puff(_ x: Double, _ y: Double, _ size: Double, _ seed: Int) {
        guard size > 4 else { return }
        let blobs = (0..<4).map { n -> (Double, Double, Double) in
            let a = Double(n)*Double.pi/2+(noise(seed, n)-0.5)*0.8
            return (x+cos(a)*size*0.5, y+sin(a)*size*0.38, size*(0.52+noise(seed, n+9)*0.2))
        }
        for b in blobs { oval(b.0, b.1, b.2+1.1, b.2+1.1, ink) }
        scoped {
            let edge = NSBezierPath()
            for b in blobs { edge.appendOval(in: NSRect(x: b.0-b.2+1.1, y: b.1-b.2+1.1, width: b.2*2-2.2, height: b.2*2-2.2)) }
            edge.addClip()
            color(0xead9c0).setFill()
            NSRect(x: x-size*2, y: y-size*2, width: size*4, height: size*4).fill()
            for b in blobs { oval(b.0-size*0.13, b.1-size*0.24, b.2-1.1, b.2-1.1, color(0xfffaf0)) }
        }
    }
    /// Uneven spikes in four layers, so the outline swells and thins like ink.
    private func flash(_ x: Double, _ y: Double, _ size: Double, _ seed: Int) {
        let count = 11, spikes = (0..<count).map { (Double($0)*2*Double.pi/11+(noise(seed, $0)-0.5)*0.26, 0.72+noise(seed, $0+20)*0.46) }
        for (grow, inner, fill) in [(1.13, 0.56, ink), (1, 0.5, color(0xf58a3c)), (0.8, 0.42, color(0xffd95e)), (0.52, 0.3, color(0xfffdf3))] {
            let s = NSBezierPath()
            for (n, spike) in spikes.enumerated() {
                let after = spikes[(n+1) % count].0+(n == count-1 ? 2*Double.pi : 0), b = (spike.0+after)/2
                let tip = NSPoint(x: x+cos(spike.0)*size*spike.1*grow, y: y+sin(spike.0)*size*spike.1*grow)
                n == 0 ? s.move(to: tip) : s.line(to: tip)
                s.line(to: NSPoint(x: x+cos(b)*size*inner*grow, y: y+sin(b)*size*inner*grow))
            }
            s.close()
            fill.setFill()
            s.fill()
        }
    }
    private func star(_ x: Double, _ y: Double, _ size: Double, _ turn: Double) {
        guard size > 1 else { return }
        line((0..<10).map { n in
            let a = turn+Double(n)*Double.pi/5, r = n % 2 == 0 ? size : size*0.5
            return (x+cos(a)*r, y+sin(a)*r)
        }, 2, ink, fill: color(0xffd95e))
    }
    /// x, y is the middle of the feet; the picture leans around its own middle.
    private func sprite(_ image: NSImage, _ x: Double, _ y: Double, _ w: Double, _ h: Double, turn: Double = 0,
                        sx: Double = 1, sy: Double = 1, alpha: Double = 1, outfit: Wear.Outfit = .init()) {
        scoped(x, y, sx: sx, sy: sy) {
            scoped(0, -h*0.45, turn: turn) {
                NSGraphicsContext.current?.imageInterpolation = image.size.width > 60 ? .high : .none
                Wear.paint(image, in: NSRect(x: -w/2, y: -h*0.55, width: w, height: h), outfit, alpha: max(0, min(1, alpha)))
            }
        }
    }

    // MARK: Scene
    override func draw(_ dirtyRect: NSRect) {
        guard let foe = desk.foe else { return }
        let clock = desk.clock
        scoped(Self.feet.x, Self.feet.y) {
            let cast = (0..<desk.count).filter(desk.staged).sorted { foe.posts[$0]!.dy > foe.posts[$1]!.dy }
            let hits = cast.map { (i: $0, v: foe.phase($0, clock)-Hunt.contact) }.filter { $0.v >= 0 && $0.v < 26 }
            if let won = foe.won { leave(foe, clock-Double(won-foe.born)*3, clock) } else { stand(foe, clock, hits.min { $0.v < $1.v }) }
            for hit in hits { behind(foe.posts[hit.i]!, hit.v, hit.i) }
            for i in cast { friend(i, foe.posts[i]!, foe.phase(i, clock), clock) }
            for hit in hits { front(foe.posts[hit.i]!, hit.v, hit.i) }
            if let won = foe.won {
                text("물리쳤다!  +\(desk.prize)잎", bottom: 120+(clock-Double(won-foe.born)*3)*0.6, 22, color(0x4d8a3f))
            } else { gauge(foe, clock) }
        }
    }

    private func stand(_ foe: Hunt, _ clock: Double, _ hit: (i: Int, v: Double)?) {
        let v = hit?.v ?? 99, side = hit.map { foe.posts[$0.i]!.dx < 0 ? 1.0 : -1 } ?? 1
        let held = v < 4, e = held ? 0 : exp(-(v-3)/5), wave = cos(max(0, v-3)*0.95)
        let dx = held ? side*(Int(v) % 2 == 0 ? 4 : 8) : side*17*e*wave
        let breath = sin(clock*Double.pi/24)*0.014
        let sx = 1+(held ? 0.1 : 0.1*e*wave)+breath, sy = 1-(held ? 0.12 : 0.12*e*wave)-breath
        // Springs out of the ground with a small overshoot.
        let k = min(1, clock/18)-1, rise = max(0.05, 1+2.7*k*k*k+1.7*k*k), tired = v < 19 || foe.health < 0.3
        shadow(dx*0.6, 0, 60)
        if let sheet = desk.foeSheet {
            let image = tired ? sheet.rows[5][4+Int(v < 19 ? v/4 : clock/8) % 3] : sheet.rows[0][Int(clock/6) % 6]
            sprite(image, dx, 8, 162, 176, turn: side*8*e*wave, sx: sx, sy: sy*rise)
        } else {
            scoped(dx, 0, turn: side*8*e*wave, sx: sx, sy: -sy*rise) { bush(tired: tired, color(0x2f4a33)) }
        }
        if clock < 24 {
            let t = clock/24
            for s in [-1.0, 1] { puff(s*(46+44*Hunt.easeOut(t)), -4-8*t, 17*(1-t), s > 0 ? 3 : 4) }
        }
    }

    /// A beaten character is not hurt: it just runs away. The bush falls apart into leaves.
    private func leave(_ foe: Hunt, _ since: Double, _ clock: Double) {
        let t = min(1, since/66)
        if let sheet = desk.foeSheet {
            let k = max(0, (since-5)/61), x = foe.exit*200*(0.55*k+0.45*k*k)
            shadow(x, 0, 60, alpha: 1-t)
            for n in 0..<3 where since > 5 { puff(-foe.exit*(20+Double(n)*22)+x*0.4, -5-Double(n)*4*k, (17-Double(n)*3)*(1-k*1.6), n) }
            let image = since < 5 ? sheet.rows[5][5] : sheet.rows[foe.exit > 0 ? 1 : 2][Int(clock/2.2) % 8]
            return sprite(image, x, 8-(since < 5 ? 0 : abs(sin(since*0.45))*6), 162, 176, alpha: (1-t)*2.5)
        }
        for n in 0..<10 {
            let a = Double(n)*0.628, far = 20+t*78
            oval(cos(a)*far, -55-sin(a)*far*0.8, 9*(1-t)+1, 5*(1-t)+1, color([0x8dbb74, 0xffe27a, 0x6f9f5c][n % 3], 1-t*0.6))
        }
        let k = max(0.05, 1-t*1.6)
        if t < 0.6 { scoped(0, -t*70, turn: -t*260, sx: k, sy: -k) { bush(tired: true, color(0x2f4a33)) } }
    }

    private func friend(_ i: Int, _ post: Hunt.Post, _ u: Double, _ clock: Double) {
        let p = Hunt.pose(u, clock), side = post.dx < 0 ? 1.0 : -1
        let x = post.dx+(post.hx-post.dx)*p.travel-side*p.back, y = -(post.dy+(post.hy-post.dy)*p.travel)
        // Which way the picture itself has to be turned over: spirits face right, tailed friends left.
        let image: NSImage, w: Double, h: Double, row: Int, col: Int, flip = desk.sheets[i].map { $0.tailed ? -side : 1 } ?? side
        if let sheet = desk.sheets[i] {
            (w, h) = (84, 91)
            let right = side > 0 && !sheet.tailed
            switch p.face {
            case .glare: (row, col) = (right ? 9 : 10, 4)
            case .dash where sheet.glides: (row, col) = (10, 4)
            case .dash: (row, col) = (right ? 1 : 2, u < Hunt.contact ? Int(u) % 8 : 5)
            case .hurt: (row, col) = (5, 3)
            case .daze: (row, col) = (5, 5)
            }
            image = sheet.cell(row, col)
        } else { (image, w, h, row, col) = (desk.frames[i][p.face == .dash ? 1 : 0], 72, 72, 0, 0) }
        shadow(x, y+1, 28, lift: p.lift)
        if u >= 9 && u < Hunt.contact {
            for (n, alpha) in [(2.0, 0.14), (1, 0.3)] {
                sprite(image, x-side*n*25, y-p.lift+n*4, w, h, turn: side*p.turn*flip, sx: p.sx*flip, sy: p.sy, alpha: alpha)
            }
            for (n, dy) in [-60.0, -38, -18].enumerated() {
                streak(x-side*(108+Double(n % 2)*12), y-p.lift+dy+8, side > 0 ? 0 : Double.pi, 66+Double(n)*5, 3.4, color(0xffffff, 0.88))
            }
        }
        sprite(image, x, y-p.lift, w, h, turn: side*p.turn*flip, sx: p.sx*flip, sy: p.sy,
               outfit: desk.outfit(i, row, col, p.face == .glare ? 0 : p.face == .daze ? 1 : 2))
        if u >= 9 && u < 20 {
            let t = (u-9)/11
            for n in 0..<3 {
                let k = Double(n)
                puff(post.dx-side*(18+k*(13+6*Hunt.easeOut(t))+t*8), -post.dy-3-k*5*t, (13-k*2.6)*(1-t), i*7+n)
            }
        }
        if u >= 31 && u < 41 {
            let t = (u-31)/10
            for s in [-1.0, 1] { puff(x+s*(24+30*Hunt.easeOut(t)), y-3-7*t, 12*(1-t), i*7+(s > 0 ? 4 : 5)) }
        }
    }

    // The flash bursts behind whoever leapt, so it never covers a face.
    private func behind(_ post: Hunt.Post, _ v: Double, _ i: Int) {
        let side = post.dx < 0 ? 1.0 : -1, x = post.hx+side*30, y = -post.hy-56
        if v < 16 {
            let t = Hunt.easeOut(v/16), r = 22+60*t
            let ring = NSBezierPath(ovalIn: NSRect(x: x-r, y: y-r*0.86, width: r*2, height: r*1.72))
            ring.lineWidth = 7*(1-t)+0.5
            color(0xffffff, 0.9*(1-t)).setStroke()
            ring.stroke()
        }
        if v < 5 { flash(x, y, [34, 54, 60, 56, 38][Int(v)], i*31+Int(v)/2) }
    }
    private func front(_ post: Hunt.Post, _ v: Double, _ i: Int) {
        let side = post.dx < 0 ? 1.0 : -1, x = post.hx+side*30, y = -post.hy-56
        if v >= 2 && v < 13 {
            let t = (v-2)/11, far = 40+58*Hunt.easeOut(t)
            for n in 0..<9 {
                let a = Double(n)*2*Double.pi/9+(noise(i, n)-0.5)*0.4
                streak(x+cos(a)*far, y+sin(a)*far, a, 30*(1-t)+4, 4.4*(1-t), color(0xfff3bf))
            }
        }
        if v >= 3 && v < 24 {
            let t = (v-3)/21, d = v-3
            for n in 0..<3 {
                let vx = -side*(1.6+noise(i, n+30)*3)*(n == 0 ? -0.5 : 1), vy = -7.5+noise(i, n+40)*2.5
                star(x+vx*d, y+vy*d+0.36*d*d, 11*(1-t*t*t), v*0.24+Double(n))
            }
            for n in 0..<4 {
                let a = -Double.pi*(0.12+Double(n)*0.25)
                puff(x+cos(a)*(26+34*Hunt.easeOut(t)), y+12+sin(a)*(16+24*Hunt.easeOut(t)), 13*(1-t), i*7+n+50)
            }
        }
    }

    private func gauge(_ foe: Hunt, _ clock: Double) {
        let kind = desk.foeKind, fresh = clock < 90
        text(fresh ? kind.cry : kind.name, bottom: kind.top+13, fresh ? 19 : 15, color(0x2f4a33))
        let bar = NSBezierPath(roundedRect: NSRect(x: -46, y: -kind.top-10, width: 92, height: 10), xRadius: 5, yRadius: 5)
        color(0xfff8e9).setFill(); bar.fill()
        color(foe.health < 0.3 ? 0xe0605e : 0xf6a55c).setFill()
        NSBezierPath(roundedRect: NSRect(x: -44, y: -kind.top-8, width: max(6, 88*foe.health), height: 6), xRadius: 3, yRadius: 3).fill()
        color(0x5a4332).setStroke(); bar.lineWidth = 1.8; bar.stroke()
    }

    /// Drawn with y up; callers flip it.
    private func bush(tired: Bool, _ dark: NSColor) {
        let green = color(0x6f9f5c), light = color(0x8dbb74), brown = color(0xa9794f)
        for x in [-20.0, 20] {
            oval(x, 6, 14, 8.5, dark)
            oval(x, 6, 11.5, 6, color(0x8a6242))
        }
        for (width, ink) in [(9.0, dark), (4.5, brown)] {
            line([(-20, 100), (-34, 128)], width, ink); line([(-27, 114), (-43, 118)], width, ink)
            line([(20, 100), (30, 126)], width, ink); line([(25, 113), (41, 120)], width, ink)
        }
        oval(-36, 131, 10, 6, dark); oval(-36, 131, 7.5, 3.8, light)
        oval(31, 130, 7.5, 7.5, dark); oval(31, 130, 5, 5, color(0xe0605e))
        for b in Self.bumps { oval(b.0, b.1, b.2+3, b.2+3, dark) }
        for b in Self.bumps { oval(b.0, b.1, b.2, b.2, green) }
        oval(0, 55, 48, 46, green)
        for (x, y) in [(-44.0, 62.0), (-30, 86), (4, 100), (34, 84), (47, 50), (-40, 30), (30, 22)] { oval(x, y, 6, 3.5, light) }
        for s in [-1.0, 1] {
            if tired {
                line([(s*28, 64), (s*13, 57), (s*28, 50)], 4, dark)
            } else {
                line([(s*31, 65), (s*10, 57), (s*13, 48), (s*28, 50)], 2.5, dark, fill: color(0xffe27a))
                oval(s*18, 54, 3, 3.6, dark)
                line([(s*35, 75), (s*8, 63)], 5, dark)
            }
        }
        line([(-18, 32), (-11, 39), (-4, 32), (4, 39), (11, 32), (18, 38)], 3.5, dark)
    }
}

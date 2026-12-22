import CoreText
import SwiftUI

// Two hand-drawn dashboard looks. Scenery and gadgets are original; characters come from the user's pack.
// Coordinates match windows/look.py.
enum Tone {
    static let ink = Color(hex: 0x5a4332), muted = Color(hex: 0xa08d78), paper = Color(hex: 0xfff8e9)
    static let card = Color.white, line = Color(hex: 0xead9bd), pink = Color(hex: 0xf9b4bf), peach = Color(hex: 0xffd3ac)
    static let sky = Color(hex: 0xbfe3f2), mint = Color(hex: 0xc4e6b8), butter = Color(hex: 0xffe59a)
    static let lilac = Color(hex: 0xdccff2), green = Color(hex: 0x7dbb6b), alert = Color(hex: 0xd75842)
    static let lcd = Color(hex: 0xc9d6a3), dark = Color(hex: 0x2f3b2c), faint = Color(hex: 0xadbb88)
}

extension Color {
    init(hex: Int) {
        self.init(.sRGB, red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
    }
}

enum Fonts {
    static func load() {
        for name in ["Jua-Regular", "Galmuri11"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

/// Small drawing vocabulary shared by both looks.
struct Ink {
    enum Side { case left, center, right }
    var ctx: GraphicsContext
    var font = "Jua-Regular"

    func path(_ path: Path, _ fill: Color? = nil, _ line: Color? = nil, _ lw: Double = 2) {
        if let fill { ctx.fill(path, with: .color(fill)) }
        if let line { ctx.stroke(path, with: .color(line), style: StrokeStyle(lineWidth: lw, lineCap: .round, lineJoin: .round)) }
    }
    func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0, _ fill: Color? = nil,
             _ line: Color? = nil, _ lw: Double = 2) {
        path(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: min(r, w/2, h/2), style: .circular), fill, line, lw)
    }
    func oval(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ fill: Color? = nil,
              _ line: Color? = nil, _ lw: Double = 2) {
        path(Path(ellipseIn: CGRect(x: cx-rx, y: cy-ry, width: rx*2, height: ry*2)), fill, line, lw)
    }
    private func styled(_ s: String, _ size: Double, _ color: Color) -> GraphicsContext.ResolvedText {
        ctx.resolve(Text(s).font(.custom(font, fixedSize: size)).foregroundColor(color))
    }
    func text(_ s: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ size: Double = 13,
              _ color: Color = Tone.ink, _ side: Side = .left) {
        let lines = s.components(separatedBy: "\n")
        let step = size*1.3
        for (i, line) in lines.enumerated() {
            let anchor: UnitPoint = side == .left ? .leading : side == .center ? .center : .trailing
            let at = p(side == .left ? x : side == .center ? x+w/2 : x+w, y + h/2 + (Double(i)-Double(lines.count-1)/2)*step)
            ctx.draw(styled(line, size, color), at: at, anchor: anchor)
        }
    }
    func wrapped(_ s: String, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ size: Double, _ color: Color) {
        let text = ctx.resolve(Text(s).font(.custom(font, fixedSize: size)).foregroundColor(color))
        let fit = text.measure(in: CGSize(width: w, height: h))
        ctx.draw(text, in: CGRect(x: x+(w-fit.width)/2, y: y+max(0, h-fit.height)/2, width: fit.width, height: h))
    }
    func width(_ s: String, _ size: Double) -> Double {
        styled(s, size, .black).measure(in: CGSize(width: 1000, height: 100)).width
    }
    func bar(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ value: Double, _ fill: Color) {
        box(x, y, w, h, h/2, Color(hex: 0xf3e8d2))
        if value > 0 {
            var inner = self
            inner.ctx.clip(to: Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: h/2))
            inner.box(x, y, max(h, w*min(1, value)), h, h/2, fill)
        }
        box(x, y, w, h, h/2, nil, Tone.ink, 1.6)
    }
    func heart(_ cx: Double, _ cy: Double, _ s: Double, _ fill: Color) {
        path(Path { q in
            q.move(to: p(cx, cy+s*0.9))
            q.addCurve(to: p(cx, cy-s*0.4), control1: p(cx-s*1.7, cy-s*0.2), control2: p(cx-s*0.8, cy-s*1.2))
            q.addCurve(to: p(cx, cy+s*0.9), control1: p(cx+s*0.8, cy-s*1.2), control2: p(cx+s*1.7, cy-s*0.2))
        }, fill, Tone.ink, 1.5)
    }
    func paw(_ cx: Double, _ cy: Double, _ s: Double, _ fill: Color) {
        oval(cx, cy+s*0.35, s*0.55, s*0.45, fill)
        for (dx, dy) in [(-0.7, -0.15), (-0.25, -0.6), (0.25, -0.6), (0.7, -0.15)] {
            oval(cx+dx*s, cy+dy*s, s*0.2, s*0.26, fill)
        }
    }
    func image(_ image: NSImage, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        let soft = image.size.width > 64
        // Dressed friends carry a margin for hats and capes.
        let padded = image.size.width == 256 || image.size.width == 64
        let (x, y, w, h) = padded ? (x-w/6, y-h*48/208, w*256/192, h*256/208) : (x, y, w, h)
        ctx.draw(Image(nsImage: image).interpolation(soft ? .high : .none), in: CGRect(x: x, y: y, width: w, height: h))
    }
}

struct Press { let down, hover, on: Bool }
typealias Sketch = (Ink, Double, Double, Press) -> Void

struct Tap: Identifiable {
    let id: String
    let x, y, w, h: Double
    let label: String
    var on = true
    var look: Sketch?
    let action: () -> Void
}

/// A chunky button with a thick lower edge that sinks when pressed.
func sticker(_ text: String, _ fill: Color, _ icon: String = "", _ size: Double = 13) -> Sketch {
    { ink, w, h, b in
        let line = b.on ? Tone.ink : Color(hex: 0xcdbda5)
        if !b.down { ink.box(1.5, 4, w-3, h-5.5, 12, line, line) }
        let y = b.down ? 3.0 : 1.5
        ink.box(1.5, y, w-3, h-7, 12, b.on ? fill : Color(hex: 0xf4ecdc), line)
        if b.on && b.hover { ink.box(1.5, y, w-3, h-7, 12, .white.opacity(0.25)) }
        let tone = b.on ? Tone.ink : Color(hex: 0xb9a88f)
        if icon.isEmpty { return ink.text(text, 0, y, w, h-7, size, tone, .center) }
        var faded = ink
        faded.ctx.opacity = b.on ? 1 : 0.4
        faded.text(icon, 0, y+3, w, h*0.42, 19, tone, .center)
        ink.text(text, 0, y+h*0.47, w, h*0.33, size, tone, .center)
    }
}

struct SketchStyle: ButtonStyle {
    let tap: Tap
    let font: String
    let hover: Bool
    func makeBody(configuration: Configuration) -> some View {
        Canvas { ctx, size in
            tap.look?(Ink(ctx: ctx, font: font), size.width, size.height,
                      Press(down: configuration.isPressed, hover: hover, on: tap.on))
        }.contentShape(Rectangle())
    }
}

func clock(_ seconds: Double) -> String { String(format: "%d분 %02d초", Int(seconds)/60, Int(seconds)%60) }

@MainActor protocol Look {
    var d: Host { get }
    var font: String { get }
    func taps() -> [Tap]
    func paint(_ ink: Ink)
}

extension Look {
    var s: Meadow { d.state }
    var needs: [(String, Int, Int, Color)] {
        [("발자국", s.steps, s.quest.steps, Tone.peach), ("잎", s.coins, s.quest.coins, Tone.mint),
         ("애정 합계", s.bond, s.quest.love, Tone.pink)]
    }
    var notesY: Double { d.available.count < Roster.ids.count ? 416 : 374 }

    func settings() -> [Tap] {
        var list = [Tap]()
        for (i, key) in Meadow.themes.enumerated() {
            let title = ["숲 일기장", "알 게임기"][i]
            list.append(Tap(id: "theme-"+key, x: 16+158*Double(i), y: 54, w: 150, h: 92, label: "\(title) 화면으로 바꾸기",
                            look: preview(key, title)) { d.setTheme(key) })
        }
        let on = s.tracking
        list.append(Tap(id: "track", x: 16, y: 156, w: 308, h: 44, label: "AI 토큰으로 자동 밥 주기 " + (on ? "끄기" : "켜기"),
                        look: { ink, w, h, _ in
            ink.box(1.5, 1.5, w-3, h-3, 12, Tone.card, Tone.line)
            ink.text("AI 토큰으로 자동 밥 주기", 14, 0, 200, h*0.62, 13)
            ink.text("100만 토큰마다 주먹밥 1개", 14, h*0.46, 200, h*0.45, 10, Tone.muted)
            ink.box(w-56, h/2-11, 42, 22, 11, on ? Tone.green : Color(hex: 0xe2d6c2), Tone.ink, 1.6)
            ink.oval(on ? w-25 : w-45, h/2, 8, 8, Tone.card, Tone.ink, 1.6)
        }) { d.track(!on) })
        var y = 206.0
        func pair(_ a: (String, String, Color, Bool, () -> Void), _ b: (String, String, Color, Bool, () -> Void)) {
            for (x, item) in [(16.0, a), (174.0, b)] {
                list.append(Tap(id: item.0, x: x, y: y, w: 150, h: 38, label: item.1, on: item.3,
                                look: sticker(item.1, item.2), action: item.4))
            }
            y += 42
        }
        if d.available.count < Roster.ids.count {
            pair(("pack-get", "1. 캐릭터 팩 받기", Tone.butter, true, { NSWorkspace.shared.open(Pack.page) }),
                 ("pack-add", d.importing ? "가져오는 중…" : "2. 팩 가져오기", Tone.pink, !d.importing, d.importPack))
        }
        pair(("toggle", d.visible ? "친구들 숨기기" : "친구들 보이기", Tone.sky, true, d.toggleDesktop),
             ("range", s.roamsWide ? "화면 전체 산책 중" : "아래쪽만 산책 중", Tone.mint, true, d.toggleRange))
        pair(("check", d.checking ? "확인 중…" : "업데이트 확인", Tone.card, !d.checking && Updates.current != nil, d.checkUpdates),
             ("releases", "릴리스 목록", Tone.card, true, { NSWorkspace.shared.open(Updates.releases) }))
        pair(("folder", "그림 폴더", Tone.card, true, { NSWorkspace.shared.open(d.skins) }),
             ("restart", "처음부터 다시", Tone.card, true, d.restart))
        list.append(Tap(id: "quit", x: 16, y: y, w: 308, h: 38, label: "종료", look: sticker("종료", Tone.peach)) { NSApp.terminate(nil) })
        return list
    }

    func settingsNotes(_ ink: Ink) {
        let note = !d.warning.isEmpty ? d.warning : !d.updateMessage.isEmpty ? d.updateMessage
            : "ChiiRoam \(Updates.current.map { "v"+$0 } ?? "개발용") · 비공식 팬 프로젝트"
        ink.wrapped(note, 20, notesY, 300, 40, 11, d.warning.isEmpty ? Tone.muted : Tone.alert)
    }

    func preview(_ key: String, _ title: String) -> Sketch {
        let chosen = s.look == key
        return { ink, w, h, _ in
            ink.box(2, 2, w-4, h-4, 14, key == "diary" ? Tone.sky : Tone.lilac, chosen ? Tone.ink : Tone.line, chosen ? 3 : 2)
            if key == "diary" {
                ink.path(Path { q in
                    q.move(to: p(8, 56))
                    q.addCurve(to: p(w-8, 52), control1: p(50, 36), control2: p(100, 40))
                    q.addLine(to: p(w-8, 64)); q.addLine(to: p(8, 64)); q.closeSubpath()
                }, Tone.mint)
                ink.oval(w-30, 22, 8, 8, Tone.butter)
                ink.oval(40, 24, 14, 6, Tone.card)
            } else {
                ink.oval(w/2, 34, 21, 26, Tone.pink, Tone.ink, 1.8)
                ink.box(w/2-12, 22, 24, 18, 4, Tone.lcd, Tone.ink, 1.4)
                for dx in [-9.0, 0, 9] { ink.oval(w/2+dx, 49, 2.5, 2.5, Tone.butter, Tone.ink, 1) }
            }
            ink.box(8, h-27, w-16, 20, 10, Tone.card)
            ink.text((chosen ? "✓ " : "") + title, 8, h-27, w-16, 20, 12, Tone.ink, .center)
        }
    }
}

struct Board: View {
    static let size = CGSize(width: 340, height: 568)
    @ObservedObject var host: Host
    var look: any Look { host.state.look == "egg" ? Egg(d: host) : Diary(d: host) }

    var body: some View {
        let look = look
        ZStack(alignment: .topLeading) {
            TimelineView(.periodic(from: .now, by: 0.2)) { time in
                Canvas { ctx, _ in
                    _ = time.date
                    look.paint(Ink(ctx: ctx, font: look.font))
                }
            }.accessibilityHidden(true)
            ForEach(look.taps()) { tap in
                Button(action: tap.action) { EmptyView() }
                    .buttonStyle(SketchStyle(tap: tap, font: look.font, hover: host.hovered == tap.id))
                    .onHover { host.hovered = $0 ? tap.id : host.hovered == tap.id ? "" : host.hovered }
                    .frame(width: tap.w, height: tap.h)
                    .disabled(!tap.on)
                    .accessibilityLabel(tap.label)
                    .help(tap.look == nil ? tap.label : "")
                    .offset(x: tap.x, y: tap.y)
            }
        }.frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading).clipped()
            .environment(\.colorScheme, .light)
    }
}

struct Dashboard: View {
    @ObservedObject var host: Host
    var body: some View {
        ViewThatFits(in: .vertical) {
            Board(host: host)
            ScrollView { Board(host: host) }.frame(height: 510)
        }
    }
}

import SwiftUI

private let glyphs: [String: [String]] = [
    "feed": ["....#....", "...###...", "..#####..", "..#####..", ".#######.", ".##...##.", "###...###", "###...###", "........."],
    "wash": ["....#....", "...###...", "..#####..", ".#######.", ".##.####.", ".##.####.", ".#######.", "..#####..", "........."],
    "pat": [".........", ".##...##.", "####.####", "#########", "#########", ".#######.", "..#####..", "...###...", "....#...."],
    "nap": ["...###...", ".###.....", ".##......", "###......", "###......", "###.....#", ".###..##.", "..#####..", "........."],
    "stat": [".......##", ".......##", "....##.##", "....##.##", ".##.##.##", ".##.##.##", ".##.##.##", ".##.##.##", "........."],
    "dex": ["..#...#..", ".###.###.", ".###.###.", "#.#...#.#", "##.###.##", "#.#####.#", "..#####..", "..#####..", "........."],
    "work": [".......##", "....####.", "..######.", ".#######.", ".######..", ".#####...", ".####....", "#........", "........."],
    "set": ["...###...", ".#.###.#.", ".#######.", "###...###", "###...###", "###...###", ".#######.", ".#.###.#.", "...###..."]
]

/// An original pocket pet gadget: three buttons, eight icons and a tiny screen.
@MainActor struct Egg: Look {
    let d: Host
    let font = "Galmuri11-Regular"
    static let icons = [("feed", "밥 주기"), ("wash", "씻기기"), ("pat", "쓰다듬기"), ("nap", "재우기"),
                        ("stat", "상태 보기"), ("dex", "동료 찾기"), ("work", "할 일과 옷장"), ("set", "설정")]
    private let plum = Color(hex: 0x8f3a4f)

    func spot(_ n: Int) -> (Double, Double) { (94+50.7*Double(n % 4), n < 4 ? 158 : 316) }

    func taps() -> [Tap] {
        if d.page == "set" {
            return [Tap(id: "back", x: 16, y: 12, w: 78, h: 34, label: "게임기로 돌아가기",
                        look: sticker("‹ 뒤로", Tone.butter, "", 11)) { d.go("home") }] + settings()
        }
        var list = Self.icons.enumerated().map { n, icon in
            let (x, y) = spot(n)
            return Tap(id: "icon-"+icon.0, x: x-18, y: y-13, w: 36, h: 26, label: icon.1) { press(n) }
        }
        let round: Sketch = { ink, w, h, b in
            let sink = b.down ? 2.0 : 0
            if !b.down { ink.oval(w/2, h/2+3, 17, 17, Color(hex: 0xc98a3d), Tone.ink) }
            ink.oval(w/2, h/2+sink, 17, 17, Tone.butter, Tone.ink)
            ink.oval(w/2-5, h/2-6+sink, 5, 3, Color(hex: 0xfff6d2))
        }
        list.append(Tap(id: "egg-a", x: 91, y: 371, w: 42, h: 44, label: "고르기", look: round, action: next))
        list.append(Tap(id: "egg-b", x: 149, y: 383, w: 42, h: 44, label: "확인", look: round, action: confirm))
        list.append(Tap(id: "egg-c", x: 207, y: 371, w: 42, h: 44, label: "뒤로", look: round, action: back))
        for i in 0..<3 {
            let on = i < s.friends, chosen = on && i == d.selected
            let name = on ? d.desktop.names[i] : "???"
            let face = on ? d.face(i, asleep: s.pets[i].sleeping, still: true) : nil
            list.append(Tap(id: "friend\(i)", x: 14+105.3*Double(i), y: 508, w: 101, h: 38,
                            label: on ? name : "아직 만나지 못한 동료", on: on, look: { ink, w, h, _ in
                ink.box(1.5, 1.5, w-3, h-3, 15, chosen ? Tone.butter : Tone.card, chosen ? Tone.ink : Tone.line)
                if let face { ink.image(face, 6, 3, 28, 30) }
                ink.text(name, on ? 34 : 0, 0, on ? w-40 : w, h, 11, on ? Tone.ink : Tone.muted, on ? .left : .center)
            }) { d.selected = i })
        }
        return list
    }

    // A moves, B does, C goes back.
    var items: Int { ["dex": Roster.ids.count, "work": 3+Meadow.costumes.count, "stat": 2][d.page] ?? 1 }

    func next() {
        if d.page == "home" { d.cursor = (d.cursor+1) % 8 } else { d.index = (d.index+1) % items }
    }
    func confirm() {
        switch d.page {
        case "home": press(d.cursor)
        case "dex":
            let key = Roster.ids[d.index]
            if s.met.contains(key) { d.choose(key) } else if key == s.target(d.available) { d.welcome() }
        case "work" where d.index > 2: d.dress(Meadow.costumes[d.index-3].key)
        case "work" where d.index > 0: d.buy(d.index == 1 ? .exam : .cottage)
        default: break
        }
    }
    func back() {
        if d.page == "home" { d.selected = (d.selected+1) % s.friends } else { d.go("home") }
    }
    func press(_ n: Int) {
        d.cursor = n
        let key = Self.icons[n].0
        if n > 3 {
            d.index = key == "dex" ? s.target(d.available).flatMap { Roster.ids.firstIndex(of: $0) } ?? 0 : 0
            return d.go(d.page == key ? "home" : key)
        }
        d.go("home")
        switch key {
        case "feed": d.feed()
        case "wash": d.tend(.wash)
        case "pat": d.tend(.pat)
        default: d.tend(.nap)
        }
    }

    func paint(_ ink: Ink) {
        ink.ctx.fill(Path(CGRect(x: 0, y: 0, width: 340, height: 568)), with: .linearGradient(
            Gradient(colors: [Color(hex: 0xd9f0ea), Color(hex: 0xe6dcf6)]), startPoint: .zero, endPoint: p(340, 568)))
        for (i, x) in stride(from: 12.0, to: 340, by: 28).enumerated() {
            for y in stride(from: i % 2 == 0 ? 12.0 : 26, to: 568, by: 28) { ink.oval(x, y, 3, 3, .white.opacity(0.47)) }
        }
        if d.page == "set" {
            ink.text("설정", 110, 12, 120, 34, 16, Tone.ink, .center)
            return settingsNotes(ink)
        }
        for i in 0..<12 {
            ink.oval(184+Double(i)*14.5, 25-sin(Double(i)/2.6)*9, 4.5, 4.5, [Tone.butter, Tone.pink, Tone.sky][i % 3], Tone.ink, 1.6)
        }
        ink.oval(170, 30, 12, 12, nil, Tone.ink, 7)
        ink.oval(170, 30, 12, 12, nil, Color(hex: 0xe9c46a), 3.5)
        let egg = Path { q in
            q.move(to: p(170, 38))
            q.addCurve(to: p(326, 292), control1: p(258, 38), control2: p(326, 170))
            q.addCurve(to: p(170, 482), control1: p(326, 416), control2: p(258, 482))
            q.addCurve(to: p(14, 292), control1: p(82, 482), control2: p(14, 416))
            q.addCurve(to: p(170, 38), control1: p(14, 170), control2: p(82, 38))
            q.closeSubpath()
        }
        ink.path(egg.offsetBy(dx: 0, dy: 5), Color(hex: 0xc9677d), Tone.ink, 3)
        ink.ctx.fill(egg, with: .linearGradient(Gradient(colors: [Color(hex: 0xffd9df), Color(hex: 0xf294a8)]),
                                                startPoint: p(40, 40), endPoint: p(300, 480)))
        ink.path(egg, nil, Tone.ink, 3)
        ink.path(Path { q in
            q.move(to: p(62, 176))
            q.addCurve(to: p(126, 68), control1: p(76, 122), control2: p(100, 86))
        }, nil, .white.opacity(0.67), 8)
        ink.text("CHIIROAM", 100, 88, 140, 24, 16, Color(hex: 0xa8475e), .center)
        ink.box(52, 124, 236, 228, 38, Color(hex: 0xfff3dc), Tone.ink, 3)
        ink.box(70, 142, 200, 192, 12, Tone.lcd, Tone.ink, 3)
        var lcd = ink
        lcd.ctx.clip(to: Path(roundedRect: CGRect(x: 71.5, y: 143.5, width: 197, height: 189), cornerRadius: 10))
        for (n, icon) in Self.icons.enumerated() {
            let (x, y) = spot(n)
            glyph(lcd, icon.0, x-9, y-9, 2, n == d.cursor || icon.0 == d.page ? Tone.dark : Tone.faint)
        }
        lcd.box(78, 174, 184, 1.5, 0, Color(hex: 0xb3c18f))
        lcd.box(78, 300, 184, 1.5, 0, Color(hex: 0xb3c18f))
        switch d.page {
        case "stat": stat(lcd)
        case "dex": dex(lcd)
        case "work": work(lcd)
        default: home(lcd)
        }
        for (text, x, y) in [("고르기", 112.0, 418.0), ("확인", 170, 430), (d.page == "home" ? "친구" : "뒤로", 228, 418)] {
            ink.text(text, x-30, y, 60, 16, 11, plum, .center)
        }
        ink.text("🍃 \(s.coins)", 120, 450, 100, 18, 11, plum, .center)
        if !d.warning.isEmpty { ink.text(d.warning, 10, 548, 320, 18, 11, Tone.alert, .center) }
    }

    func glyph(_ ink: Ink, _ name: String, _ x: Double, _ y: Double, _ k: Double, _ color: Color) {
        var path = Path()
        for (j, row) in glyphs[name]!.enumerated() {
            for (i, c) in row.enumerated() where c == "#" {
                path.addRect(CGRect(x: x.rounded()+Double(i)*k, y: y.rounded()+Double(j)*k, width: k, height: k))
            }
        }
        ink.path(path, color)
    }
    func say(_ ink: Ink, _ text: String, _ y: Double, _ side: Ink.Side = .center, _ size: Double = 11) {
        ink.text(text, 82, y, 176, 18, size, Tone.dark, side)
    }
    func meter(_ ink: Ink, _ name: String, _ value: Double, _ y: Double) {
        say(ink, name, y, .left)
        for n in 0..<10 { ink.box(134+Double(n)*12, y+4, 9, 9, 0, value >= Double(n+1)*10 ? Tone.dark : Tone.faint) }
    }

    func home(_ ink: Ink) {
        let desk = d.desktop, i = d.selected, c = s.pets[i], tick = desk.tick
        let asleep = c.sleeping, busy = tick < desk.effectUntil[i], eating = tick < desk.mealUntil
        let x = asleep || busy || eating ? 170 : 170+(sin(Double(tick)/14)*7.5).rounded()*4
        let y = tick % 8 < 4 && !asleep ? 4.0 : 0
        ink.image(d.pixels(i, asleep: asleep), x-48, 198-y, 96, 104)
        say(ink, desk.names[i], 177, .left)
        say(ink, c.feeling(s.belly).components(separatedBy: " · ")[0], 177, .right)
        if asleep { say(ink, "z Z", 204, .right, 22) }
        else if eating { glyph(ink, "feed", 224, 236-y, 3, Tone.dark) }
        else if busy { glyph(ink, desk.marks[i] == "🫧" ? "wash" : "pat", 226, 206-y, 3, Tone.dark) }
    }
    func stat(_ ink: Ink) {
        let c = s.pets[d.selected]
        say(ink, d.desktop.names[d.selected], 178)
        if d.index == 0 {
            for (i, row) in [("배부름", s.belly), ("청결", c.clean), ("기운", c.energy), ("애정", Double(c.love))].enumerated() {
                meter(ink, row.0, row.1, 200+22*Double(i))
            }
        } else {
            say(ink, "주먹밥 \(s.rice/1_000_000)/5개", 206)
            say(ink, "먹은 끼니 \(s.eaten)번", 230)
            say(ink, "낮잠 " + (c.sleeping ? clock(c.nap) : "안 자는 중"), 254)
        }
    }
    func dex(_ ink: Ink) {
        let key = Roster.ids[d.index], found = s.met.contains(key)
        ink.image(d.pixelPortrait(key, found: found), 80, 196, 84, 91)
        say(ink, "\(d.index+1)/\(Roster.ids.count)", 178, .left)
        say(ink, found ? d.label(key) : "???", 178, .right)
        if key == s.target(d.available) {
            for (i, need) in needs.enumerated() {
                say(ink, "\(need.0.components(separatedBy: " ")[0]) \(need.1)/\(need.2)", 200+20*Double(i), .right)
            }
            say(ink, s.ready(d.available) ? "확인: 찾기" : "더 모으기", 272, .right)
        } else if found {
            say(ink, d.slots.contains(key) ? "함께 있어요" : "확인: 부르기", 236, .right)
        } else {
            say(ink, "아직 멀리", 226, .right)
            say(ink, "있어요", 246, .right)
        }
    }
    func work(_ ink: Ink) {
        if d.index > 2 {
            let c = Meadow.costumes[d.index-3], owned = s.owned.contains(c.key), mine = s.outfits[d.selected] == c.key
            ink.image(d.costume(c.key, lcd: true), 80, 196, 84, 91)
            say(ink, c.name, 178)
            for (n, perk) in c.perks.enumerated() { say(ink, perk, 200+20*Double(n), .right) }
            return say(ink, mine ? "확인: 벗기" : owned ? "확인: 입히기" : s.canDress(c.key) ? "확인: \(c.cost)잎" : "\(c.cost)잎 필요", 272, .right)
        }
        say(ink, ["하는 일", "시험", "오두막"][d.index], 178)
        switch d.index {
        case 0:
            say(ink, s.jobs % 4 == 3 ? "숲 토벌" : "풀 뽑기", 202)
            meter(ink, "진행", s.progress/s.goal*100, 226)
            say(ink, "\(clock(max(0, s.goal-s.progress))) 남음", 250)
            say(ink, "발자국 \(s.steps)개", 274)
        case 1 where s.rank == 3:
            say(ink, "풀 뽑기 1급!", 226)
        case 1:
            say(ink, "풀 뽑기 \(3-s.rank)급", 206)
            say(ink, "일 \(s.jobs)/\((s.rank+1)*3)회 · 10잎", 230)
            say(ink, s.canBuy(.exam) ? "확인: 시험 보기" : "아직 부족해요", 262)
        default:
            say(ink, s.house ? "완성했어요!" : "25잎이 필요해요", 214)
            if !s.house { say(ink, s.canBuy(.cottage) ? "확인: 짓기" : "잎을 더 모아요", 246) }
        }
    }
}

import SwiftUI

@MainActor struct Diary: Look {
    let d: Host
    let font = "Jua-Regular"
    static let tabs = [("home", "🏡", "집"), ("dex", "🐾", "동료"), ("wear", "👒", "옷장"), ("log", "📖", "기록"), ("set", "⚙️", "설정")]
    static let spots = [76.0, 170, 264]
    static let lines = 9

    func taps() -> [Tap] {
        var list = Self.tabs.enumerated().map { i, tab in
            let on = d.page == tab.0
            return Tap(id: "tab-"+tab.0, x: 14+62.6*Double(i), y: 526, w: 61, h: 42, label: tab.2, look: { ink, w, h, _ in
                ink.box(1.5, on ? 1.5 : 6, w-3, h+16, 13, on ? Tone.butter : Tone.card, on ? Tone.ink : Tone.line)
                ink.text("\(tab.1) \(tab.2)", 0, on ? 4 : 8, w, h-8, 12, on ? Tone.ink : Tone.muted, .center)
            }) { d.go(tab.0) }
        }
        switch d.page {
        case "dex": list += dexTaps()
        case "wear": list += wearTaps()
        case "log": list += logTaps()
        case "set": list += settings()
        default: list += homeTaps()
        }
        return list
    }

    func paint(_ ink: Ink) {
        ink.box(0, 0, 340, 568, 0, Tone.paper)
        for x in stride(from: 10.0, to: 340, by: 20) {
            for y in stride(from: 10.0, to: 568, by: 20) { ink.oval(x, y, 0.8, 0.8, Color(hex: 0xf0e2c6)) }
        }
        ink.text(["dex": "동료 도감", "wear": "옷장", "log": "산책 기록", "set": "설정"][d.page] ?? "숲 일기장", 20, 12, 190, 32, 23)
        ink.box(232, 14, 92, 28, 14, Tone.card, Tone.ink)
        ink.text("🍃 \(s.coins)", 232, 14, 92, 28, 14, Tone.ink, .center)
        ink.box(0, 552, 340, 16, 0, Tone.butter)
        switch d.page {
        case "dex": paintDex(ink)
        case "wear": paintWear(ink)
        case "log": paintLog(ink)
        case "set": settingsNotes(ink)
        default: paintHome(ink)
        }
    }

    // MARK: Home
    func homeTaps() -> [Tap] {
        var list = (0..<s.friends).map { i in
            Tap(id: "friend\(i)", x: Self.spots[i]-42, y: 112, w: 84, h: 104, label: "\(d.desktop.names[i]) 돌보기") { d.selected = i }
        }
        let c = s.pets[d.selected]
        let rice = s.rice >= 1_000_000, count = s.rice / 1_000_000
        let meal = rice ? "밥 주기" : "간식 주기"
        let items: [(String, String, Bool, Sketch, () -> Void)] = [
            ("feed", meal, s.belly <= 99 && !s.allSleeping, { ink, w, h, b in
                sticker(meal, Tone.peach, "🍙")(ink, w, h, b)
                guard rice else { return }
                ink.oval(w-13, 13, 9, 9, Color(hex: 0xef6f6f), Tone.ink, 1.5)
                ink.text("\(count)", w-22, 4, 18, 18, 11, Tone.card, .center)
            }, d.feed),
            ("wash", "씻기기", !c.sleeping && c.clean <= 99, sticker("씻기기", Tone.sky, "🫧"), { d.tend(.wash) }),
            ("pat", "쓰다듬기", !c.sleeping, sticker("쓰다듬기", Tone.pink, "💗"), { d.tend(.pat) }),
            ("nap", c.sleeping ? "깨우기" : "재우기", true,
             sticker(c.sleeping ? "깨우기" : "재우기", Tone.lilac, c.sleeping ? "☀️" : "🌙"), { d.tend(.nap) }),
        ]
        for (i, item) in items.enumerated() {
            list.append(Tap(id: item.0, x: 16+78.7*Double(i), y: 330, w: 72, h: 60, label: item.1, on: item.2, look: item.3, action: item.4))
        }
        if s.target(d.available) != nil {
            list.append(Tap(id: "seek", x: 246, y: 416, w: 68, h: 38, label: "동료 찾으러 가기", on: s.ready(d.available),
                            look: sticker("찾기", Tone.butter), action: d.welcome))
        }
        return list
    }

    func scene(_ outer: Ink, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        let tick = Double(d.desktop.tick)
        let hour = d.hour ?? Calendar.current.component(.hour, from: Date())
        let night = !(6..<19).contains(hour), dusk = (16..<19).contains(hour)
        let frame = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: 20)
        var ink = outer
        ink.ctx.clip(to: frame)
        let sky = night ? [0x4a5580, 0x8d91bd] : dusk ? [0xffc9a8, 0xffe9c9] : [0xaedcf0, 0xe9f7f3]
        ink.ctx.fill(frame, with: .linearGradient(Gradient(colors: sky.map { Color(hex: $0) }), startPoint: p(0, y), endPoint: p(0, y+h)))
        if night {
            ink.oval(x+266, y+30, 14, 14, Color(hex: 0xfff2c2))
            ink.oval(x+260, y+26, 12, 12, Color(hex: 0x565f8b))
            for (sx, sy) in [(40.0, 22.0), (92, 40), (150, 18), (206, 34), (24, 58), (226, 62)] {
                ink.oval(x+sx, y+sy, 1.6, 1.6, Color(hex: 0xfff6d8))
            }
        } else {
            ink.oval(x+266, y+30, 15, 15, Color(hex: dusk ? 0xff9f7a : 0xfff0b8))
            for (sx, sy, k) in [(60.0, 30.0, 1.0), (210, 48, 0.8)] {
                let cx = x + (sx+tick/6).truncatingRemainder(dividingBy: 380) - 40
                for (dx, dy, r) in [(-14.0, 3.0, 9.0), (0, -2, 13), (15, 3, 10)] {
                    ink.oval(cx+dx*k, y+sy+dy*k, r*k*1.2, r*k*0.8, .white)
                }
            }
        }
        func shade(_ hex: Int) -> Color {
            let k = night ? 0.67 : 1.0
            return Color(.sRGB, red: Double(hex >> 16)/255*k, green: Double(hex >> 8 & 255)/255*k, blue: Double(hex & 255)/255*k)
        }
        ink.oval(x+72, y+160, 150, 84, shade(0xb5dca3))
        ink.oval(x+262, y+160, 130, 80, shade(0xaad797))
        if s.house {
            let hx = x+36, hy = y+66
            ink.box(hx-17, hy, 34, 24, 3, shade(0xfff0d2), Tone.ink, 1.8)
            ink.box(hx-5, hy+8, 10, 16, 5, shade(0xd99a6a), Tone.ink, 1.6)
            ink.path(Path { q in
                q.move(to: p(hx-24, hy+3))
                q.addQuadCurve(to: p(hx, hy-23), control: p(hx-14, hy-20))
                q.addQuadCurve(to: p(hx+24, hy+3), control: p(hx+14, hy-20))
                q.closeSubpath()
            }, shade(0xee9a86), Tone.ink, 1.8)
        }
        ink.path(Path { q in
            q.move(to: p(x, y+130))
            q.addCurve(to: p(x+w, y+126), control1: p(x+90, y+108), control2: p(x+200, y+120))
            q.addLine(to: p(x+w, y+h)); q.addLine(to: p(x, y+h)); q.closeSubpath()
        }, shade(0x93cc82))
        for (i, gx) in stride(from: 10.0, to: w, by: 27).enumerated() {
            let gy = y+h-8-Double(i*37 % 26), sway = sin(tick/9+Double(i))*1.5
            for lean in [-3.0, 0, 3] {
                ink.path(Path { q in q.move(to: p(x+gx, gy)); q.addLine(to: p(x+gx+lean+sway, gy-7)) }, nil, shade(0x6fae61), 1.8)
            }
            if i % 3 == 1 {
                ink.oval(x+gx+10, gy-5, 2.8, 2.8, shade(0xffffff))
                ink.oval(x+gx+10, gy-5, 1.2, 1.2, shade(0xffd257))
            }
        }
        outer.path(frame, nil, Tone.ink, 2.5)
    }

    func paintHome(_ ink: Ink) {
        let tick = d.desktop.tick
        scene(ink, 16, 54, 308, 176)
        for (i, cx) in Self.spots.enumerated() {
            guard i < s.friends else {
                ink.box(cx-3, 188, 6, 26, 2, Color(hex: 0xc99b6d), Tone.ink, 1.6)
                ink.box(cx-21, 164, 42, 28, 7, Color(hex: 0xeac796), Tone.ink, 1.8)
                ink.text("?", cx-21, 163, 42, 28, 18, Tone.ink, .center)
                continue
            }
            let chosen = i == d.selected, asleep = s.pets[i].sleeping
            let hop = chosen && !asleep ? abs(sin(Double(tick)*0.55))*5 : 0
            ink.oval(cx, 215, 25-hop, 4.5, Color(hex: 0x284628).opacity(0.24))
            let w = chosen ? 88.0 : 76, h = chosen ? 95.0 : 82
            ink.image(d.face(i, asleep: asleep), cx-w/2, 218-h-hop, w, h)
            if asleep { ink.text("z Z", cx+18, 118, 30, 16, 13, .white) }
        }
        let c = s.pets[d.selected], cx = Self.spots[d.selected]
        let words = c.feeling(s.belly)
        let bw = max(58, ink.width(words, 12)+20), bx = min(max(cx-bw/2, 24), 316-bw)
        ink.box(bx, 66, bw, 24, 12, Tone.card, Tone.ink)
        ink.path(Path { q in q.move(to: p(cx-5, 89)); q.addLine(to: p(cx, 97)); q.addLine(to: p(cx+5, 89)) }, Tone.card, Tone.ink)
        ink.box(cx-4, 85, 8, 4.5, 0, Tone.card)
        ink.text(words, bx, 66, bw, 24, 12, Tone.ink, .center)

        ink.text(d.desktop.names[d.selected], 20, 238, 150, 26, 19)
        for n in 0..<5 {
            ink.heart(222+Double(n)*19, 251, 6.8, c.love >= (n+1)*20 ? Color(hex: 0xf58a9b) : c.love > n*20 ? Color(hex: 0xfbd0d6) : Tone.card)
        }
        for (i, stat) in [("🍙 포만감", s.belly, 0xf6a55c), ("🫧 청결", c.clean, 0x7fc6e6), ("✨ 기운", c.energy, 0xf2cd4e)].enumerated() {
            let x = 16+104.5*Double(i)
            ink.box(x, 272, 99, 48, 13, Tone.card, Tone.line)
            ink.text(stat.0, x+9, 276, 70, 20, 12)
            ink.text("\(Int(stat.1))", x+9, 276, 81, 20, 12, Tone.muted, .right)
            ink.bar(x+9, 301, 81, 10, stat.1/100, Color(hex: stat.2))
        }
        ink.box(16, 400, 308, 66, 15, Tone.card, Tone.line)
        if s.target(d.available) != nil {
            ink.text("다음 동료의 발자국", 28, 405, 150, 22, 13)
            for n in 0..<10 {
                ink.paw(35+Double(n)*20.5, n % 2 == 1 ? 439 : 433, 7,
                        Color(hex: s.steps*10 >= s.quest.steps*(n+1) ? 0xe58f5a : 0xeee1ca))
            }
            ink.text(needs.map { "\($0.0) \(min($0.1, $0.2))/\($0.2)" }.joined(separator: " · "), 28, 446, 212, 18, 10, Tone.muted)
        } else {
            let done = s.met.count == Roster.ids.count
            ink.text(done ? "모든 동료를 만났어요!" : "설정에서 캐릭터 팩을 가져와 보세요", 16, 405, 308, 30, 14, Tone.ink, .center)
            ink.text(done ? "이제 느긋하게 함께 지내요" : "더 많은 동료를 만날 수 있어요", 16, 430, 308, 24, 11, Tone.muted, .center)
        }
        guard d.warning.isEmpty else { return ink.wrapped(d.warning, 20, 474, 300, 36, 12, Tone.alert) }
        ink.text(s.jobs % 4 == 3 ? "숲 토벌" : "풀 뽑기", 20, 474, 70, 36, 13)
        ink.bar(82, 486, 158, 12, s.progress/s.goal, Tone.green)
        ink.text("🌱", 74+158*min(1, s.progress/s.goal), 478, 22, 22, 15)
        ink.text(clock(max(0, s.goal-s.progress)), 246, 474, 78, 36, 12, Tone.muted, .right)
    }

    // MARK: Companions
    func cell(_ n: Int) -> (Double, Double) { (16+78.7*Double(n % 4), 54+92*Double(n/4)) }

    func dexTaps() -> [Tap] {
        var list = [Tap]()
        for (n, key) in Roster.ids.enumerated() where s.met.contains(key) && d.available.contains(key) {
            let (x, y) = cell(n)
            list.append(Tap(id: "dex-"+key, x: x, y: y, w: 72, h: 86,
                            label: "\(Roster.names[n])를 \(d.desktop.names[d.selected]) 자리로 부르기") { d.choose(key) })
        }
        if s.target(d.available) != nil {
            let ready = s.ready(d.available)
            list.append(Tap(id: "seek", x: 16, y: 478, w: 308, h: 42, label: "동료 찾으러 가기", on: ready,
                            look: sticker(ready ? "발자국을 따라가기" : "아직 준비가 더 필요해요", Tone.butter, "", 15), action: d.welcome))
        }
        return list
    }

    func paintDex(_ ink: Ink) {
        ink.text("\(s.met.count)/\(Roster.ids.count)", 118, 15, 60, 28, 14, Tone.muted)
        let tints = [Tone.pink, Tone.sky, Tone.butter, Tone.mint, Tone.lilac, Tone.peach]
        for (n, key) in Roster.ids.enumerated() {
            let (x, y) = cell(n)
            let found = s.met.contains(key), slot = found ? d.slots.firstIndex(of: key) : nil
            ink.box(x, y, 72, 86, 14, found ? Tone.card : Color(hex: 0xf8eed9), slot != nil ? Tone.ink : Tone.line)
            ink.oval(x+36, y+37, 28, 27, found ? tints[n % 6] : Color(hex: 0xefe2c8))
            ink.image(d.portrait(key, found: found), x+8, y+5, 56, 61)
            ink.text(found ? d.label(key) : "???", x, y+65, 72, 18, 11, found ? Tone.ink : Tone.muted, .center)
            if let slot {
                ink.oval(x+63, y+9, 9, 9, Color(hex: 0xf58a9b), Tone.ink, 1.5)
                ink.text("\(slot+1)", x+54, y, 18, 18, 11, Tone.card, .center)
            }
        }
        let (x, y) = cell(11)
        ink.text("동료를 누르면\n지금 고른 자리로\n와요", x-2, y, 78, 86, 10, Tone.muted, .center)
        ink.box(16, 334, 308, 138, 15, Tone.card, Tone.line)
        guard s.target(d.available) != nil else {
            return ink.text("지금 찾을 수 있는 동료를 모두 만났어요!", 16, 334, 308, 138, 14, Tone.ink, .center)
        }
        ink.text("다음 동료를 만나려면", 30, 341, 200, 24, 14)
        for (i, (name, have, need, color)) in needs.enumerated() {
            let yy = 368+25*Double(i)
            ink.text(name, 30, yy, 70, 22, 12)
            ink.bar(96, yy+5, 140, 12, Double(have)/Double(need), color)
            ink.text((have >= need ? "✓ " : "") + "\(have)/\(need)", 240, yy, 72, 22, 12, have >= need ? Tone.green : Tone.muted, .right)
        }
        ink.text("일을 마칠 때마다 발자국을 찾아요. 배부르고 깨끗하면 하나 더!", 26, 446, 290, 20, 10, Tone.muted)
    }

    // MARK: Closet
    func wearTaps() -> [Tap] {
        (0..<s.friends).map { i in
            Tap(id: "friend\(i)", x: 16+104.5*Double(i), y: 54, w: 99, h: 118, label: "\(d.desktop.names[i]) 옷 갈아입히기") { d.selected = i }
        } + Meadow.costumes.enumerated().map { n, c in
            let owned = s.owned.contains(c.key), mine = s.outfits[d.selected] == c.key
            return Tap(id: "wear-"+c.key, x: 238, y: 203+96*Double(n), w: 74, h: 42, label: "\(c.name) " + (mine ? "벗기" : owned ? "입히기" : "사기"),
                       on: s.canDress(c.key), look: sticker(mine ? "벗기" : owned ? "입히기" : "\(c.cost)잎", mine ? Tone.card : owned ? Tone.mint : Tone.butter, "", 14)) { d.dress(c.key) }
        }
    }

    func paintWear(_ ink: Ink) {
        for i in 0..<3 {
            let x = 16+104.5*Double(i), on = i < s.friends, chosen = on && i == d.selected
            ink.box(x, 54, 99, 118, 15, on ? Tone.card : Color(hex: 0xf8eed9), chosen ? Tone.ink : Tone.line)
            ink.oval(x+49.5, 137, 30, 7, on ? [Tone.pink, Tone.sky, Tone.mint][i] : Color(hex: 0xefe2c8))
            if on { ink.image(d.face(i, asleep: s.pets[i].sleeping), x+17.5, 72, 64, 69) }
            ink.text(on ? d.desktop.names[i] : "???", x, 148, 99, 20, 12, on ? Tone.ink : Tone.muted, .center)
        }
        for (n, c) in Meadow.costumes.enumerated() {
            let y = 180+96*Double(n), who = s.outfits.firstIndex(of: c.key)
            ink.box(16, y, 308, 90, 15, Tone.card, Tone.line)
            ink.oval(62, y+45, 34, 34, [Tone.mint, Tone.peach, Tone.lilac][n])
            ink.image(d.costume(c.key), 28, y+8, 68, 74)
            ink.text(c.name, 108, y+13, 126, 22, 16)
            ink.text(c.perks.joined(separator: " · "), 108, y+37, 128, 18, 10, Color(hex: 0x7a6650))
            ink.text(who.map { d.desktop.names[$0]+" 착용 중" } ?? (s.owned.contains(c.key) ? "옷장에 있어요" : "아직 없어요"),
                     108, y+57, 126, 18, 11, who != nil ? Tone.green : Tone.muted)
        }
        ink.box(16, 470, 308, 50, 15, Color(hex: 0xfdf1d6))
        ink.text("지금 풀 뽑기 \(s.grass)잎 · 숲 토벌 \(s.prize)잎", 16, 473, 308, 24, 13, Tone.ink, .center)
        ink.text("한 벌씩이라 친구끼리 나눠 입어요", 16, 495, 308, 20, 10, Tone.muted, .center)
    }

    // MARK: Diary
    var pages: Int { max(1, (s.diary.count+Self.lines-1)/Self.lines) }
    var sheet: Int { min(d.logPage, pages-1) }

    func logTaps() -> [Tap] {
        let exam = s.rank < 3 ? "풀 뽑기 \(3-s.rank)급 시험" : "풀 뽑기 1급", home = s.house ? "오두막 완성!" : "오두막 짓기 · 25잎"
        return [
            Tap(id: "exam", x: 16, y: 54, w: 150, h: 46, label: exam, on: s.canBuy(.exam), look: sticker(exam, Tone.mint)) { d.buy(.exam) },
            Tap(id: "cottage", x: 174, y: 54, w: 150, h: 46, label: home, on: s.canBuy(.cottage), look: sticker(home, Tone.peach)) { d.buy(.cottage) },
            Tap(id: "newer", x: 96, y: 484, w: 38, h: 34, label: "최근 기록", on: sheet > 0, look: sticker("‹", Tone.card, "", 18)) { d.logPage = sheet-1 },
            Tap(id: "older", x: 206, y: 484, w: 38, h: 34, label: "지난 기록", on: sheet < pages-1, look: sticker("›", Tone.card, "", 18)) { d.logPage = sheet+1 },
        ]
    }

    func paintLog(_ ink: Ink) {
        let note = s.rank < 3 ? "시험은 일 \((s.rank+1)*3)회와 10잎이 필요해요" : "풀 뽑기 시험을 모두 통과했어요"
        ink.text("\(note) · 지금까지 \(s.jobs)회", 20, 100, 300, 20, 11, Tone.muted, .center)
        ink.box(16, 124, 308, 354, 14, Tone.card, Tone.line)
        for i in 0..<Self.lines { ink.box(28, 162+38*Double(i), 284, 1, 0, Color(hex: 0xf0e2c6)) }
        ink.box(40, 126, 1.5, 350, 0, Color(hex: 0xf7c3cb))
        for (i, line) in s.diary.dropFirst(sheet*Self.lines).prefix(Self.lines).enumerated() {
            let parts = d.desktop.display(line).components(separatedBy: "  ")
            let y = 126+38*Double(i)
            if parts.count > 1 { ink.text(parts[0], 50, y, 264, 15, 10, Tone.muted) }
            ink.text(parts.count > 1 ? parts.dropFirst().joined(separator: "  ") : parts[0], 50, y+14, 264, 20, 13)
        }
        ink.text("\(sheet+1) / \(pages)", 134, 482, 72, 34, 13, Tone.muted, .center)
    }
}

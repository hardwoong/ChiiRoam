import CoreGraphics
import Foundation
import ImageIO
func equal<T: Equatable>(_ lhs: T, _ rhs: T, line: UInt = #line) {
    precondition(lhs == rhs, "Mismatch at line \(line)")
}
@main struct MeadowChecks {
    static func main() throws {
        let initial = Roster.resolve(nil, available: Roster.ids)
        equal(initial, ["chiikawa", "hachiware", "usagi"])
        let picks = Roster.choose(initial, index: 0, key: "rakko")
        equal(Roster.resolve(picks, available: Roster.ids), ["rakko", "hachiware", "usagi"])
        equal(Roster.choose(picks, index: 0, key: "usagi"), ["usagi", "hachiware", "rakko"])
        equal(Roster.resolve(nil, available: ["rakko"]), ["rakko", "", ""])
        try testWork(); testTracking(); testCare(); try testSearch(); testWander(); testHunt(); testCloset(); try testPack()
        equal(Updates.compare("0.9.0", "v0.10.0"), "새 버전 v0.10.0이 있어요.")
        equal(Updates.compare("1.0.0", "v1.0.0"), "최신 버전이에요.")
        equal(Updates.compare("2.0.0", "v1.9.0"), "설치된 버전이 더 최신이에요.")
        for tag in ["v1", "v1.2.0-rc1", "0.4.0", "v1.2.03", "v1.2.-1"] {
            equal(Updates.compare("0.1.0", tag), Updates.unavailable)
        }
        if CommandLine.arguments.count == 2 {
            let file = URL(fileURLWithPath: CommandLine.arguments[1])
            var m = try JSONDecoder().decode(Meadow.self, from: Data(contentsOf: file))
            equal(m.characters, ["rakko", "hachiware", "usagi"])
            equal(m.coins, 31)
            let legacy = m.found == nil
            m.migrate()
            equal(m.met, ["chiikawa", "rakko", "hachiware"] + (legacy ? ["usagi"] : []))
            equal(m.belly, 60)
            equal(m.outfits, legacy ? ["", "", ""] : ["", "cape", ""])
            equal(m.owned, legacy ? [] : ["sprout", "cape"])
            equal(m.pets[1].love, m.care == nil ? 0 : 11)
            m.feed()
            m.tend(0, .pat)
            m.tend(0, .nap)
            try JSONEncoder().encode(m).write(to: file)
        }
        print("Meadow checks passed")
    }
    static func testPack() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent("ChiiRoam-test-\(UUID().uuidString)")
        defer { try? files.removeItem(at: root) }
        let source = root.appendingPathComponent("chiikawa-dots-pets-all")
        func sheet(_ key: String, height: Int = 2288) throws {
            let folder = source.appendingPathComponent(key)
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            let ctx = CGContext(data: nil, width: 1536, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            let url = folder.appendingPathComponent("spritesheet.png")
            let out = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
            CGImageDestinationAddImage(out, ctx.makeImage()!, nil)
            precondition(CGImageDestinationFinalize(out))
        }
        try sheet("usagi"); try sheet("chiikawa"); try sheet("stranger"); try sheet("rakko", height: 1872)
        func zip(_ name: String, _ folder: URL) throws -> URL {
            let url = root.appendingPathComponent(name)
            let task = Process()
            task.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            task.arguments = ["-c", "-k", "--keepParent", folder.path, url.path]
            try task.run()
            task.waitUntilExit()
            equal(task.terminationStatus, 0)
            return url
        }
        let archive = try zip("pack.zip", source)
        for (i, input) in [archive, source, source.appendingPathComponent("usagi")].enumerated() {
            let skins = root.appendingPathComponent("Sprites\(i)")
            let expected = i == 2 ? ["usagi"] : ["chiikawa", "usagi"]
            equal(try Pack.install(from: input, into: skins), expected)
            equal(try Pack.install(from: input, into: skins), expected)
            equal(try files.contentsOfDirectory(atPath: skins.path).sorted(), expected)
            precondition(Pack.valid(skins.appendingPathComponent("usagi/spritesheet.png")))
        }
        let empty = root.appendingPathComponent("empty")
        try files.createDirectory(at: empty, withIntermediateDirectories: true)
        try Data("hi".utf8).write(to: empty.appendingPathComponent("readme.txt"))
        let broken = root.appendingPathComponent("broken.zip")
        try Data("not a zip".utf8).write(to: broken)
        let none = root.appendingPathComponent("none")
        for input in [empty, try zip("empty.zip", empty), broken, root.appendingPathComponent("missing.zip")] {
            do {
                _ = try Pack.install(from: input, into: none)
                preconditionFailure("Accepted \(input.lastPathComponent)")
            } catch is Pack.Failure {}
        }
        precondition(!files.fileExists(atPath: none.path))
    }
    static func testSearch() throws {
        var m = Meadow()
        equal(m.met, ["chiikawa"])
        m.advance(seconds: 600)
        equal(m.steps, 2)
        m.fullness = 0
        m.advance(seconds: 600)
        equal(m.steps, 3)
        (m.footprints, m.coins) = (13, 30)
        equal(m.welcome(Roster.ids), nil)
        m.care = [Care(love: 10), Care(), Care()]
        equal(m.welcome(Roster.ids), "hachiware")
        equal([m.friends, m.steps, m.coins], [2, 1, 5])
        equal(m.quest, Quest(found: 2))
        (m.footprints, m.coins) = (999, 999)
        m.care = Array(repeating: Care(love: 100), count: 3)
        for _ in 0..<20 { m.footprints = 999; m.coins = 999; m.welcome(Roster.ids) }
        equal(m.met, Roster.ids)
        equal(m.friends, 3)
        equal(m.target(Roster.ids), nil)
        var plain = Meadow()
        plain.care = Array(repeating: Care(love: 100), count: 3)
        for _ in 0..<5 { plain.footprints = 999; plain.coins = 999; plain.welcome([]) }
        equal(plain.met.count, 3)
        var old = Meadow()
        (old.friends, old.characters) = (3, ["momonga", "rakko", "usagi"])
        old.migrate()
        equal(old.met, ["chiikawa", "momonga", "rakko", "usagi"])
        equal(old.friends, 3)
        old = Meadow()
        old.friends = 2
        old.migrate()
        equal(old.met, ["chiikawa", "hachiware"])
    }
    static func testCloset() {
        var m = Meadow()
        (m.found, m.friends, m.coins) = (["chiikawa", "hachiware"], 2, 109)
        precondition(!m.canDress("cape") && !m.dress(0, "cape") && !m.dress(2, "sprout") && !m.dress(-1, "sprout"))
        precondition(m.dress(0, "sprout") && m.dress(1, "acorn") == false)
        equal([m.coins, m.grass, m.prize], [79, 3, 6])
        m.coins = 280
        precondition(m.dress(1, "acorn") && m.dress(0, "cape"))
        // One piece each: the cape took the place of the pin, which waits in the closet.
        equal(m.outfits, ["cape", "acorn", ""])
        equal([m.coins, m.grass, m.prize], [0, 5, 12])
        precondition(m.dress(1, "cape"))
        equal(m.outfits, ["", "cape", ""])
        m.dress(1, "cape")
        equal(m.outfits, ["", "", ""])
        equal(m.goal, 600)
        m.dress(0, "cape"); m.dress(1, "acorn")
        // Work: 5 + 5 + 5 leaves, then a foe that falls 24 seconds early for 12.
        m.advance(seconds: 1800)
        equal([m.jobs, m.coins], [3, 15])
        equal(m.goal, 576)
        m.progress = 556
        equal(m.huntLeft, 20)
        m.advance(seconds: 19)
        equal(m.jobs, 3)
        m.advance(seconds: 2)
        equal([m.jobs, m.coins], [4, 27])
        precondition(abs(m.progress-1) < 1e-6 && m.huntLeft == nil)
        m.closet = ["cape", "crown"]
        m.wear = ["cape", "cape", "acorn"]
        m.migrate()
        equal(m.closet, ["cape"])
        equal(m.outfits, ["cape", "", ""])
        var f = Hunt(tick: 0, left: 20, friends: [(500, 90)], 1440, 900)!
        equal(f.health, 1)
        f.left = 7
        precondition(f.health == 0.5)
    }
    static func testHunt() {
        var m = Meadow()
        (m.jobs, m.progress) = (3, 554)
        precondition(m.huntLeft == nil)
        m.progress = 560
        equal(m.huntLeft, 40)
        m.jobs = 4
        precondition(m.huntLeft == nil)
        for (w, h) in [(1440.0, 900.0), (1440, 172), (300, 172)] {
            var pals = (0..<3).map { Walker($0, w, h) }
            for _ in 0..<900 { for i in 0..<3 { pals[i].step(w, h) } }
            let f = Hunt(tick: 5, left: 40, friends: pals.map { ($0.x, $0.y) }, w, h)!
            for _ in 0..<140 { for i in 0..<3 { pals[i].rush(f.x+f.posts[i]!.dx, f.y+f.posts[i]!.dy, w, h) } }
            precondition(!pals.contains { $0.moving })
            precondition(pals.contains { $0.x < f.x } && pals.contains { $0.x > f.x })
        }
        var f = Hunt(tick: 0, left: 45, friends: [(500, 90), nil, (700, 90)], 1440, 900)!
        precondition(f.posts[1] == nil && f.x == 600 && f.health == 1)
        f.left = 1
        precondition(f.health < 0.1 && f.phase(0, 500) == -1)
        f.start = 30
        // Two friends take turns 26 frames apart and nobody jumps across the screen between frames.
        precondition(f.loop == 70 && f.phase(0, 30) == 0 && f.phase(2, 30) == -1 && f.phase(2, 56) == 0 && f.phase(0, 104) == 4)
        var last = Hunt.pose(0, 0)
        for n in 1...400 {
            let p = Hunt.pose(Double(n)/10, 0)
            precondition(abs(p.travel-last.travel) < 0.05 && abs(p.lift-last.lift) < 12)
            last = p
        }
        precondition(Hunt.pose(15, 0).travel == 1 && last.travel == 0 && last.lift == 0)
        precondition(abs(Hunt.pose(12, 0).travel-0.312) < 1e-9 && abs(Hunt.pose(24.5, 0).lift-72.5) < 1e-9)
        precondition(Hunt(tick: 0, left: 45, friends: [nil], 1440, 900) == nil)
        equal(Hunt.order(9, slots: ["rakko"]).map(\.key), ["anoko", "dekatsuyo"])
        equal(Hunt.order(9, slots: ["anoko"]).map(\.key), ["dekatsuyo"])
    }
    static func testWander() {
        for (w, h) in [(1440.0, 900.0), (1440, 172), (300, 120)] {
            var pals = (0..<3).map { Walker($0, w, h) }
            var low = Double.infinity, high = 0.0, dozed = false
            for _ in 0..<20000 {
                for i in 0..<3 {
                    let old = pals[i]
                    pals[i].step(w, h, friends: pals.indices.filter { $0 != i }.map { (pals[$0].x, pals[$0].y) })
                    precondition((48...max(49, w-48)).contains(pals[i].x) && (8...max(9, h-116)).contains(pals[i].y))
                    precondition(hypot(pals[i].x-old.x, pals[i].y-old.y) <= Walker.speed+1e-6)
                    (low, high, dozed) = (min(low, pals[i].y), max(high, pals[i].y), dozed || pals[i].dozing)
                }
            }
            precondition(dozed && (h < 900 || (low < 100 && high > 650)))
        }
        for (dx, dy, row, gaze) in [(1.0, 0.0, 1, nil), (-1, 0.5, 2, nil), (0, 1, 0, 0), (0, -1, 0, 8),
                                    (0.4, 1, 0, 1), (-0.4, 1, 0, 15), (0.4, -1, 0, 7), (-0.4, -1, 0, 9)] as [(Double, Double, Int, Int?)] {
            let cell = Walker.cell(dx, dy)
            equal(cell.row, row)
            equal(cell.gaze, gaze)
        }
    }
    static func testCare() {
        var m = Meadow()
        precondition(!m.tend(1, .pat))
        m.found = ["chiikawa", "hachiware"]
        m.friends = 2
        precondition(m.tend(1, .wash))
        precondition(!m.tend(1, .wash))
        m.tend(1, .pat)
        m.tend(1, .pat)
        equal(m.pets[1].love, 3)
        equal(m.pets[0].love, 0)
        m.tend(1, .nap)
        precondition(!m.tend(1, .pat))
        precondition(!m.allSleeping)
        m.advance(seconds: 60)
        equal(m.pets[1].energy, 86)
        equal(m.pets[1].nap, 540)
        equal(m.pets[1].clean, 100)
        precondition(m.pets[0].energy < 80)
        m.tend(0, .nap)
        m.tracking = true
        m.riceTokens = 1_000_000
        m.advance(seconds: 10)
        m.feed()
        equal(m.eaten, 0)
        m.advance(seconds: 530)
        equal(m.eaten, 1)
        equal(m.pets[1].nap, 0)
        equal(m.pets[0].nap, 60)
        m.tend(0, .nap)
        equal(m.pets[0].nap, 0)
        m.tend(1, .pat)
        equal(m.pets[1].love, 4)
    }

    static func testWork() throws {
        var m = Meadow()
        m.advance(seconds: 2401)
        equal(m.coins, 12)
        equal(m.progress, 1)
        m.buy(.exam)
        equal(m.rank, 1)
        equal(m.coins, 2)
        m.advance(seconds: 600)
        equal(m.coins, 5)
        let restored = try JSONDecoder().decode(Meadow.self, from: JSONEncoder().encode(m))
        equal(restored.diary, m.diary)
        m.advance(seconds: 3600)
        equal(m.coins, 26)
        m.buy(.cottage)
        precondition(m.house)
    }

    static func testTracking() {
        var m = Meadow()
        func scan(_ day: String, _ value: Int64) -> TokenScanResult {
            TokenScanResult(dayKey: day, claudeToday: value, antigravityToday: 0, codexToday: 0,
                            geminiCliToday: 0, openCodeToday: 0, cursorToday: 0)
        }
        m.apply(scan("a", 100))
        precondition(m.totals.isEmpty)
        m.tracking = true
        m.apply(scan("a", 100000))
        m.apply(scan("a", 200000))
        m.apply(scan("a", 0))
        m.apply(scan("a", 200000))
        m.apply(scan("b", 500000))
        equal(m.progress, 0)
        equal(m.rice, 100000)
        m.apply(scan("b", 1400000))
        equal(m.belly, 80)
        equal(m.eaten, 1)
        m.apply(scan("b", 31400000))
        equal(m.belly, 100)
        equal(m.rice, 5000000)
        m.advance(seconds: 3600)
        equal(m.eaten, 3)
        equal(m.rice, 4000000)
    }
}

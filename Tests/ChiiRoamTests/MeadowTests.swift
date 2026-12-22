import Foundation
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
        try testWork(); testTracking(); testCare()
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
            equal(m.belly, 60)
            equal(m.pets[1].love, m.care == nil ? 0 : 11)
            m.feed()
            m.tend(0, .pat)
            m.tend(0, .nap)
            try JSONEncoder().encode(m).write(to: file)
        }
        print("Meadow checks passed")
    }
    static func testCare() {
        var m = Meadow()
        precondition(!m.tend(1, .pat))
        m.coins = 5
        m.buy(.invite)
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
        m.buy(.invite)
        equal(m.friends, 1)
        m.advance(seconds: 2401)
        equal(m.coins, 27)
        equal(m.progress, 1)
        m.buy(.invite); m.buy(.invite); m.buy(.invite)
        equal(m.friends, 3)
        m.buy(.exam)
        equal(m.rank, 1)
        equal(m.coins, 2)
        m.advance(seconds: 600)
        equal(m.coins, 8)
        let restored = try JSONDecoder().decode(Meadow.self, from: JSONEncoder().encode(m))
        equal(restored.diary, m.diary)
        m.advance(seconds: 2400)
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

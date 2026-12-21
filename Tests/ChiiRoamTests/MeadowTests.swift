import Foundation
func equal<T: Equatable>(_ lhs: T, _ rhs: T, line: UInt = #line) {
    precondition(lhs == rhs, "Mismatch at line \(line)")
}
@main struct MeadowChecks {
    static func main() throws {
        try testWork(); testTracking()
        if CommandLine.arguments.count == 2 {
            let file = URL(fileURLWithPath: CommandLine.arguments[1])
            var m = try JSONDecoder().decode(Meadow.self, from: Data(contentsOf: file))
            equal(m.coins, 31)
            equal(m.belly, 60)
            m.feed()
            try JSONEncoder().encode(m).write(to: file)
        }
        print("Meadow checks passed")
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

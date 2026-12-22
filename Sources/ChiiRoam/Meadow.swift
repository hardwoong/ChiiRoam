import Foundation

struct Care: Codable {
    var clean = 80.0
    var energy = 80.0
    var love = 0
    var nap = 0.0
    var cooldown = 0.0
    var sleeping: Bool { nap > 0 }
    var valid: Bool {
        [clean, energy].allSatisfy { (0...100).contains($0) } &&
        (0...100).contains(love) && (0...600).contains(nap) && (0...60).contains(cooldown)
    }
    func feeling(_ belly: Double) -> String {
        if sleeping { return "쿨쿨 · \(Int(ceil(nap)))초" }
        if belly < 30 { return "배고파요" }
        if energy < 30 { return "졸려요" }
        if clean < 40 { return "씻고 싶어요" }
        if cooldown > 0 { return "기분 좋아요" }
        return love >= 30 ? "행복해요" : "편안해요"
    }
    mutating func advance(_ dt: Double) {
        let rest = min(nap, dt)
        let awake = dt - rest
        nap -= rest
        cooldown = max(0, cooldown-dt)
        energy = max(0, min(100, energy + rest/10) - awake/180)
        clean = max(0, clean-awake/240)
    }
}

enum Roster {
    static let ids = ["chiikawa", "hachiware", "usagi", "rakko", "momonga", "shisa",
                      "kurimanju", "furuhonya", "anoko", "dekatsuyo", "siren"]
    static let names = ["치이카와", "하치와레", "우사기", "랏코", "모몽가", "시사",
                        "쿠리만주", "후루혼야", "아노코", "데카츠요", "세이렌"]

    static func resolve(_ saved: [String]?, available: [String]) -> [String] {
        var slots = ["", "", ""]
        let order = ids.filter { available.contains($0) }
        for (i, key) in (saved ?? []).prefix(3).enumerated() where order.contains(key) && !slots.contains(key) {
            slots[i] = key
        }
        for i in slots.indices where slots[i].isEmpty && order.contains(ids[i]) && !slots.contains(ids[i]) {
            slots[i] = ids[i]
        }
        for i in slots.indices where slots[i].isEmpty {
            slots[i] = order.first { !slots.contains($0) } ?? ""
        }
        return slots
    }

    static func choose(_ slots: [String], index: Int, key: String) -> [String] {
        var next = slots
        if let other = next.firstIndex(of: key) { next.swapAt(index, other) }
        else { next[index] = key }
        return next
    }
}

struct Meadow: Codable {
    var characters: [String]?

    var care: [Care]?
    var pets: [Care] { care ?? Array(repeating: Care(), count: 3) }
    var allSleeping: Bool { pets.prefix(friends).allSatisfy { $0.sleeping } }
    enum Action { case wash, pat, nap }

    @discardableResult
    mutating func tend(_ index: Int, _ action: Action) -> Bool {
        guard (0..<friends).contains(index) else { return false }
        var group = pets
        var c = group[index]
        let message: String
        switch action {
        case .wash where !c.sleeping && c.clean <= 99:
            c.clean = 100
            c.love = min(100, c.love + 2)
            message = "거품 목욕을 했어요."
        case .pat where !c.sleeping:
            if c.cooldown == 0 {
                c.love = min(100, c.love + 1)
                c.cooldown = 60
            } else { return true }
            message = "쓰다듬어 주니 기뻐해요."
        case .nap:
            c.nap = c.sleeping ? 0 : 600
            message = c.sleeping ? "낮잠을 자러 갔어요." : "잠에서 깼어요."
        default: return false
        }
        group[index] = c
        care = group
        log("\(Self.names[index]) · \(message)")
        return true
    }

    // Optional fields let 0.1 saves load without resetting any progress.
    var fullness: Double?
    var riceTokens: Int64?
    var meals: Int?
    var belly: Double { fullness ?? 60 }
    var rice: Int64 { riceTokens ?? 0 }
    var eaten: Int { meals ?? 0 }
    var mood: String { belly < 30 ? "배고파요" : belly >= 80 ? "배불러요" : "산책 중" }

    mutating func feed(automatic: Bool = false) {
        guard !allSleeping, belly <= 99, !automatic || (rice >= 1_000_000 && belly <= 80) else { return }
        let fromRice = rice >= 1_000_000
        if fromRice { riceTokens = rice - 1_000_000 }
        fullness = min(100, belly + 20)
        meals = eaten + 1
        log(fromRice ? "함께 주먹밥을 나눠 먹었어요." : "손으로 먹여 준 간식을 먹었어요.")
    }

    var coins = 0
    var jobs = 0
    var rank = 0
    var friends = 1
    var house = false
    var progress = 0.0
    var tracking = false
    var day = ""
    var totals = [Int64]()
    var diary = ["새싹이와 첫 산책을 시작했어요."]
    static let names = ["새싹이", "밤톨이", "꽃송이"]

    mutating func log(_ message: String) {
        diary.insert(Date().formatted(date: .abbreviated, time: .shortened) + "  " + message, at: 0)
        diary = Array(diary.prefix(40))
    }

    mutating func advance(seconds: Double) {
        guard seconds > 0 else { return }
        let dt = min(seconds, 3600)
        var group = pets
        for i in 0..<friends {
            let asleep = group[i].sleeping
            group[i].advance(dt)
            if asleep && !group[i].sleeping { log(Self.names[i] + " · 낮잠을 마쳤어요.") }
        }
        care = group
        fullness = max(0, belly - dt/180)
        if tracking { feed(automatic: true) }
        progress += min(seconds, 3600)
        while progress >= 600 {
            progress -= 600
            jobs += 1
            let bounty = jobs % 4 == 0
            let reward = (bounty ? 12 : 5) + rank
            coins += reward
            log((bounty ? "숲 토벌을 마쳤어요" : "풀을 한 바구니 뽑았어요") + "  +\(reward)잎")
        }
    }

    mutating func apply(_ scan: TokenScanResult) {
        guard tracking else { return }
        let values = [scan.claudeToday, scan.antigravityToday, scan.codexToday,
                      scan.geminiCliToday, scan.openCodeToday, scan.cursorToday]
        defer { day = scan.dayKey }
        guard day == scan.dayKey, totals.count == values.count else {
            totals = values
            return
        }
        var delta: Int64 = 0
        for i in values.indices where values[i] > totals[i] {
            delta += min(6_000_000, values[i] - totals[i])
            totals[i] = values[i]
        }
        guard delta > 0 else { return }
        riceTokens = rice + delta
        feed(automatic: true)
        riceTokens = min(5_000_000, rice)
    }

    enum Purchase { case invite, exam, cottage }

    mutating func buy(_ item: Purchase) {
        switch item {
        case .invite where friends < 3 && coins >= 5 * friends:
            coins -= 5 * friends
            log("\(Self.names[friends])의 첫 방문!")
            friends += 1
        case .exam where rank < 3 && jobs >= (rank+1)*3 && coins >= 10:
            coins -= 10
            rank += 1
            log("풀 뽑기 \(4-rank)급 합격! 일할 때마다 보상 1잎 추가")
        case .cottage where coins >= 25 && !house:
            coins -= 25
            house = true
            log("작은 오두막을 지었어요.")
        default: return
        }
    }
}

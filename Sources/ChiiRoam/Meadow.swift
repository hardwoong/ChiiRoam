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
    // The running rows of these sheets show gliding, which looks wrong on the ground.
    static let gliders = ["momonga"]
    // Their standing pictures keep the tail on the right even when they look right.
    static let tailed = ["momonga", "siren", "anoko"]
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

/// What it takes to meet the next companion. Every step asks for more than the last.
struct Quest: Equatable {
    let steps, coins, love: Int
    init(found: Int) { (steps, coins, love) = (12*found, 25*found, 10*found) }
}

/// Dearer clothes earn more leaves at work and beat foes sooner.
struct Costume {
    let key, name: String
    let cost, grass, hunt: Int
    let haste: Double
    var perks: [String] { ["풀 +\(grass)잎"] + (hunt > 0 ? ["토벌 +\(hunt)잎", "\(Int(haste))초 빨리"] : []) }
}

struct Meadow: Codable {
    static let costumes = [Costume(key: "sprout", name: "새싹 머리핀", cost: 30, grass: 1, hunt: 0, haste: 0),
                           Costume(key: "acorn", name: "도토리 모자", cost: 80, grass: 1, hunt: 2, haste: 8),
                           Costume(key: "cape", name: "별밤 망토", cost: 200, grass: 2, hunt: 4, haste: 16)]
    var closet: [String]?
    var wear: [String]?
    var owned: [String] { closet ?? [] }
    /// Costume of each friend, empty when there is none.
    var outfits: [String] { wear ?? ["", "", ""] }
    private var worn: [Costume] { Self.costumes.filter { outfits.prefix(friends).contains($0.key) } }
    var grass: Int { 2 + rank + worn.reduce(0) { $0 + $1.grass } }
    var prize: Int { Self.prize + worn.reduce(0) { $0 + $1.hunt } }
    /// Seconds this job takes. Well dressed friends beat the foe sooner.
    var goal: Double { jobs % 4 == 3 ? 600 - worn.reduce(0) { $0 + $1.haste } : 600 }

    func canDress(_ key: String) -> Bool { owned.contains(key) || coins >= Self.costumes.first { $0.key == key }!.cost }
    /// Buy and put on, put on, or take off. There is one of each, so it moves between friends.
    @discardableResult
    mutating func dress(_ index: Int, _ key: String) -> Bool {
        guard (0..<friends).contains(index), canDress(key) else { return false }
        if !owned.contains(key), let costume = Self.costumes.first(where: { $0.key == key }) {
            coins -= costume.cost
            closet = owned + [key]
            log("\(Self.names[index]) · \(costume.name) 새로 장만!")
        }
        let off = outfits[index] == key
        var next = outfits.map { $0 == key ? "" : $0 }
        next[index] = off ? "" : key
        wear = next
        return true
    }

    static let themes = ["diary", "egg"]
    var characters: [String]?
    var found: [String]?
    var footprints: Int?
    var theme: String?
    var wide: Bool?
    var roamsWide: Bool { wide ?? true }
    static let prize = 6
    /// Seconds left in a forest hunt once the foe shows itself.
    var huntLeft: Double? { jobs % 4 == 3 && progress >= 600-Hunt.length ? max(0, goal-progress) : nil }

    var met: [String] { found ?? ["chiikawa"] }
    var steps: Int { footprints ?? 0 }
    var look: String { theme ?? Self.themes[0] }
    var quest: Quest { Quest(found: met.count) }
    var bond: Int { pets.prefix(friends).reduce(0) { $0 + $1.love } }
    /// Well kept friends spot one more footprint after every job.
    var tidy: Bool { belly >= 50 && pets.prefix(friends).allSatisfy { $0.clean >= 50 && $0.energy >= 30 } }

    /// Saves from before the search keep everyone who was already on the desktop.
    mutating func migrate() {
        var list = (found ?? ["chiikawa"] + (characters.map { Array($0.prefix(friends)) } ?? Array(Roster.ids.prefix(friends))))
        list = list.enumerated().filter { Roster.ids.contains($1) && list.firstIndex(of: $1) == $0 }.map(\.element)
        found = list.isEmpty ? ["chiikawa"] : list
        friends = min(3, met.count)
        footprints = max(0, steps)
        if !Self.themes.contains(look) { theme = nil }
        let known = Self.costumes.map(\.key), mine = owned, put = outfits
        closet = known.filter(mine.contains)
        wear = (0..<3).map { i in i < put.count && mine.contains(put[i]) && known.contains(put[i]) && put.firstIndex(of: put[i]) == i ? put[i] : "" }
    }

    /// Without a character pack only the three built-in spirits can appear.
    func target(_ available: [String]) -> String? {
        Roster.ids.first { !met.contains($0) && (available.contains($0) || (available.isEmpty && met.count < 3)) }
    }
    func ready(_ available: [String]) -> Bool {
        target(available) != nil && steps >= quest.steps && coins >= quest.coins && bond >= quest.love
    }
    @discardableResult
    mutating func welcome(_ available: [String]) -> String? {
        guard ready(available), let key = target(available) else { return nil }
        let name = available.isEmpty ? Self.names[friends] : Roster.names[Roster.ids.firstIndex(of: key)!]
        coins -= quest.coins
        footprints = steps - quest.steps
        found = met + [key]
        friends = min(3, met.count)
        log("발자국을 따라가 \(name)를 만났어요!")
        return key
    }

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
        while progress >= goal {
            progress -= goal
            jobs += 1
            let bounty = jobs % 4 == 0
            let reward = bounty ? prize : grass
            coins += reward
            footprints = steps + (bounty ? 2 : 1) + (tidy ? 1 : 0)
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

    enum Purchase { case exam, cottage }
    func canBuy(_ item: Purchase) -> Bool {
        item == .exam ? rank < 3 && jobs >= (rank+1)*3 && coins >= 10 : coins >= 25 && !house
    }

    mutating func buy(_ item: Purchase) {
        guard canBuy(item) else { return }
        switch item {
        case .exam:
            coins -= 10
            rank += 1
            log("풀 뽑기 \(4-rank)급 합격! 풀을 뽑을 때마다 1잎 추가")
        case .cottage:
            coins -= 25
            house = true
            log("작은 오두막을 지었어요.")
        }
    }
}

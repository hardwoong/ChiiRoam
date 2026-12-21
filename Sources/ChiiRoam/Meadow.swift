import Foundation

struct Meadow: Codable {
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
        var delta = 0.0
        for i in values.indices where values[i] > totals[i] {
            delta += Double(values[i]) - Double(totals[i])
            totals[i] = values[i]
        }
        advance(seconds: delta / 100_000)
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

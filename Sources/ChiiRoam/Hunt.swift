import Foundation

/// The last 45 seconds of a forest hunt, played out on the desktop. Foes come from the user's own pack;
/// without one an original grumpy bush steps in.
struct Hunt {
    static let length = 45.0
    struct Foe { let key, name, cry: String; let top: Double }
    static let foes = [Foe(key: "dekatsuyo", name: "데카츠요", cry: "데카츠요가 나타났다!", top: 168),
                       Foe(key: "anoko", name: "아노코", cry: "아노코가 나타났다!", top: 134)]
    static let bush = Foe(key: "", name: "심술덤불", cry: "심술덤불이 나타났다!", top: 145)
    /// Foes take turns, but nobody fights a friend who is out on the desktop.
    static func order(_ turn: Int, slots: [String]) -> [Foe] {
        let shift = turn % foes.count
        return (foes[shift...] + foes[..<shift]).filter { !slots.contains($0.key) }
    }
    /// Home and point of contact, seen from the foe's feet with y up, and whose turn comes when.
    typealias Post = (dx: Double, dy: Double, hx: Double, hy: Double, turn: Int)
    let x, y: Double
    /// The side a beaten foe runs off to.
    let exit: Double
    let born: Int
    /// Where each friend stands around the foe. Sleeping friends stay in bed.
    let posts: [Post?]
    /// Frame on which everyone was in place and the first leap began.
    var start: Double?
    var left: Double
    private let span: Double
    var won: Int?

    init?(tick: Int, left seconds: Double, friends: [(x: Double, y: Double)?], _ w: Double, _ h: Double) {
        let awake = friends.indices.filter { friends[$0] != nil }.sorted { friends[$0]!.x < friends[$1]!.x }
        guard !awake.isEmpty else { return nil }
        let n = Double(awake.count)
        x = w < 520 ? w/2 : min(max(awake.reduce(0) { $0 + friends[$1]!.x }/n, 240), w-240)
        exit = x < w/2 ? 1 : -1
        y = min(max(awake.reduce(0) { $0 + friends[$1]!.y }/n, 58), max(58, h-205))
        let left: Post = (-188, -4, -73, 0, 0), right: Post = (188, -4, 73, 0, 1), front: Post = (-110, -46, -42, -20, 2)
        let ring = awake.count == 3 ? [left, front, right] : [left, right]
        var spots = [Post?](repeating: nil, count: friends.count)
        for (n, i) in awake.enumerated() { spots[i] = ring[n] }
        (posts, born) = (spots, tick)
        (self.left, span) = (seconds, min(37, max(1, seconds-8)))
    }

    /// Full until the fight is on, empty just before the job ends.
    var health: Double { min(1, max(0.04, (left-1)/span)) }

    // The fight runs on a clock of 30 frames a second, counted from the foe's arrival.
    var loop: Double { max(56, Double(posts.filter { $0 != nil }.count)*26+18) }
    /// Frames into this friend's own leap, or -1 while waiting for the first one.
    func phase(_ i: Int, _ clock: Double) -> Double {
        guard let start, i < posts.count, let post = posts[i] else { return -1 }
        let since = clock-start-Double(post.turn)*26
        return since < 0 ? -1 : since.truncatingRemainder(dividingBy: loop)
    }

    enum Face { case glare, dash, hurt, daze }
    /// travel runs from home (0) to contact (1). turn is in degrees towards the foe.
    struct Pose { var travel = 0.0, back = 0.0, lift = 0.0, turn = 0.0, sx = 1.0, sy = 1.0, face = Face.glare }
    static let contact = 14.0, landed = 38.0
    static func easeOut(_ t: Double) -> Double { 1-pow(1-t, 3) }

    /// Crouch, leap, hold for a beat on contact, tumble back, land.
    static func pose(_ u: Double, _ clock: Double) -> Pose {
        var p = Pose(sy: 1+sin(clock*0.35)*0.015)
        switch u {
        case 0..<9:
            let t = easeOut(min(1, u/8))
            (p.back, p.turn, p.sx, p.sy) = (18*t, -7*t, 1+0.15*t, 1-0.2*t)
        case 9..<14:
            let k = (u-9)/5
            p.travel = 0.75*k*k*k+0.25*k
            (p.back, p.lift, p.turn, p.sx, p.sy, p.face) = (18*(1-p.travel), 34*sin(Double.pi*min(1, k*0.8+0.1)), 17, 1.14, 0.92, .dash)
        case 14..<18:
            (p.travel, p.lift, p.turn, p.sx, p.sy, p.face) = (1, 21, 10, 0.8, 1.12, .dash)
        case 18..<31:
            let t = (u-18)/13
            (p.travel, p.lift, p.turn, p.face) = (1-easeOut(t), 21*(1-t)+62*sin(Double.pi*t), 10-370*easeOut(t), .hurt)
        case 31..<landed:
            let t = (u-31)/7, b = exp(-3*t)*cos(7*t)
            (p.sx, p.sy, p.face) = (1+0.2*b, 1-0.24*b, u < 35 ? .daze : .glare)
        default: break
        }
        return p
    }
}

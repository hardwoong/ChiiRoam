import Foundation

/// Wanders over the whole area: pick a spot, walk there, rest, sometimes visit a friend.
/// x is the middle of the feet and y is their height above the lower edge. One step is 0.1 s.
struct Walker {
    static let speed = 6.0
    private(set) var x = 0.0, y = 0.0, dx = 0.0, dy = 0.0
    private(set) var rest = 0
    private(set) var dozing = false
    private var goal = (x: 0.0, y: 0.0)
    var moving: Bool { rest == 0 && (dx != 0 || dy != 0) }

    static func bounds(_ w: Double, _ h: Double) -> (x: ClosedRange<Double>, y: ClosedRange<Double>) {
        (48...max(49, w-48), 8...max(9, h-116))
    }

    init(_ index: Int, _ w: Double, _ h: Double) {
        let b = Self.bounds(w, h)
        x = b.x.lowerBound + (b.x.upperBound-b.x.lowerBound)*[0.25, 0.5, 0.75][index]
        y = b.y.lowerBound + min(60, b.y.upperBound-b.y.lowerBound)*[0.2, 0.6, 1][index]
        rest = 10 + index*12
    }

    mutating func step(_ w: Double, _ h: Double, friends: [(x: Double, y: Double)] = []) {
        let b = Self.bounds(w, h)
        x = min(max(x, b.x.lowerBound), b.x.upperBound)
        y = min(max(y, b.y.lowerBound), b.y.upperBound)
        if rest > 0 {
            rest -= 1
            if rest == 0 { dozing = false; choose(b, friends) }
            return
        }
        goal = (min(max(goal.x, b.x.lowerBound), b.x.upperBound), min(max(goal.y, b.y.lowerBound), b.y.upperBound))
        let left = hypot(goal.x-x, goal.y-y)
        guard left > Self.speed else {
            (x, y, dx, dy) = (goal.x, goal.y, 0, 0)
            dozing = Double.random(in: 0..<1) < 0.2
            rest = dozing ? .random(in: 70...140) : .random(in: 15...60)
            return
        }
        (dx, dy) = ((goal.x-x)/left, (goal.y-y)/left)
        x += dx*Self.speed
        y += dy*Self.speed
    }

    /// Run straight to a post, faster than a stroll.
    mutating func rush(_ gx: Double, _ gy: Double, _ w: Double, _ h: Double) {
        let b = Self.bounds(w, h)
        let to = (x: min(max(gx, b.x.lowerBound), b.x.upperBound), y: min(max(gy, b.y.lowerBound), b.y.upperBound))
        let left = hypot(to.x-x, to.y-y), dash = Self.speed*2.2
        dozing = false
        guard left > dash else {
            (x, y, dx, dy, rest) = (to.x, to.y, 0, 0, 12)
            return
        }
        (dx, dy, rest) = ((to.x-x)/left, (to.y-y)/left, 0)
        x += dx*dash
        y += dy*dash
    }

    private mutating func choose(_ b: (x: ClosedRange<Double>, y: ClosedRange<Double>), _ friends: [(x: Double, y: Double)]) {
        func fit(_ gx: Double, _ gy: Double) -> (x: Double, y: Double) {
            (min(max(gx, b.x.lowerBound), b.x.upperBound), min(max(gy, b.y.lowerBound), b.y.upperBound))
        }
        if let friend = friends.randomElement(), Double.random(in: 0..<1) < 0.25 {
            goal = fit(friend.x + (friend.x > x ? -95 : 95), friend.y + .random(in: -10...10))
            if hypot(goal.x-x, goal.y-y) > 60 { return }
        }
        // Spots are spread over the whole area. There is no walking art for straight up or down,
        // so gentle slopes are the usual choice.
        let gentle = Double.random(in: 0..<1) < 0.85
        for _ in 0..<30 {
            let gx = Double.random(in: b.x), gy = Double.random(in: b.y), far = hypot(gx-x, gy-y)
            guard far > 120, !gentle || abs(gy-y) <= abs(gx-x)*0.75 else { continue }
            let part = min(1, 700/far)
            goal = (x + (gx-x)*part, y + (gy-y)*part)
            if friends.allSatisfy({ hypot($0.x-goal.x, $0.y-goal.y) > 90 }) { return }
        }
        goal = fit(x < (b.x.lowerBound+b.x.upperBound)/2 ? b.x.upperBound : b.x.lowerBound, y)
    }

    /// Running rows cover left and right. Steeper paths hop with one of the 16 gaze cells, clockwise from up.
    static func cell(_ dx: Double, _ dy: Double) -> (row: Int, gaze: Int?) {
        if abs(dy) <= abs(dx)*1.2 { return (dx >= 0 ? 1 : 2, nil) }
        return (0, gaze(dx, dy))
    }
    static func gaze(_ dx: Double, _ dy: Double) -> Int { (Int((atan2(dx, dy)/(Double.pi/8)).rounded())+16) % 16 }
}

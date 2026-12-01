import CoreGraphics

struct Stroke {
    var start: CGPoint
    var end: CGPoint
    var firstTime: Double
    var time: Double

    var bounds: CGRect {
        CGRect(x: min(start.x, end.x), y: min(start.y, end.y),
               width: abs(start.x - end.x), height: abs(start.y - end.y))
    }
}

struct Trail {
    static let lifetime = 0.5
    static let lineWidth: CGFloat = 9
    static let dotRadius: CGFloat = 11
    static let haloRadius: CGFloat = 15
    // At most one slot per millisecond even on high polling-rate mice.
    private var slots = [Stroke](repeating: Stroke(start: .zero, end: .zero, firstTime: 0, time: 0), count: 512)
    private var head = 0
    private(set) var count = 0
    private(set) var point: CGPoint?

    mutating func reset(at point: CGPoint?) {
        self.point = point
        head = 0
        count = 0
    }

    mutating func move(to next: CGPoint, at time: Double) {
        guard next != point else { return }
        defer { point = next }
        guard let previous = point else { return }
        expire(at: time)
        if count > 0 {
            let last = (head + count - 1) % slots.count
            if time - slots[last].firstTime < 0.001 {
                slots[last].end = next
                slots[last].time = time
                return
            }
        }
        if count == slots.count {
            head = (head + 1) % slots.count
            count -= 1
        }
        slots[(head + count) % slots.count] = Stroke(start: previous, end: next, firstTime: time, time: time)
        count += 1
    }

    mutating func expire(at time: Double) {
        while count > 0, time - slots[head].time >= Self.lifetime {
            head = (head + 1) % slots.count
            count -= 1
        }
    }

    func forEach(_ body: (Stroke) -> Void) {
        for offset in 0..<count { body(slots[(head + offset) % slots.count]) }
    }

    func bounds(in screen: CGRect, includesDot: Bool) -> CGRect {
        let strokePadding = Self.lineWidth / 2 + 1
        var bounds = CGRect.null
        forEach {
            let rect = $0.bounds.insetBy(dx: -strokePadding, dy: -strokePadding).intersection(screen)
            if !rect.isNull { bounds = bounds.union(rect) }
        }
        if includesDot, let point {
            let padding = Self.haloRadius + 1
            let dot = CGRect(origin: point, size: .zero).insetBy(dx: -padding, dy: -padding)
            bounds = bounds.union(dot.intersection(screen))
        }
        return bounds
    }
}

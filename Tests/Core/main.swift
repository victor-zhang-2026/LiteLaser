import AppKit
import QuartzCore

func check(_ condition: @autoclosure () -> Bool, _ label: String) {
    guard condition() else { fatalError(label) }
}
let both: CGEventFlags = [.maskShift, .maskAlternate]
for first in [CGEventFlags.maskAlternate, CGEventFlags.maskShift] {
    var chord = ModifierChord()
    let second = both.subtracting(first)
    check(!chord.consume(first), "first key")
    check(chord.consume(both), "both down")
    for _ in 0..<1000 { check(!chord.consume(both), "hold") }
    check(!chord.consume(second) && !chord.consume(both), "partial release")
    check(!chord.consume([]) && !chord.consume(second) && chord.consume(both), "re-arm")
    chord.synchronize(with: first)
    check(!chord.consume(both), "resume while held")
    check(!chord.consume([]) && chord.consume(both.union(.maskAlphaShift)), "caps lock")
}
print("PASS chord order, hold, partial release, resynchronization")
var trail = Trail()
trail.reset(at: .zero)
for i in 1...500_000 {
    trail.move(to: CGPoint(x: i, y: -i), at: Double(i)/8_000)
    check(trail.count <= Int(Trail.lifetime * 1000) + 2, "history bound at 8 kHz")
}
let count = trail.count
for _ in 0..<100 { trail.move(to: trail.point!, at: 62.5) }
check(trail.count == count, "stationary duplicates")
trail.expire(at: 63)
check(trail.count == 0 && trail.point == CGPoint(x: 500_000, y: -500_000), "stationary dot")
trail.reset(at: CGPoint(x: -10, y: 50))
trail.move(to: CGPoint(x: 12, y: 50), at: 100)
let left = CGRect(x: -100, y: -50, width: 100, height: 150)
let right = CGRect(x: 0, y: 0, width: 100, height: 100)
check(trail.bounds(in: left, includesDot: false).maxX == 0, "left clipping")
check(trail.bounds(in: right, includesDot: true).minX == 0, "right clipping")
print("PASS 500000 samples, expiry, stationary dot, negative-origin seam")
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let overlay = LaserOverlay()
overlay.show()
let panels = Set(overlay.panels.values.map(ObjectIdentifier.init))
check(!panels.isEmpty, "actual screen")
let panel = overlay.panels.values.first!
check(panel.ignoresMouseEvents && !panel.canBecomeKey && !panel.canBecomeMain, "nonactivating overlay")
let view = panel.contentView as! LaserView
let mid = CGPoint(x: panel.frame.midX, y: panel.frame.midY)
overlay.move(to: mid)
RunLoop.main.run(until: Date(timeIntervalSinceNow: Trail.lifetime + 0.1))
check(overlay.frameTimer == nil && overlay.trail.count == 0 && overlay.trail.point == mid, "render sleeps")
func redPixelCount() -> Int {
    let local = NSRect(x: mid.x - panel.frame.minX - 8, y: mid.y - panel.frame.minY - 8, width: 16, height: 16)
    let rep = view.bitmapImageRepForCachingDisplay(in: local)!
    view.cacheDisplay(in: local, to: rep)
    var total = 0
    for y in 0..<rep.pixelsHigh {
        for x in 0..<rep.pixelsWide {
            if let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), c.alphaComponent > 0.5 && c.redComponent > 0.8 && c.greenComponent < 0.3 {
                total += 1
            }
        }
    }
    return total
}
check(redPixelCount() > 10, "production draw produces opaque red dot")
let end = CGPoint(x: mid.x + 40, y: mid.y)
let strokePixel = NSRect(x: mid.x - panel.frame.minX + 19, y: mid.y - panel.frame.minY - 1, width: 2, height: 2)
func maximumTrailAlpha() -> CGFloat {
    let rep = view.bitmapImageRepForCachingDisplay(in: strokePixel)!
    view.cacheDisplay(in: strokePixel, to: rep)
    var alpha: CGFloat = 0
    for x in 0..<rep.pixelsWide {
        for y in 0..<rep.pixelsHigh {
            alpha = max(alpha, rep.colorAt(x: x, y: y)?.alphaComponent ?? 0)
        }
    }
    return alpha
}
overlay.move(to: end)
RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.035))
let early = maximumTrailAlpha()
RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.16))
let late = maximumTrailAlpha()
RunLoop.main.run(until: Date(timeIntervalSinceNow: Trail.lifetime - 0.1))
check(early > late && late > 0 && maximumTrailAlpha() == 0, "actual stroke alpha progression")
check(overlay.trail.point == end && overlay.frameTimer == nil, "still dot with no ongoing timer")
overlay.move(to: mid)
RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.035))
print("PASS sampled trail alpha", early, late, 0)
overlay.stop()
check(redPixelCount() == 0, "production draw clears red dot")
for _ in 0..<200 {
    autoreleasepool {
        overlay.show()
        overlay.move(to: mid)
        overlay.stop()
        check(!panel.isVisible && overlay.trail.point == nil && overlay.frameTimer == nil, "instant cleanup")
        check(Set(overlay.panels.values.map(ObjectIdentifier.init)) == panels, "reuse")
    }
}
overlay.shutdown()
check(overlay.panels.isEmpty, "release panels")
print("PASS red-dot raster, immediate clear, 200 panel reuse cycles, idle timer off, teardown")

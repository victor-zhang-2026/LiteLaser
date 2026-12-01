import AppKit
import QuartzCore

final class LaserPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

final class LaserView: NSView {
    weak var overlay: LaserOverlay?
    var screenFrame = CGRect.zero
    var showsDot = false
    private var previousDamage = CGRect.null

    func invalidate(_ next: CGRect) {
        let dirty = previousDamage.union(next)
        previousDamage = next
        guard !dirty.isNull else { return }
        setNeedsDisplay(dirty.offsetBy(dx: -screenFrame.minX, dy: -screenFrame.minY))
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(dirtyRect)
        guard let overlay else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: -screenFrame.minX, y: -screenFrame.minY)
        ctx.setLineWidth(Trail.lineWidth)
        ctx.setLineCap(.round)
        let now = CACurrentMediaTime()
        overlay.trail.forEach { segment in
            let remaining = max(0, min(1, 1 - (now - segment.time) / Trail.lifetime))
            ctx.setStrokeColor(red: 1, green: 0.06, blue: 0.045, alpha: 0.72 * remaining * remaining)
            ctx.move(to: segment.start)
            ctx.addLine(to: segment.end)
            ctx.strokePath()
        }
        if showsDot, let p = overlay.trail.point {
            let center = CGRect(origin: p, size: .zero)
            ctx.setFillColor(red: 1, green: 0.06, blue: 0.04, alpha: 0.18)
            ctx.fillEllipse(in: center.insetBy(dx: -Trail.haloRadius, dy: -Trail.haloRadius))
            ctx.setFillColor(red: 1, green: 0.075, blue: 0.055, alpha: 1)
            ctx.fillEllipse(in: center.insetBy(dx: -Trail.dotRadius, dy: -Trail.dotRadius))
        }
    }
}

final class LaserOverlay {
    private(set) var trail = Trail()
    private(set) var panels: [CGDirectDisplayID: LaserPanel] = [:]
    private(set) var isActive = false
    private(set) var frameTimer: Timer?
    private var mouseTap: ListenTap?
    private var primaryTop: CGFloat = 0

    @discardableResult
    func start() -> Bool {
        guard !isActive else { return true }
        mouseTap = ListenTap(types: [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged],
                             resynchronize: { [weak self] in self?.resetPosition() }) { [weak self] event in
            guard let self else { return }
            let p = event.location
            self.move(to: CGPoint(x: p.x, y: self.primaryTop - p.y))
        }
        guard mouseTap != nil else { return false }
        show()
        return true
    }

    func show() {
        isActive = true
        updateScreens()
    }

    func updateScreens() {
        let screens = NSScreen.screens
        primaryTop = screens.first?.frame.maxY ?? 0
        let displayKey = NSDeviceDescriptionKey("NSScreenNumber")
        let visible = screens.compactMap { screen -> (CGDirectDisplayID, NSScreen)? in
            guard let id = screen.deviceDescription[displayKey] as? NSNumber,
                  CGDisplayMirrorsDisplay(id.uint32Value) == kCGNullDirectDisplay else { return nil }
            return (id.uint32Value, screen)
        }
        let ids = Set(visible.map { $0.0 })
        for id in Array(panels.keys) where !ids.contains(id) {
            panels.removeValue(forKey: id)?.close()
        }
        guard isActive else { return }
        for (id, screen) in visible {
            let panel = panels[id] ?? makePanel(for: screen)
            panels[id] = panel
            panel.setFrame(screen.frame, display: false)
            let view = panel.contentView as! LaserView
            view.screenFrame = screen.frame
            view.needsDisplay = true
        }
        resetPosition()
        for panel in panels.values {
            panel.displayIfNeeded()
            panel.orderFrontRegardless()
        }
    }

    private func makePanel(for screen: NSScreen) -> LaserPanel {
        let panel = LaserPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered, defer: false, screen: screen)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .canJoinAllApplications, .fullScreenAuxiliary, .ignoresCycle]
        let view = LaserView()
        view.overlay = self
        panel.contentView = view
        return panel
    }

    func resetPosition() {
        guard isActive else { return }
        stopTimer()
        trail.reset(at: NSEvent.mouseLocation)
        refresh()
    }

    func move(to point: CGPoint) {
        guard isActive, point != trail.point else { return }
        trail.move(to: point, at: CACurrentMediaTime())
        if frameTimer == nil {
            let timer = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in self?.refresh() }
            frameTimer = timer
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    private func refresh() {
        trail.expire(at: CACurrentMediaTime())
        // Half-open screen rectangles give a shared boundary to exactly one display.
        let owner = trail.point.flatMap { p in
            panels.first { entry in
                let frame = entry.value.frame
                return p.x >= frame.minX && p.x < frame.maxX && p.y > frame.minY && p.y <= frame.maxY
            }?.key
        }
        for (id, panel) in panels {
            let view = panel.contentView as! LaserView
            view.showsDot = id == owner
            view.invalidate(trail.bounds(in: view.screenFrame, includesDot: view.showsDot))
        }
        if trail.count == 0 { stopTimer() }
    }

    private func stopTimer() {
        frameTimer?.invalidate()
        frameTimer = nil
    }

    func stop() {
        isActive = false
        mouseTap = nil
        stopTimer()
        trail.reset(at: nil)
        for panel in panels.values {
            panel.orderOut(nil)
            let view = panel.contentView as! LaserView
            view.showsDot = false
            view.invalidate(.null)
        }
    }

    func shutdown() {
        stop()
        for panel in panels.values { panel.close() }
        panels.removeAll()
    }
}

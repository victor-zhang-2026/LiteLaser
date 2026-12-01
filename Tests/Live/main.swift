import AppKit

// Run interactively in the console session. Posts test events only while our blank window is frontmost.
struct Failure: Error, CustomStringConvertible { let description: String }
func require(_ ok: Bool, _ description: String) throws {
    if !ok { throw Failure(description: description) }
}
final class Receiver: NSView {
    var clicks = 0, drags = 0, scrolls = 0
    override func mouseDown(with event: NSEvent) { clicks += 1 }
    override func mouseDragged(with event: NSEvent) { drags += 1 }
    override func scrollWheel(with event: NSEvent) { scrolls += 1 }
}
@MainActor
final class Harness: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    let receiver = Receiver()
    var previous: NSRunningApplication?
    var pid: pid_t = 0
    var toggled = false
    var receivedModifierEvents = 0
    var modifierMonitor: Any?
    var failed = false
    let source = CGEventSource(stateID: .privateState)
    func wait(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1e9)) }
    func applicationDidFinishLaunching(_ note: Notification) {
        window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 520, height: 300),
                          styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.title = "LiteLaser · 本机全屏与穿透验证"
        window.collectionBehavior = [.fullScreenPrimary]
        window.contentView = receiver
        window.center()
        modifierMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.receivedModifierEvents += 1
            return event
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        Task { @MainActor in
            await wait(0.7)
            do { try await exercise() }
            catch { failed = true; print("INCOMPLETE", error) }
            if toggled && NSApp.isActive { try? await pair() }
            if window.styleMask.contains(.fullScreen) { window.toggleFullScreen(nil); await wait(0.9) }
            if let modifierMonitor { NSEvent.removeMonitor(modifierMonitor) }
            window.orderOut(nil)
            previous?.activate(options: [])
            exit(failed ? 1 : 0)
        }
    }

    func masks() -> [UInt64] {
        var taps = [CGEventTapInformation](repeating: .init(), count: 256)
        var count: UInt32 = 0
        guard CGGetEventTapList(256, &taps, &count) == .success else { return [] }
        return taps.prefix(Int(count)).filter { $0.tappingProcess == pid && $0.enabled }.map(\.eventsOfInterest)
    }

    func overlayOnTop() -> Bool {
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, 0) as? [[String: Any]] ?? []
        let overlay = windows.firstIndex {
            ($0[kCGWindowOwnerPID as String] as? Int32) == pid && ($0[kCGWindowLayer as String] as? Int) == NSWindow.Level.screenSaver.rawValue
        }
        let fixture = windows.firstIndex { ($0[kCGWindowNumber as String] as? Int) == window.windowNumber }
        if let overlay, let fixture { return overlay < fixture }
        return false
    }

    func flags(_ code: CGKeyCode, _ flags: CGEventFlags) throws {
        try require(NSApp.isActive && window.isKeyWindow, "fixture lost focus: active=\(NSApp.isActive) key=\(window.isKeyWindow) foreground=\(NSWorkspace.shared.frontmostApplication?.localizedName ?? "?")")
        let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: !flags.isEmpty)!
        e.type = .flagsChanged
        e.flags = flags
        e.post(tap: .cghidEventTap)
    }

    func pair() async throws {
        try flags(56, .maskShift)
        try flags(58, [.maskShift, .maskAlternate])
        try flags(56, .maskAlternate)
        try flags(58, [])
        await wait(0.12)
        toggled = masks().count > 1
    }

    func exercise() async throws {
        try require(CGPreflightPostEventAccess(), "test host lacks permission to post events")
        guard let laser = NSRunningApplication.runningApplications(withBundleIdentifier: "com.victor.litelaser").first else {
            throw Failure(description: "installed app missing")
        }
        pid = laser.processIdentifier
        let keyboardMask: UInt64 = 1 << CGEventType.flagsChanged.rawValue
        try require(masks() == [keyboardMask], "app must be authorized and idle")
        try require(CGEventSource.flagsState(.combinedSessionState).intersection([.maskShift,.maskAlternate,.maskCommand,.maskControl]).isEmpty, "modifier already held")
        let both: CGEventFlags = [.maskAlternate, .maskShift]
        try flags(58, .maskAlternate)
        try flags(56, both)
        await wait(0.2)
        toggled = masks().count > 1
        try require(toggled && overlayOnTop(), "global transition in other foreground app")
        for _ in 0..<8 { try flags(56, both) }
        try flags(56, .maskAlternate)
        try flags(56, both)
        try flags(58, .maskShift)
        try flags(56, [])
        await wait(0.08)
        try require(masks().count == 2 && overlayOnTop(), "hold/release latch")
        let rect = window.convertToScreen(receiver.bounds)
        let start = CGPoint(x: rect.midX, y: NSScreen.screens[0].frame.maxY - rect.midY)
        let original = CGEvent(source: nil)?.location
        defer { if let original, NSApp.isActive { CGWarpMouseCursorPosition(original) } }
        for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseDragged, .leftMouseUp] {
            try require(NSApp.isActive && window.isKeyWindow, "fixture lost focus during mouse test")
            let p = type == .leftMouseDragged || type == .leftMouseUp ? CGPoint(x: start.x + 4, y: start.y + 2) : start
            let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: p, mouseButton: .left)!
            event.post(tap: .cghidEventTap)
            await wait(0.04)
        }
        let scroll = CGEvent(scrollWheelEvent2Source: source, units: .line, wheelCount: 1, wheel1: 1, wheel2: 0, wheel3: 0)!
        scroll.location = start
        scroll.post(tap: .cghidEventTap)
        await wait(0.1)
        try require(receiver.clicks > 0 && receiver.drags > 0 && receiver.scrolls > 0, "underlying click, drag, scroll")
        try require(NSApp.isActive && window.isKeyWindow, "pass-through focus")
        try require(receivedModifierEvents > 0, "original modifier events reach foreground app")
        print("PASS installed app: global flags, latch, focus and click/drag/scroll")
        window.toggleFullScreen(nil)
        await wait(1.4)
        try require(window.styleMask.contains(.fullScreen) && window.isKeyWindow && overlayOnTop(), "overlay above native full-screen Space")
        try await pair()
        try require(!overlayOnTop() && masks() == [keyboardMask], "full-screen off removes overlay and mouse tap")
        try await pair()
        try require(overlayOnTop() && window.isKeyWindow, "enable in full-screen")
        try await pair()
        try require(!overlayOnTop() && masks() == [keyboardMask], "second off")
        print("PASS native full-screen: active Space transition, enable/disable, z-order and mouse tap cleanup")
        if CommandLine.arguments.contains("--stress") {
            for cycle in 1...60 {
                try await pair()
                try require(toggled, "stress enable at cycle \(cycle)")
                try await pair()
                try require(masks() == [keyboardMask], "stress cleanup at cycle \(cycle)")
                if cycle.isMultiple(of: 20) {
                    let ps = Process()
                    ps.executableURL = URL(fileURLWithPath: "/bin/ps")
                    ps.arguments = ["-o", "rss=,pcpu=", "-p", String(pid)]
                    try ps.run()
                    ps.waitUntilExit()
                    print("cycle", cycle, "(RSS KiB / CPU percent above)")
                }
            }
            print("PASS 60 live cycles, one active keyboard tap after each close")
        }
    }
}

let app = NSApplication.shared
let harness = Harness()
harness.previous = NSWorkspace.shared.frontmostApplication
app.setActivationPolicy(.regular)
app.delegate = harness
app.run()

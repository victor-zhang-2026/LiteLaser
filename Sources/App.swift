import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let overlay = LaserOverlay()
    private var chord = ModifierChord()
    private var keyboard: ListenTap?
    private var permissionRetry: Timer?
    private var status: NSStatusItem!
    private var guidance: NSAlert?

    func applicationDidFinishLaunching(_ notification: Notification) {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = Logo.menuIcon()
        status.button?.toolTip = "LiteLaser · ⌥⇧"
        let menu = NSMenu()
        let quit = menu.addItem(withTitle: "Quit LiteLaser", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        quit.target = NSApp
        status.menu = menu
        NotificationCenter.default.addObserver(self, selector: #selector(displayChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(spaceChanged),
            name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(resume), name: name, object: nil)
        }
        if !connectKeyboard() {
            waitForPermission()
            showGuidance()
        }
    }

    @objc private func displayChanged() { overlay.updateScreens() }
    @objc private func spaceChanged() { overlay.resetPosition() }
    @objc private func resume() {
        synchronize()
        overlay.updateScreens()
        if !connectKeyboard() { waitForPermission() }
    }

    private func synchronize() {
        chord.synchronize(with: CGEventSource.flagsState(.combinedSessionState))
    }

    @discardableResult
    private func connectKeyboard() -> Bool {
        guard CGPreflightListenEventAccess() else { return false }
        if keyboard == nil {
            synchronize()
            keyboard = ListenTap(types: [.flagsChanged], resynchronize: { [weak self] in self?.synchronize() }) {
                [weak self] event in
                guard let self, self.chord.consume(event.flags) else { return }
                if self.overlay.isActive {
                    self.overlay.stop()
                } else if !self.overlay.start() {
                    self.showGuidance()
                }
            }
        }
        guard keyboard != nil else { return false }
        permissionRetry?.invalidate()
        permissionRetry = nil
        guidance?.window.orderOut(nil)
        guidance = nil
        return true
    }

    private func waitForPermission() {
        guard permissionRetry == nil else { return }
        let retry = Timer(timeInterval: 3, repeats: true) { [weak self] _ in self?.connectKeyboard() }
        retry.tolerance = 0.6
        permissionRetry = retry
        RunLoop.main.add(retry, forMode: .common)
    }

    private func showGuidance() {
        guard guidance == nil else { return }
        let alert = NSAlert()
        if CGPreflightListenEventAccess() {
            alert.messageText = "暂时无法连接系统输入事件"
            alert.informativeText = "请重新打开 LiteLaser 后使用 ⌥⇧。"
        } else {
            alert.messageText = "允许 LiteLaser 识别 ⌥⇧"
            alert.informativeText = "在「系统设置 → 隐私与安全性 → 输入监控」中开启 LiteLaser。它仅读取修饰键状态，激光开启时跟踪指针位置。若系统提示，请退出并重新打开。"
            let open = alert.addButton(withTitle: "打开输入监控")
            open.target = self
            open.action = #selector(openPrivacy)
        }
        let close = alert.addButton(withTitle: "关闭")
        close.target = self
        close.action = #selector(closeGuidance)
        guidance = alert
        alert.layout()
        alert.window.center()
        alert.window.orderFrontRegardless()
    }

    @objc private func openPrivacy() {
        closeGuidance()
        if !CGRequestListenEventAccess(),
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
        connectKeyboard()
    }

    @objc private func closeGuidance() {
        guidance?.window.orderOut(nil)
        guidance = nil
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionRetry?.invalidate()
        permissionRetry = nil
        keyboard = nil
        closeGuidance()
        overlay.shutdown()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NSStatusBar.system.removeStatusItem(status)
    }
}

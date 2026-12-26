import Cocoa
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    static let themes = ["system", "light", "dark"]
    let model = BadgeModel()
    var statusItem: NSStatusItem!
    var capsule: FloatingPanel!
    var details: FloatingPanel!
    var detailHost: DetailHost!
    var holdDetails = false
    var detailsFromMenu = false
    var hideWork: DispatchWorkItem?
    var lastThemeChange = Date.distantPast
    var timer: Timer?
    var tick: Timer?
    var eventMonitor: Any?
    var localMonitor: Any?
    func applicationDidFinishLaunching(_ notification: Notification) {
        let others = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "local.henry.CodexBadge")
        if others.count > 1 {
            others.first(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier })?.activate()
            NSApp.terminate(nil); return
        }
        NSApp.setActivationPolicy(.accessory)
        let mainMenu = NSMenu()
        let applicationMenu = NSMenu()
        let applicationItem = NSMenuItem()
        applicationItem.submenu = applicationMenu
        let quitItem = NSMenuItem(title: "退出 Token额度", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self; applicationMenu.addItem(quitItem)
        mainMenu.addItem(applicationItem); NSApp.mainMenu = mainMenu
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.target = self; statusItem.button?.action = #selector(statusClicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem.button?.image = menuSymbol()
        statusItem.button?.imagePosition = .imageLeading
        statusItem.button?.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        capsule = makePanel(size: NSSize(width: 126, height: 42))
        let host = CapsuleHost(rootView: CapsuleView(model: model)); host.controller = self
        capsule.contentView = host
        details = makePanel(size: NSSize(width: 342, height: 390), followsActiveSpace: true)
        detailHost = DetailHost(rootView: DetailView(model: model, delegate: self)); detailHost.controller = self
        details.contentView = detailHost
        if let saved = UserDefaults.standard.string(forKey: "position") {
            capsule.setFrameOrigin(NSPointFromString(saved)); clampPosition()
        } else { resetPosition() }
        model.onUpdate = { [weak self] in self?.update() }
        if CommandLine.arguments.contains("--light") { model.theme = "light" }
        if CommandLine.arguments.contains("--dark") { model.theme = "dark" }
        update(); model.refresh()
        if CommandLine.arguments.contains("--show-details") {
            DispatchQueue.main.async { self.showDetails(fromMenu: false, hold: true) }
        }
        scheduleAutoRefresh()
        tick = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.model.now = Date()
            self.updateStatus()
            if self.model.followHost { self.updateVisibility() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(activeSpaceChanged), name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screenChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self else { return }
            if !self.details.frame.contains(NSEvent.mouseLocation) && !self.capsule.frame.contains(NSEvent.mouseLocation) { self.hideDetails() }
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { self?.hideDetails(); return nil }; return event
        }
    }
    func scheduleAutoRefresh() {
        timer?.invalidate()
        let refreshTimer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in
            self?.model.refresh()
        }
        refreshTimer.fireDate = Date().addingTimeInterval(60)
        timer = refreshTimer
        // 菜单打开或拖动时也按计划同步。
        RunLoop.main.add(refreshTimer, forMode: .common)
    }
    func makePanel(size: NSSize, followsActiveSpace: Bool = false) -> FloatingPanel {
        let panel = FloatingPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = true
        panel.hidesOnDeactivate = false; panel.isReleasedWhenClosed = false
        // 胶囊常驻各桌面；详情只在用户当前操作的桌面展开。
        panel.collectionBehavior = followsActiveSpace
            ? [.moveToActiveSpace, .fullScreenAuxiliary]
            : [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.level = .floating
        return panel
    }
    func menuSymbol() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            TokenGlyphGeometry.drawBadge(in: context, rect: rect.insetBy(dx: 0.5, dy: 0.5), color: NSColor.black.cgColor)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Token额度"
        return image
    }
    func update() {
        guard capsule != nil else { return }
        let theme = model.theme == "dark" ? NSAppearance(named: .darkAqua) : model.theme == "light" ? NSAppearance(named: .aqua) : nil
        capsule.appearance = theme; details.appearance = theme
        capsule.level = model.pinned ? .floating : .normal; details.level = model.pinned ? .floating : .normal
        updateVisibility()
        updateStatus()
        if details.isVisible { resizeDetails(); positionDetails() }
    }
    private func updateVisibility() {
        let visible = model.floating && (!model.followHost || NSWorkspace.shared.runningApplications.contains {
            $0.localizedName == "Codex" || $0.localizedName == "ChatGPT"
        })
        guard visible != capsule.isVisible else { return }
        if visible { capsule.orderFrontRegardless() }
        else {
            capsule.orderOut(nil)
            if !detailsFromMenu { hideDetails() }
        }
    }
    private func updateStatus() {
        let prefix = model.stale ? "◦ " : ""
        // 原生标题自动随菜单栏外观反白；用四分字空格给图标和数字保留适量间距。
        statusItem.button?.title = "\u{2005}" + prefix + (model.displayMain?.percent ?? "—%") + "\u{2005}"
        statusItem.button?.toolTip = "Token额度 · \(model.displayMain?.label ?? "Codex")剩余 · \(model.status)"
    }
    func resizeDetails() {
        let fitting = detailHost.fittingSize
        details.setContentSize(NSSize(width: 342, height: max(240, fitting.height)))
    }
    func positionDetails() {
        let anchor = detailsFromMenu ? statusAnchor() : capsule.frame
        let screen = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: anchor.midX, y: anchor.midY)) }) ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        var x = anchor.maxX - details.frame.width
        x = min(max(x, visible.minX + 8), visible.maxX - details.frame.width - 8)
        var y = anchor.minY - details.frame.height - 9
        if !detailsFromMenu && y < visible.minY + 8 { y = anchor.maxY + 9 }
        y = min(max(y, visible.minY + 8), visible.maxY - details.frame.height - 8)
        details.setFrameOrigin(NSPoint(x: x, y: y))
    }
    func statusAnchor() -> NSRect {
        guard let button = statusItem.button, let window = button.window else { return capsule.frame }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }
    var detailsVisibleOnCurrentSpace: Bool { details.isVisible && details.isOnActiveSpace }
    func showDetails(fromMenu: Bool, hold: Bool) {
        cancelHide(); detailsFromMenu = fromMenu; holdDetails = hold
        // isVisible 可能包含留在其他桌面的窗口，先收起再在当前桌面展开。
        if details.isVisible && !details.isOnActiveSpace { details.orderOut(nil) }
        resizeDetails(); positionDetails()
        if hold { details.makeKeyAndOrderFront(nil) }
        else { details.orderFrontRegardless() }
        if model.stale { model.refresh() }
    }
    func hoverCapsule() { if !holdDetails { showDetails(fromMenu: false, hold: false) } }
    func toggleDetailsFromCapsule() {
        if detailsVisibleOnCurrentSpace && holdDetails && !detailsFromMenu { hideDetails() }
        else { showDetails(fromMenu: false, hold: true) }
    }
    func hideDetails() { cancelHide(); holdDetails = false; details.orderOut(nil) }
    func cancelHide() { hideWork?.cancel(); hideWork = nil }
    func scheduleHide() {
        guard !holdDetails else { return }
        cancelHide()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.holdDetails else { return }
            let p = NSEvent.mouseLocation
            if !self.details.frame.insetBy(dx: -4, dy: -4).contains(p) && !self.capsule.frame.contains(p) { self.hideDetails() }
        }
        hideWork = work; DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }
    func resetPosition() {
        guard let visible = NSScreen.main?.visibleFrame else { return }
        capsule.setFrameOrigin(NSPoint(x: visible.maxX - 150, y: visible.maxY - 100)); savePosition()
    }
    func clampPosition() {
        let frame = capsule.frame
        let screen = NSScreen.screens.first(where: { $0.visibleFrame.intersects(frame) }) ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        capsule.setFrameOrigin(NSPoint(x: min(max(frame.minX, visible.minX + 6), visible.maxX - frame.width - 6),
                                      y: min(max(frame.minY, visible.minY + 6), visible.maxY - frame.height - 6)))
    }
    func savePosition() { clampPosition(); UserDefaults.standard.set(NSStringFromPoint(capsule.frame.origin), forKey: "position") }
    func cycleTheme() {
        guard Date().timeIntervalSince(lastThemeChange) > 0.4 else { return }
        lastThemeChange = Date()
        let themes = Self.themes
        model.theme = themes[((themes.firstIndex(of: model.theme) ?? 0) + 1) % themes.count]; model.save()
    }
    @objc func statusClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            statusItem.menu = contextMenu(); statusItem.button?.performClick(nil); statusItem.menu = nil
        } else if detailsVisibleOnCurrentSpace && detailsFromMenu { hideDetails() }
        else { showDetails(fromMenu: true, hold: true) }
    }
    @objc func activeSpaceChanged() {
        // 桌面切换后释放旧卡片的点击／悬停状态，下一次点击始终重新展开。
        hideDetails()
    }
    @objc func wake() { scheduleAutoRefresh(); model.refresh() }
    @objc func screenChanged() { clampPosition(); if details.isVisible { positionDetails() } }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { showDetails(fromMenu: true, hold: true); return true }
    func applicationWillTerminate(_ notification: Notification) { timer?.invalidate(); tick?.invalidate(); model.client.stop() }
}

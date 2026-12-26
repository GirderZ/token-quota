import Cocoa
import ServiceManagement

extension AppDelegate {
    private func loginStatusText(_ loginStatus: SMAppService.Status) -> String {
        switch loginStatus {
        case .enabled: return "已开启"
        case .notRegistered: return "已关闭"
        case .requiresApproval: return "待系统允许"
        case .notFound: return "当前不可用"
        @unknown default: return "状态未知"
        }
    }
    func contextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        func item(_ title: String, _ action: Selector, checked: Bool? = nil) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: ""); item.target = self
            if let checked { item.state = checked ? .on : .off }; menu.addItem(item)
        }
        item("刷新额度", #selector(refreshAction)); item("查看详情", #selector(detailAction))
        menu.addItem(.separator())
        item("显示悬浮胶囊", #selector(toggleFloating), checked: model.floating)
        item("窗口置顶", #selector(togglePinned), checked: model.pinned)
        item("仅在 Codex / ChatGPT 运行时显示", #selector(toggleFollow), checked: model.followHost)
        menu.addItem(.separator())
        for (index, name) in ["跟随系统", "浅色", "深色"].enumerated() {
            let choice = NSMenuItem(title: name, action: #selector(chooseTheme(_:)), keyEquivalent: "")
            choice.target = self
            choice.tag = index
            choice.state = model.theme == Self.themes[index] ? .on : .off
            menu.addItem(choice)
        }
        menu.addItem(.separator())
        item("恢复默认位置", #selector(resetAction))
        let status = SMAppService.mainApp.status
        item("登录时启动 · " + loginStatusText(status), #selector(toggleLogin), checked: status == .enabled)
        if status == .notFound { menu.items.last?.isEnabled = false }
        if status == .requiresApproval {
            item("前往系统设置允许…", #selector(openLoginSettings))
            item("取消登录启动申请", #selector(cancelLogin))
        }
        menu.addItem(.separator()); item("打开 Codex / ChatGPT", #selector(openHost))
        item("关于Token额度", #selector(showAbout)); item("退出Token额度", #selector(quit))
        return menu
    }
    @objc func toggleLogin() { setLoginEnabled(SMAppService.mainApp.status != .enabled) }
    @objc func openLoginSettings() { SMAppService.openSystemSettingsLoginItems() }
    @objc func cancelLogin() { setLoginEnabled(false) }
    private func setLoginEnabled(_ enabled: Bool) {
        let service = SMAppService.mainApp
        do {
            if enabled {
                if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems(); return }
                if service.status != .enabled { try service.register() }
                if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            } else if service.status == .enabled || service.status == .requiresApproval {
                try service.unregister()
            }
        } catch {
            let alert = NSAlert(); alert.messageText = "登录启动设置未完成"
            alert.informativeText = "请将应用保留在固定位置，再到系统设置 → 通用 → 登录项中检查「Token额度」。\n\n系统信息：" + error.localizedDescription
            alert.runModal()
        }
    }
    @objc func showAbout() {
        let alert = NSAlert(); alert.messageText = "Token额度 · Codex Badge for Mac"
        alert.informativeText = "\(appVersion) · 原生 macOS 版本\n\n灵感与协议参考：returnk/codex-usage-badge（MIT）\nhttps://github.com/returnk/codex-usage-badge\n\n通过本机 Codex CLI 只读获取额度，每 60 秒同步。\n不发送模型请求，不收集登录凭据。\n第三方工具，非 OpenAI 官方产品。"
        alert.runModal()
    }
    @objc func openHost() {
        let fm = FileManager.default
        if let path = ["/Applications/Codex.app", "/Applications/ChatGPT.app"].first(where: { fm.fileExists(atPath: $0) }) {
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: NSWorkspace.OpenConfiguration())
        }
    }
    @objc func refreshAction() { model.refresh() }
    @objc func detailAction() { showDetails(fromMenu: true, hold: true) }
    @objc func toggleFloating() { model.floating.toggle(); model.save() }
    @objc func togglePinned() { model.pinned.toggle(); model.save() }
    @objc func toggleFollow() { model.followHost.toggle(); model.save() }
    @objc func chooseTheme(_ sender: NSMenuItem) {
        model.theme = Self.themes[sender.tag]
        model.save()
    }
    @objc func resetAction() { resetPosition() }
    @objc func quit() { NSApp.terminate(nil) }
}

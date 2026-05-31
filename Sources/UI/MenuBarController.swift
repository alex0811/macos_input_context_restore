import AppKit
import OSLog

final class MenuBarController {
    private let statusItem: NSStatusItem
    private let coordinator: ContextRestoreCoordinator
    private let dashboardController: DashboardWindowController
    private let dashboardViewModel: DashboardViewModel
    private let logger = Logger(subsystem: "com.inputcontextrestore", category: "MenuBar")

    init(coordinator: ContextRestoreCoordinator) {
        self.coordinator = coordinator
        self.dashboardViewModel = DashboardViewModel()
        self.dashboardController = DashboardWindowController(viewModel: dashboardViewModel)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "Input Context Restore")
            button.imagePosition = .imageLeading
        }

        dashboardViewModel.bind(to: coordinator)
        updateStatusItemTitle()

        coordinator.onStateChanged = { [weak self] in
            self?.dashboardViewModel.refresh()
            self?.updateStatusItemTitle()
            self?.buildMenu()
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(inputSourceChanged),
            name: NSTextInputContext.keyboardSelectionDidChangeNotification,
            object: nil
        )

        buildMenu()
    }

    @objc private func inputSourceChanged() {
        updateStatusItemTitle()
        dashboardViewModel.refresh()
        buildMenu()
    }

    private func updateStatusItemTitle() {
        guard let button = statusItem.button else { return }
        guard let sourceID = InputSourceManager().currentInputSourceID() else {
            button.title = ""
            return
        }
        if sourceID.contains("SCIM") || sourceID.contains("TCIM") ||
           sourceID.contains("sogou") || sourceID.contains("baidu") ||
           sourceID.contains("QinggeMac") || sourceID.lowercased().contains("rime") ||
           sourceID.contains("wubi") || sourceID.contains("Wubi") {
            button.title = coordinator.isRIMEAsciiMode ? "A" : "中"
        } else {
            button.title = "A"
        }
    }

    private func buildMenu() {
        let menu = NSMenu()

        let dashTitle = dashboardController.isVisible ? "隐藏悬浮窗" : "显示悬浮窗"
        let dashItem = NSMenuItem(title: dashTitle, action: #selector(toggleDashboard), keyEquivalent: "d")
        dashItem.target = self
        menu.addItem(dashItem)

        menu.addItem(.separator())

        addToggle(menu, title: "启用自动恢复", on: coordinator.isEnabled) { [weak self] in
            self?.coordinator.isEnabled.toggle()
            self?.dashboardViewModel.refresh()
        }
        addToggle(menu, title: "启用默认规则", on: coordinator.isDefaultRuleEnabled) { [weak self] in
            self?.coordinator.isDefaultRuleEnabled.toggle()
            self?.dashboardViewModel.refresh()
        }

        menu.addItem(.separator())

        addInfo(menu, "当前上下文: \(coordinator.currentContextDescription)")
        addInfo(menu, "当前输入法: \(coordinator.currentInputSourceIDDescription)")

        if let last = coordinator.lastRestoreDescription {
            addInfo(menu, "最近恢复: \(last)")
        }

        menu.addItem(.separator())

        // Log submenu
        let logMenu = NSMenu()
        let recentLogs = EventLog.shared.entries.suffix(20).reversed()
        if recentLogs.isEmpty {
            let emptyItem = NSMenuItem(title: "暂无日志", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            logMenu.addItem(emptyItem)
        } else {
            for entry in recentLogs {
                let item = NSMenuItem(title: entry.summary, action: nil, keyEquivalent: "")
                item.isEnabled = false
                logMenu.addItem(item)
            }
            logMenu.addItem(.separator())
            let clearItem = NSMenuItem(title: "清除日志", action: #selector(clearLogs), keyEquivalent: "")
            clearItem.target = self
            logMenu.addItem(clearItem)
        }
        let logItem = NSMenuItem(title: "切换日志 (\(EventLog.shared.entries.count))", action: nil, keyEquivalent: "")
        logItem.submenu = logMenu
        menu.addItem(logItem)

        menu.addItem(.separator())

        let resetItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        resetItem.view = ActionMenuItemView(title: "重置当前上下文状态") { [weak self] in
            self?.coordinator.resetCurrentContextState()
            self?.dashboardViewModel.refresh()
        }
        menu.addItem(resetItem)

        if !ContextDetector().isAccessibilityGranted() {
            addInfo(menu, "⚠️ 授权后需重启应用生效")
            let settingsItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
            settingsItem.view = ActionMenuItemView(title: "打开系统设置") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                    NSWorkspace.shared.open(url)
                }
            }
            menu.addItem(settingsItem)
        }

        let quitItem = NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func addToggle(_ menu: NSMenu, title: String, on: Bool, handler: @escaping () -> Void) {
        let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        item.view = ToggleMenuItemView(title: title, isOn: on) { handler() }
        menu.addItem(item)
    }

    private func addInfo(_ menu: NSMenu, _ text: String) {
        let item = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        item.isEnabled = false
        menu.addItem(item)
    }

    @objc private func toggleDashboard() {
        dashboardController.toggle()
    }

    @objc private func quit() {
        coordinator.stop()
        NSApplication.shared.terminate(nil)
    }

    @objc private func clearLogs() {
        EventLog.shared.clear()
        buildMenu()
    }
}

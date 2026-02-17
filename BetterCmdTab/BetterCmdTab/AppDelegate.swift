import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem?
    private let keyboardHandler = KeyboardEventHandler()
    private let windowManager = WindowManager()
    private let switcherPanel = SwitcherPanel()
    private var permissionCheckTimer: Timer?
    private var launchAtLoginItem: NSMenuItem!
    private var showInMenuBarItem: NSMenuItem!
    private var eventTapStarted = false

    private static let showMenuBarIconKey = "showMenuBarIcon"

    private var shouldShowMenuBarIcon: Bool {
        get {
            if UserDefaults.standard.object(forKey: Self.showMenuBarIconKey) == nil {
                return true // default
            }
            return UserDefaults.standard.bool(forKey: Self.showMenuBarIconKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.showMenuBarIconKey)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Always show icon on launch
        showStatusItem()

        // Listen for re-open signal from second instance
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleShowRequest),
            name: NSNotification.Name("com.yuji.BetterCmdTab.showStatusItem"),
            object: nil
        )

        if PermissionHelper.checkAllPermissions() {
            startEventTap()
        } else {
            startPermissionPolling()
        }

        // Auto-hide after launch if user previously chose to hide
        if !shouldShowMenuBarIcon {
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) { [weak self] in
                guard let self = self, !self.shouldShowMenuBarIcon else { return }
                self.hideStatusItem()
            }
        }
    }

    @objc private func handleShowRequest() {
        DispatchQueue.main.async { [weak self] in
            self?.showStatusItem()
        }
    }

    // MARK: - Status Item

    private func showStatusItem() {
        guard statusItem == nil else { return }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "rectangle.on.rectangle", accessibilityDescription: "BetterCmdTab")
        }
        item.menu = buildMenu()
        statusItem = item
    }

    private func hideStatusItem() {
        if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(withTitle: "BetterCmdTab", action: nil, keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())

        // Status items (updated dynamically in menuWillOpen)
        let axItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        axItem.tag = 100
        menu.addItem(axItem)

        let inputItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        inputItem.tag = 101
        menu.addItem(inputItem)

        let tapItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        tapItem.tag = 102
        menu.addItem(tapItem)

        menu.addItem(NSMenuItem.separator())

        showInMenuBarItem = NSMenuItem(title: "Show in Menu Bar", action: #selector(toggleMenuBarIcon), keyEquivalent: "")
        showInMenuBarItem.target = self
        showInMenuBarItem.state = shouldShowMenuBarIcon ? .on : .off
        menu.addItem(showInMenuBarItem)

        launchAtLoginItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        launchAtLoginItem.target = self
        launchAtLoginItem.state = LaunchAgentHelper.isInstalled ? .on : .off
        menu.addItem(launchAtLoginItem)

        let permItem = NSMenuItem(title: "Open Permission Settings…", action: #selector(openPermissionSettings), keyEquivalent: "")
        permItem.target = self
        menu.addItem(permItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        return menu
    }

    // MARK: - Event Tap

    private func startEventTap() {
        keyboardHandler.delegate = self
        keyboardHandler.start()
        eventTapStarted = keyboardHandler.isRunning
        permissionCheckTimer?.invalidate()
        permissionCheckTimer = nil
    }

    // MARK: - Permission Polling

    private func startPermissionPolling() {
        permissionCheckTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            if PermissionHelper.isAccessibilityGranted && PermissionHelper.isInputMonitoringGranted {
                self?.startEventTap()
            }
        }
    }

    // MARK: - Actions

    @objc private func toggleMenuBarIcon() {
        if shouldShowMenuBarIcon {
            let alert = NSAlert()
            alert.messageText = "メニューバーアイコンを非表示にしますか？"
            alert.informativeText = "再表示するには、BetterCmdTab.app をもう一度起動してください。"
            alert.addButton(withTitle: "非表示にする")
            alert.addButton(withTitle: "キャンセル")
            alert.alertStyle = .informational

            let response = alert.runModal()
            guard response == .alertFirstButtonReturn else { return }

            shouldShowMenuBarIcon = false
            showInMenuBarItem.state = .off
            // Hide after a short delay so the menu closes cleanly
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                self?.hideStatusItem()
            }
        } else {
            shouldShowMenuBarIcon = true
            showInMenuBarItem.state = .on
        }
    }

    @objc private func openPermissionSettings() {
        if !PermissionHelper.isAccessibilityGranted {
            PermissionHelper.openAccessibilitySettings()
        } else {
            PermissionHelper.openInputMonitoringSettings()
        }
    }

    @objc private func toggleLaunchAtLogin() {
        if LaunchAgentHelper.isInstalled {
            LaunchAgentHelper.uninstall()
        } else {
            LaunchAgentHelper.install()
        }
        launchAtLoginItem.state = LaunchAgentHelper.isInstalled ? .on : .off
    }

    @objc private func quit() {
        keyboardHandler.stop()
        NSApp.terminate(nil)
    }
}

// MARK: - NSMenuDelegate

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        let axOK = PermissionHelper.isAccessibilityGranted
        let inputOK = PermissionHelper.isInputMonitoringGranted

        if let item = menu.item(withTag: 100) {
            item.title = "  Accessibility: \(axOK ? "✅" : "❌")"
        }
        if let item = menu.item(withTag: 101) {
            item.title = "  Input Monitoring: \(inputOK ? "✅" : "❌")"
        }
        if let item = menu.item(withTag: 102) {
            item.title = "  Event Tap: \(eventTapStarted ? "✅ Active" : "❌ Inactive")"
        }
    }
}

// MARK: - KeyboardEventHandlerDelegate

extension AppDelegate: KeyboardEventHandlerDelegate {

    func onCmdTabPressed() {
        let windows = windowManager.listWindows()
        guard !windows.isEmpty else { return }
        switcherPanel.show(windows: windows)
    }

    func onTabPressed(shift: Bool) {
        switcherPanel.moveSelection(forward: !shift)
    }

    func onCmdReleased() {
        if let window = switcherPanel.selectedWindow {
            windowManager.activateWindow(window)
        }
        switcherPanel.hide()
        keyboardHandler.setSwitcherActive(false)
    }

    func onEscapePressed() {
        switcherPanel.hide()
        keyboardHandler.setSwitcherActive(false)
    }
}

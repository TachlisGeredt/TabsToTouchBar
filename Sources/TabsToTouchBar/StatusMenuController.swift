import AppKit
import ServiceManagement
import TabsToTouchBarCore

final class StatusMenuController: NSObject {
    private let statusItem: NSStatusItem
    private let menu = NSMenu()

    private let statusLineItem = NSMenuItem(title: "Waiting for browser…", action: nil, keyEquivalent: "")
    private let permissionItem = NSMenuItem(
        title: "Open Automation Privacy Settings…",
        action: #selector(openAutomationSettings),
        keyEquivalent: ""
    )
    private let expandToggleItem = NSMenuItem(
        title: "Expand Touch Bar",
        action: #selector(toggleExpand),
        keyEquivalent: ""
    )
    private let launchAtLoginItem = NSMenuItem(
        title: "Launch at Login",
        action: #selector(toggleLaunchAtLogin),
        keyEquivalent: ""
    )

    var onToggleExpand: (() -> Void)?
    var onQuit: (() -> Void)?

    override init() {
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "rectangle.grid.1x2", accessibilityDescription: "TabsToTouchBar")
            image?.isTemplate = true
            button.image = image
        }

        statusLineItem.isEnabled = false
        permissionItem.isHidden = true
        permissionItem.target = self
        expandToggleItem.target = self
        launchAtLoginItem.target = self

        let quitItem = NSMenuItem(title: "Quit TabsToTouchBar", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self

        menu.addItem(statusLineItem)
        menu.addItem(permissionItem)
        menu.addItem(NSMenuItem.separator())
        menu.addItem(expandToggleItem)
        menu.addItem(launchAtLoginItem)
        menu.addItem(NSMenuItem.separator())
        menu.addItem(quitItem)

        statusItem.menu = menu
        refreshLaunchAtLoginState()
    }

    func updateStatus(
        browser: BrowserKind?,
        snapshot: WindowSnapshot?,
        isExpanded: Bool,
        permissionDeniedFor: BrowserKind?
    ) {
        if let denied = permissionDeniedFor {
            statusLineItem.title = "Automation permission needed for \(denied.displayName)"
            permissionItem.isHidden = false
        } else {
            permissionItem.isHidden = true
            if let browser, let snapshot {
                statusLineItem.title = "\(browser.displayName) — \(snapshot.tabs.count) tabs · \(snapshot.websites.count) sites"
            } else if let browser {
                statusLineItem.title = "\(browser.displayName) — Active"
            } else {
                statusLineItem.title = "Switch to a browser to use Touch Bar"
            }
        }

        expandToggleItem.title = isExpanded ? "Collapse Touch Bar" : "Expand Touch Bar"
        expandToggleItem.isEnabled = (browser != nil)
        refreshLaunchAtLoginState()
    }

    private func refreshLaunchAtLoginState() {
        launchAtLoginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
    }

    @objc private func toggleExpand() {
        onToggleExpand?()
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSSound.beep()
        }
        refreshLaunchAtLoginState()
    }

    @objc private func openAutomationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quitApp() {
        onQuit?()
    }
}

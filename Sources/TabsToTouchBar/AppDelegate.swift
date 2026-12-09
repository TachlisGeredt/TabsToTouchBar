import AppKit
import ServiceManagement
import TabsToTouchBarCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private enum DefaultsKey {
        static let isExpanded = "touchBarExpanded"
        static let prefersAllTabs = "prefersAllTabs"
        static let hasConfiguredLaunchAtLogin = "hasConfiguredLaunchAtLogin"
    }

    private let defaults = UserDefaults.standard
    private let browserBridge = BrowserBridge()
    private let faviconService = FaviconService()
    private lazy var statusMenu = StatusMenuController()

    private lazy var stateMachine: TouchBarStateMachine = {
        let prefersAll = defaults.object(forKey: DefaultsKey.prefersAllTabs) as? Bool ?? true
        return TouchBarStateMachine(prefersAllTabs: prefersAll)
    }()

    private lazy var touchBarController: TouchBarController = {
        let initiallyExpanded = defaults.object(forKey: DefaultsKey.isExpanded) as? Bool ?? false
        return TouchBarController(
            stateMachine: stateMachine,
            faviconService: faviconService,
            initiallyExpanded: initiallyExpanded
        )
    }()

    private var activeBrowser: BrowserKind?
    private var latestSnapshot: WindowSnapshot?
    private var permissionDeniedBrowser: BrowserKind?

    // Adaptive polling state: 0% CPU when collapsed or outside a browser
    private var pollTimer: Timer?
    private var isFetchInFlight = false
    private var unchangedPolls = 0

    // Latest-wins tab switch coalescing
    private var isSwitchInFlight = false
    private var pendingSwitchTarget: (browser: BrowserKind, index: Int)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        enableLaunchAtLoginOnFirstLaunch()
        wireCallbacks()
        observeWorkspace()
        evaluateFrontmostApp(NSWorkspace.shared.frontmostApplication)
    }

    private func enableLaunchAtLoginOnFirstLaunch() {
        guard !defaults.bool(forKey: DefaultsKey.hasConfiguredLaunchAtLogin) else { return }
        defaults.set(true, forKey: DefaultsKey.hasConfiguredLaunchAtLogin)
        if SMAppService.mainApp.status != .enabled {
            try? SMAppService.mainApp.register()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopPolling()
        touchBarController.hideCompletely()
    }

    private func wireCallbacks() {
        touchBarController.onExpandChanged = { [weak self] expanded in
            guard let self else { return }
            self.defaults.set(expanded, forKey: DefaultsKey.isExpanded)
            self.updateMenuStatus()
            if expanded {
                self.triggerImmediateRefresh()
            } else {
                // Zero polling when collapsed
                self.stopPolling()
            }
        }

        touchBarController.onModeChanged = { [weak self] in
            guard let self else { return }
            self.defaults.set(self.stateMachine.prefersAllTabs, forKey: DefaultsKey.prefersAllTabs)
        }

        touchBarController.onSelectTab = { [weak self] tabIndex in
            self?.enqueueTabSwitch(to: tabIndex)
        }

        touchBarController.onCloseTab = { [weak self] tabIndex in
            guard let self, let browser = self.activeBrowser else { return }
            self.browserBridge.closeTab(in: browser, atIndex: tabIndex) { [weak self] _ in
                self?.triggerImmediateRefresh()
            }
        }

        statusMenu.onToggleExpand = { [weak self] in
            guard let self else { return }
            self.touchBarController.setExpanded(!self.touchBarController.isExpanded)
        }

        statusMenu.onQuit = {
            NSApp.terminate(nil)
        }
    }

    private func observeWorkspace() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(
            self,
            selector: #selector(handleAppActivation(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
    }

    @objc private func handleAppActivation(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            ?? NSWorkspace.shared.frontmostApplication
        evaluateFrontmostApp(app)
    }

    private func evaluateFrontmostApp(_ app: NSRunningApplication?) {
        let bundleID = app?.bundleIdentifier ?? ""
        let matchedBrowser = BrowserKind(rawValue: bundleID)

        if matchedBrowser == nil {
            activeBrowser = nil
            latestSnapshot = nil
            permissionDeniedBrowser = nil
            stopPolling()
            touchBarController.setBrowserActive(false)
            updateMenuStatus()
            return
        }

        activeBrowser = matchedBrowser
        permissionDeniedBrowser = nil
        touchBarController.setBrowserActive(true)
        updateMenuStatus()

        if touchBarController.isExpanded {
            triggerImmediateRefresh()
        } else {
            stopPolling()
        }
    }

    // MARK: - Adaptive Polling

    private func triggerImmediateRefresh() {
        unchangedPolls = 0
        stopPolling()
        performFetchIfNeeded()
    }

    private func scheduleNextPoll() {
        pollTimer?.invalidate()
        guard activeBrowser != nil, touchBarController.isExpanded else {
            pollTimer = nil
            return
        }
        // Fast 0.6s right after activity, backing off to 2.5s when idle
        let interval: TimeInterval = unchangedPolls >= 4 ? 2.5 : 0.6
        pollTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            self?.performFetchIfNeeded()
        }
    }

    private func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    private func performFetchIfNeeded() {
        guard let browser = activeBrowser, touchBarController.isExpanded else {
            stopPolling()
            return
        }
        guard !isFetchInFlight else {
            scheduleNextPoll()
            return
        }

        isFetchInFlight = true
        browserBridge.fetchSnapshot(for: browser) { [weak self] result in
            guard let self else { return }
            self.isFetchInFlight = false

            // Ensure browser didn't change while fetch was in flight
            guard self.activeBrowser == browser else { return }

            switch result {
            case .success(let snapshot):
                self.permissionDeniedBrowser = nil
                if snapshot == self.latestSnapshot {
                    self.unchangedPolls = min(self.unchangedPolls + 1, 10)
                } else {
                    self.unchangedPolls = 0
                    self.latestSnapshot = snapshot
                    self.touchBarController.update(with: snapshot)
                }
            case .permissionDenied(let denied):
                self.permissionDeniedBrowser = denied
                self.unchangedPolls = 10
            case .failure:
                self.unchangedPolls = min(self.unchangedPolls + 1, 10)
            }

            self.updateMenuStatus()
            self.scheduleNextPoll()
        }
    }

    // MARK: - Latest-Wins Tab Switch

    private func enqueueTabSwitch(to index: Int) {
        guard let browser = activeBrowser else { return }
        if isSwitchInFlight {
            pendingSwitchTarget = (browser, index)
            return
        }

        isSwitchInFlight = true
        browserBridge.switchTab(in: browser, toIndex: index) { [weak self] _ in
            guard let self else { return }
            self.isSwitchInFlight = false
            if let pending = self.pendingSwitchTarget {
                self.pendingSwitchTarget = nil
                if pending.browser == self.activeBrowser {
                    self.enqueueTabSwitch(to: pending.index)
                    return
                }
            }
            self.triggerImmediateRefresh()
        }
    }

    private func updateMenuStatus() {
        statusMenu.updateStatus(
            browser: activeBrowser,
            snapshot: latestSnapshot,
            isExpanded: touchBarController.isExpanded,
            permissionDeniedFor: permissionDeniedBrowser
        )
    }
}

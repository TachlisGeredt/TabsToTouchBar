import Foundation

public enum TouchBarViewMode: Equatable, Sendable {
    case websites
    case allTabs
    case websiteTabs(hostKey: String)
}

public enum TouchBarAction: Equatable, Sendable {
    case none
    case switchBrowserTab(index: Int)
}

public struct TabStripLayoutItem: Equatable, Sendable {
    public let tab: BrowserTab
    public let width: CGFloat
    public let showsCloseButton: Bool

    public init(tab: BrowserTab, width: CGFloat, showsCloseButton: Bool) {
        self.tab = tab
        self.width = width
        self.showsCloseButton = showsCloseButton
    }
}

public final class TouchBarStateMachine {
    public private(set) var mode: TouchBarViewMode
    public private(set) var prefersAllTabs: Bool

    private var lastObservedActiveTabIndex: Int?
    private var lastObservedActiveHostKey: String?

    public init(prefersAllTabs: Bool = true) {
        self.prefersAllTabs = prefersAllTabs
        self.mode = prefersAllTabs ? .allTabs : .websites
    }

    /// Updates state based on a fresh window snapshot.
    /// - If in `.websiteTabs(hostKey)`:
    ///   - Pops back to `.websites` if that website no longer exists in the window.
    ///   - Pops back to `.websites` if the user manually switched the active tab to a different website.
    /// - If in `.allTabs`: stays in `.allTabs`.
    public func applySnapshot(_ snapshot: WindowSnapshot) {
        let previousHostKey = lastObservedActiveHostKey
        let previousTabIndex = lastObservedActiveTabIndex

        lastObservedActiveTabIndex = snapshot.activeTabIndex
        lastObservedActiveHostKey = snapshot.activeHostKey

        guard case .websiteTabs(let currentHostKey) = mode else {
            return
        }

        // Website closed completely
        guard snapshot.websites.contains(where: { $0.hostKey == currentHostKey }) else {
            mode = .websites
            return
        }

        // User manually switched tabs in the browser to a different website
        if let newHostKey = snapshot.activeHostKey,
           newHostKey != currentHostKey,
           (previousHostKey != newHostKey || previousTabIndex != snapshot.activeTabIndex) {
            mode = .websites
        }
    }

    public func tapAllTabs() {
        prefersAllTabs = true
        mode = .allTabs
    }

    public func tapWebsite(_ website: WebsiteGroup) -> TouchBarAction {
        if website.tabs.count <= 1, let onlyTab = website.tabs.first {
            return .switchBrowserTab(index: onlyTab.index)
        }
        prefersAllTabs = false
        mode = .websiteTabs(hostKey: website.hostKey)
        return .none
    }

    public func tapBack() {
        prefersAllTabs = false
        mode = .websites
    }

    public func displayedTabs(for snapshot: WindowSnapshot) -> [BrowserTab] {
        switch mode {
        case .websites:
            return []
        case .allTabs:
            return snapshot.tabs
        case .websiteTabs(let hostKey):
            return snapshot.websites.first(where: { $0.hostKey == hostKey })?.tabs ?? []
        }
    }

    /// Computes pill widths and adaptive `×` close button visibility for a tab strip:
    /// - Active tab is noticeably wider than unselected tabs.
    /// - When unselected tabs are wide enough (`>= 105pt`) to fit title + `×`, `×` is shown on every tab.
    /// - Otherwise, `×` is shown only on the currently active (bigger) tab.
    public static func layoutTabStrip(
        tabs: [BrowserTab],
        availableWidth: CGFloat,
        spacing: CGFloat = 6
    ) -> [TabStripLayoutItem] {
        guard !tabs.isEmpty else { return [] }

        let count = CGFloat(tabs.count)
        let totalSpacing = max(0, count - 1) * spacing
        let usableWidth = max(120, availableWidth - totalSpacing)

        let activeMinWidth: CGFloat = 148
        let activeMaxWidth: CGFloat = 230
        let inactiveMinWidth: CGFloat = 74
        let inactiveMaxWidth: CGFloat = 150
        let closeThreshold: CGFloat = 105

        let hasActive = tabs.contains(where: \.isActive)
        let inactiveCount = CGFloat(hasActive ? max(0, tabs.count - 1) : tabs.count)

        let activeWidth: CGFloat
        let inactiveWidth: CGFloat

        if tabs.count == 1 {
            activeWidth = min(max(usableWidth, activeMinWidth), 260)
            inactiveWidth = activeWidth
        } else if hasActive {
            // Give the active tab ~1.7x the width of an unselected tab, clamped cleanly
            let rawUnit = usableWidth / (inactiveCount + 1.7)
            inactiveWidth = min(max(rawUnit, inactiveMinWidth), inactiveMaxWidth)
            let remainingForActive = usableWidth - (inactiveWidth * inactiveCount)
            activeWidth = min(max(remainingForActive, activeMinWidth), activeMaxWidth)
        } else {
            let rawUnit = usableWidth / count
            inactiveWidth = min(max(rawUnit, inactiveMinWidth), inactiveMaxWidth)
            activeWidth = inactiveWidth
        }

        let showCloseOnAll = inactiveWidth >= closeThreshold

        return tabs.map { tab in
            let width = tab.isActive ? activeWidth : inactiveWidth
            let showsClose = showCloseOnAll || tab.isActive
            return TabStripLayoutItem(tab: tab, width: floor(width), showsCloseButton: showsClose)
        }
    }
}

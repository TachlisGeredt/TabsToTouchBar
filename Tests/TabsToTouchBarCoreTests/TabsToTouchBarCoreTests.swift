import XCTest
@testable import TabsToTouchBarCore

final class TabsToTouchBarCoreTests: XCTestCase {
    func testGroupingByHostStripsOnlyWWWAndSortsAlphabetically() {
        let rawTabs = [
            RawBrowserTab(index: 1, url: "https://www.youtube.com/watch?v=1", title: "Video 1 - YouTube", isActive: false),
            RawBrowserTab(index: 2, url: "https://mail.google.com/mail/u/0", title: "Inbox - mail.google.com", isActive: true),
            RawBrowserTab(index: 3, url: "https://docs.google.com/document/d/1", title: "Spec", isActive: false),
            RawBrowserTab(index: 4, url: "https://youtube.com/watch?v=2", title: "Video 2 - YouTube", isActive: false),
            RawBrowserTab(index: 5, url: "chrome://newtab", title: "New Tab", isActive: false),
            RawBrowserTab(index: 6, url: "file:///Users/test/notes.pdf", title: "", isActive: false),
            RawBrowserTab(index: 7, url: "favorites://", title: "Start Page", isActive: false)
        ]

        let snapshot = TabGrouper.buildSnapshot(browser: .chrome, rawTabs: rawTabs)

        // New Tab & Start Page are ignored
        XCTAssertEqual(snapshot.tabs.map(\.index), [1, 2, 3, 4, 6])

        // Websites sorted alphabetically: docs.google.com, Local Files, mail.google.com, youtube.com
        XCTAssertEqual(
            snapshot.websites.map(\.displayName),
            ["docs.google.com", "Local Files", "mail.google.com", "youtube.com"]
        )

        // www.youtube.com and youtube.com merged, preserving browser tab order [1, 4]
        let youtube = snapshot.websites.first { $0.hostKey == "youtube.com" }
        XCTAssertEqual(youtube?.tabs.map(\.index), [1, 4])
        XCTAssertEqual(youtube?.tabs.map(\.cleanTitle), ["Video 1", "Video 2"])

        // Local file fallback title uses filename
        let local = snapshot.websites.first { $0.isLocalFile }
        XCTAssertEqual(local?.tabs.first?.cleanTitle, "notes.pdf")
        XCTAssertEqual(snapshot.activeHostKey, "mail.google.com")
    }

    func testStateMachineDefaultsToAllTabsAndNavigatesCleanly() {
        let rawTabs = [
            RawBrowserTab(index: 1, url: "https://github.com/a", title: "Repo A", isActive: true),
            RawBrowserTab(index: 2, url: "https://github.com/b", title: "Repo B", isActive: false),
            RawBrowserTab(index: 3, url: "https://apple.com", title: "Apple", isActive: false)
        ]
        let snapshot = TabGrouper.buildSnapshot(browser: .safari, rawTabs: rawTabs)
        let sm = TouchBarStateMachine(prefersAllTabs: true)

        // Starts in All Tabs
        XCTAssertEqual(sm.mode, .allTabs)
        XCTAssertEqual(sm.displayedTabs(for: snapshot).map(\.index), [1, 2, 3])

        // Back goes to Websites
        sm.tapBack()
        XCTAssertEqual(sm.mode, .websites)
        XCTAssertFalse(sm.prefersAllTabs)

        // Tapping 1-tab website jumps straight to that tab
        let appleSite = snapshot.websites.first { $0.hostKey == "apple.com" }!
        XCTAssertEqual(sm.tapWebsite(appleSite), .switchBrowserTab(index: 3))
        XCTAssertEqual(sm.mode, .websites)

        // Tapping 2-tab website drills into its tabs
        let githubSite = snapshot.websites.first { $0.hostKey == "github.com" }!
        XCTAssertEqual(sm.tapWebsite(githubSite), .none)
        XCTAssertEqual(sm.mode, .websiteTabs(hostKey: "github.com"))
        XCTAssertEqual(sm.displayedTabs(for: snapshot).map(\.index), [1, 2])

        // Manual switch to a different website in browser pops back to Websites
        let switchedRaw = [
            RawBrowserTab(index: 1, url: "https://github.com/a", title: "Repo A", isActive: false),
            RawBrowserTab(index: 2, url: "https://github.com/b", title: "Repo B", isActive: false),
            RawBrowserTab(index: 3, url: "https://apple.com", title: "Apple", isActive: true)
        ]
        let switchedSnapshot = TabGrouper.buildSnapshot(browser: .safari, rawTabs: switchedRaw)
        sm.applySnapshot(switchedSnapshot)
        XCTAssertEqual(sm.mode, .websites)

        // Tapping All Tabs enters All Tabs and stays there even on manual switch
        sm.tapAllTabs()
        XCTAssertEqual(sm.mode, .allTabs)
        XCTAssertTrue(sm.prefersAllTabs)
        sm.applySnapshot(snapshot)
        XCTAssertEqual(sm.mode, .allTabs)
    }

    func testAdaptiveTabStripLayoutAndCloseButtonVisibility() {
        let makeTab: (Int, Bool) -> BrowserTab = { idx, active in
            BrowserTab(
                index: idx,
                url: "https://example.com/\(idx)",
                title: "Tab \(idx)",
                cleanTitle: "Tab \(idx)",
                hostKey: "example.com",
                displayHost: "example.com",
                faviconURL: nil,
                isActive: active,
                isLocalFile: false
            )
        }

        // Few tabs -> unselected tabs are wide enough (>= 105pt), so close button shows on all
        let fewTabs = [makeTab(1, true), makeTab(2, false), makeTab(3, false)]
        let wideLayout = TouchBarStateMachine.layoutTabStrip(tabs: fewTabs, availableWidth: 600)
        XCTAssertEqual(wideLayout.count, 3)
        XCTAssertTrue(wideLayout[0].width > wideLayout[1].width)
        XCTAssertTrue(wideLayout.allSatisfy(\.showsCloseButton))

        // Many tabs -> unselected tabs are narrower (< 105pt), so close button shows only on active tab
        let manyTabs = (1...12).map { makeTab($0, $0 == 4) }
        let narrowLayout = TouchBarStateMachine.layoutTabStrip(tabs: manyTabs, availableWidth: 600)
        XCTAssertEqual(narrowLayout.count, 12)
        for item in narrowLayout {
            XCTAssertEqual(item.showsCloseButton, item.tab.isActive)
        }
        let activeItem = narrowLayout.first { $0.tab.isActive }!
        let inactiveItem = narrowLayout.first { !$0.tab.isActive }!
        XCTAssertTrue(activeItem.width > inactiveItem.width)
    }
}

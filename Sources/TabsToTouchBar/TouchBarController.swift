import AppKit
import CDFRBridge
import TabsToTouchBarCore

final class TouchBarController: NSObject, NSTouchBarDelegate {
    private static let trayItemIdentifier = NSTouchBarItem.Identifier("com.tabstotouchbar.tray")
    private static let mainItemIdentifier = NSTouchBarItem.Identifier("com.tabstotouchbar.main")

    private let trayItem: NSCustomTouchBarItem
    private let modalTouchBar = NSTouchBar()
    private let rootContainer = NSView()
    private let shrinkButton = NSButton()
    private let backButton = NSButton()
    private let websiteStrip = WebsiteListStripView()
    private let tabStrip = TabScrubStripView()
    private let emptyLabel = NSTextField(labelWithString: "No open tabs in this window")

    private var backWidthConstraint: NSLayoutConstraint?
    private var backLeadingConstraint: NSLayoutConstraint?

    private(set) var isBrowserActive = false
    private(set) var isExpanded: Bool
    private var isTrayInstalled = false
    private var isModalPresented = false

    private let stateMachine: TouchBarStateMachine
    private let faviconService: FaviconService
    private var currentSnapshot: WindowSnapshot?

    var onExpandChanged: ((Bool) -> Void)?
    var onSelectTab: ((Int) -> Void)?
    var onCloseTab: ((Int) -> Void)?
    var onModeChanged: (() -> Void)?

    init(
        stateMachine: TouchBarStateMachine,
        faviconService: FaviconService,
        initiallyExpanded: Bool
    ) {
        self.stateMachine = stateMachine
        self.faviconService = faviconService
        self.isExpanded = initiallyExpanded
        self.trayItem = NSCustomTouchBarItem(identifier: Self.trayItemIdentifier)
        super.init()

        setupTrayItem()
        setupModalTouchBar()
        TTTSetSystemModalShowsCloseBoxWhenFrontMost(false)
    }

    deinit {
        hideCompletely()
    }

    // MARK: - Public Lifecycle

    func setBrowserActive(_ active: Bool) {
        isBrowserActive = active
        syncPresentation()
    }

    func setExpanded(_ expanded: Bool) {
        guard isExpanded != expanded else { return }
        isExpanded = expanded
        onExpandChanged?(expanded)
        syncPresentation()
    }

    func update(with snapshot: WindowSnapshot) {
        currentSnapshot = snapshot
        stateMachine.applySnapshot(snapshot)
        renderCurrentMode()
    }

    func hideCompletely() {
        if isModalPresented {
            TTTDismissSystemModalTouchBar(modalTouchBar)
            isModalPresented = false
        }
        if isTrayInstalled {
            TTTSetControlStripPresence(Self.trayItemIdentifier, false)
            TTTRemoveControlStripItem(trayItem)
            isTrayInstalled = false
        }
    }

    // MARK: - Setup

    private func setupTrayItem() {
        let button = NSButton()
        button.bezelStyle = .rounded
        button.isBordered = true
        let chevron = NSImage(systemSymbolName: "chevron.left", accessibilityDescription: "Open TabsToTouchBar")
        let tabs = NSImage(systemSymbolName: "macwindow.on.rectangle", accessibilityDescription: nil)
        button.image = chevron ?? tabs
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(handleTrayTap)
        trayItem.view = button
    }

    private func setupModalTouchBar() {
        modalTouchBar.delegate = self
        modalTouchBar.defaultItemIdentifiers = [Self.mainItemIdentifier]

        // Far-left edge: › pointing right to condense back to the right side
        shrinkButton.bezelStyle = .rounded
        shrinkButton.image = NSImage(systemSymbolName: "chevron.right", accessibilityDescription: "Shrink TabsToTouchBar")
        shrinkButton.imagePosition = .imageOnly
        shrinkButton.target = self
        shrinkButton.action = #selector(handleShrinkTap)
        shrinkButton.translatesAutoresizingMaskIntoConstraints = false

        backButton.bezelStyle = .rounded
        backButton.image = NSImage(systemSymbolName: "chevron.backward", accessibilityDescription: "Back to Websites")
        backButton.imagePosition = .imageOnly
        backButton.target = self
        backButton.action = #selector(handleBackTap)
        backButton.translatesAutoresizingMaskIntoConstraints = false

        websiteStrip.translatesAutoresizingMaskIntoConstraints = false
        tabStrip.translatesAutoresizingMaskIntoConstraints = false

        emptyLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        emptyLabel.textColor = NSColor(white: 0.65, alpha: 1.0)
        emptyLabel.alignment = .center
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.isHidden = true

        tabStrip.onSelectTab = { [weak self] tabIndex in
            self?.onSelectTab?(tabIndex)
        }
        tabStrip.onCloseTab = { [weak self] tabIndex in
            self?.onCloseTab?(tabIndex)
        }

        rootContainer.addSubview(shrinkButton)
        rootContainer.addSubview(backButton)
        rootContainer.addSubview(websiteStrip)
        rootContainer.addSubview(tabStrip)
        rootContainer.addSubview(emptyLabel)

        let backWidth = backButton.widthAnchor.constraint(equalToConstant: 36)
        let backLeading = backButton.leadingAnchor.constraint(equalTo: shrinkButton.trailingAnchor, constant: 4)
        self.backWidthConstraint = backWidth
        self.backLeadingConstraint = backLeading

        NSLayoutConstraint.activate([
            rootContainer.heightAnchor.constraint(equalToConstant: 30),

            shrinkButton.leadingAnchor.constraint(equalTo: rootContainer.leadingAnchor, constant: 2),
            shrinkButton.centerYAnchor.constraint(equalTo: rootContainer.centerYAnchor),
            shrinkButton.widthAnchor.constraint(equalToConstant: 36),
            shrinkButton.heightAnchor.constraint(equalToConstant: 30),

            backLeading,
            backWidth,
            backButton.centerYAnchor.constraint(equalTo: rootContainer.centerYAnchor),
            backButton.heightAnchor.constraint(equalToConstant: 30),

            websiteStrip.leadingAnchor.constraint(equalTo: backButton.trailingAnchor, constant: 4),
            websiteStrip.trailingAnchor.constraint(equalTo: rootContainer.trailingAnchor, constant: -2),
            websiteStrip.topAnchor.constraint(equalTo: rootContainer.topAnchor),
            websiteStrip.bottomAnchor.constraint(equalTo: rootContainer.bottomAnchor),

            tabStrip.leadingAnchor.constraint(equalTo: backButton.trailingAnchor, constant: 4),
            tabStrip.trailingAnchor.constraint(equalTo: rootContainer.trailingAnchor, constant: -2),
            tabStrip.topAnchor.constraint(equalTo: rootContainer.topAnchor),
            tabStrip.bottomAnchor.constraint(equalTo: rootContainer.bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: websiteStrip.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: websiteStrip.centerYAnchor)
        ])
    }

    // MARK: - NSTouchBarDelegate

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == Self.mainItemIdentifier else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = rootContainer
        return item
    }

    // MARK: - Actions & Rendering

    @objc private func handleTrayTap() {
        setExpanded(true)
    }

    @objc private func handleShrinkTap() {
        setExpanded(false)
    }

    @objc private func handleBackTap() {
        stateMachine.tapBack()
        onModeChanged?()
        renderCurrentMode()
    }

    private func syncPresentation() {
        guard isBrowserActive else {
            hideCompletely()
            return
        }

        if isExpanded {
            if isTrayInstalled {
                TTTSetControlStripPresence(Self.trayItemIdentifier, false)
                TTTRemoveControlStripItem(trayItem)
                isTrayInstalled = false
            }
            if !isModalPresented {
                TTTSetSystemModalShowsCloseBoxWhenFrontMost(false)
                TTTPresentSystemModalTouchBar(modalTouchBar, Self.mainItemIdentifier, true)
                isModalPresented = true
            }
            renderCurrentMode()
        } else {
            if isModalPresented {
                TTTDismissSystemModalTouchBar(modalTouchBar)
                isModalPresented = false
            }
            if !isTrayInstalled {
                TTTAddControlStripItem(trayItem)
                TTTSetControlStripPresence(Self.trayItemIdentifier, true)
                isTrayInstalled = true
            }
        }
    }

    private func renderCurrentMode() {
        guard let snapshot = currentSnapshot else { return }

        if snapshot.tabs.isEmpty {
            backButton.isHidden = true
            backWidthConstraint?.constant = 0
            websiteStrip.isHidden = true
            tabStrip.isHidden = true
            emptyLabel.isHidden = false
            return
        }

        emptyLabel.isHidden = true

        switch stateMachine.mode {
        case .websites:
            backButton.isHidden = true
            backWidthConstraint?.constant = 0
            tabStrip.isHidden = true
            websiteStrip.isHidden = false
            websiteStrip.update(
                snapshot: snapshot,
                faviconService: faviconService,
                onTapAllTabs: { [weak self] in
                    guard let self else { return }
                    self.stateMachine.tapAllTabs()
                    self.tabStrip.resetInitialScrollFlag()
                    self.onModeChanged?()
                    self.renderCurrentMode()
                },
                onTapWebsite: { [weak self] website in
                    guard let self else { return }
                    let action = self.stateMachine.tapWebsite(website)
                    switch action {
                    case .switchBrowserTab(let tabIndex):
                        self.onSelectTab?(tabIndex)
                    case .none:
                        self.tabStrip.resetInitialScrollFlag()
                        self.onModeChanged?()
                        self.renderCurrentMode()
                    }
                }
            )

        case .allTabs, .websiteTabs:
            backButton.isHidden = false
            backWidthConstraint?.constant = 36
            websiteStrip.isHidden = true
            tabStrip.isHidden = false
            let tabs = stateMachine.displayedTabs(for: snapshot)
            tabStrip.update(tabs: tabs, faviconService: faviconService)
        }
    }
}

import AppKit
import QuartzCore
import TabsToTouchBarCore

// MARK: - Touch Bar Colors & Styling

private enum TouchBarStyle {
    static let pillBackground = NSColor(white: 0.18, alpha: 1.0).cgColor
    static let pillActiveBackground = NSColor(calibratedRed: 0.12, green: 0.44, blue: 0.92, alpha: 1.0).cgColor
    static let pillWebsiteActiveBackground = NSColor(white: 0.30, alpha: 1.0).cgColor
    static let badgeBackground = NSColor(white: 1.0, alpha: 0.16).cgColor
    static let closeButtonBg = NSColor(white: 1.0, alpha: 0.14).cgColor
    static let holdFillColor = NSColor(calibratedRed: 0.92, green: 0.24, blue: 0.24, alpha: 0.72).cgColor
    static let cornerRadius: CGFloat = 6
    static let pillHeight: CGFloat = 30
}

// MARK: - Website Pill Button (Level 1)

final class WebsitePillButton: NSControl {
    let hostKey: String?
    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let badgeLabel = NSTextField(labelWithString: "")
    private let badgeBackground = CALayer()
    private var tapHandler: (() -> Void)?

    init(
        hostKey: String?,
        title: String,
        count: Int,
        showCountWhenSingle: Bool = false,
        icon: NSImage,
        isHighlighted: Bool,
        onTap: @escaping () -> Void
    ) {
        self.hostKey = hostKey
        self.tapHandler = onTap
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = TouchBarStyle.cornerRadius
        layer?.backgroundColor = isHighlighted
            ? TouchBarStyle.pillWebsiteActiveBackground
            : TouchBarStyle.pillBackground

        iconView.image = icon
        iconView.imageScaling = .scaleProportionallyDown
        iconView.wantsLayer = true
        iconView.layer?.cornerRadius = 3
        iconView.layer?.masksToBounds = true
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.stringValue = title
        titleLabel.font = NSFont.systemFont(ofSize: 12, weight: isHighlighted ? .semibold : .medium)
        titleLabel.textColor = .white
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconView)
        addSubview(titleLabel)

        let showBadge = count > 1 || (showCountWhenSingle && count > 0)
        if showBadge {
            badgeLabel.stringValue = "\(count)"
            badgeLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .semibold)
            badgeLabel.textColor = NSColor(white: 0.94, alpha: 1.0)
            badgeLabel.alignment = .center
            badgeLabel.wantsLayer = true
            badgeLabel.layer?.backgroundColor = TouchBarStyle.badgeBackground
            badgeLabel.layer?.cornerRadius = 7
            badgeLabel.translatesAutoresizingMaskIntoConstraints = false
            addSubview(badgeLabel)

            NSLayoutConstraint.activate([
                badgeLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
                badgeLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
                badgeLabel.heightAnchor.constraint(equalToConstant: 15),
                badgeLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 18),
                titleLabel.trailingAnchor.constraint(equalTo: badgeLabel.leadingAnchor, constant: -5)
            ])
        } else {
            NSLayoutConstraint.activate([
                titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -9)
            ])
        }

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: TouchBarStyle.pillHeight),
            widthAnchor.constraint(greaterThanOrEqualToConstant: 64),
            widthAnchor.constraint(lessThanOrEqualToConstant: 170),
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 15),
            iconView.heightAnchor.constraint(equalToConstant: 15),
            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) { nil }

    func updateIcon(_ image: NSImage) {
        iconView.image = image
    }

    override func touchesEnded(with event: NSEvent) {
        super.touchesEnded(with: event)
        if let touch = event.touches(matching: .ended, in: self).first {
            let pt = touch.location(in: self)
            if bounds.contains(pt) {
                tapHandler?()
            }
        }
    }

    override func mouseUp(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if bounds.contains(pt) {
            tapHandler?()
        }
    }
}

// MARK: - Website List Strip View (Level 1)

final class WebsiteListStripView: NSView {
    private let scrollView = NSScrollView()
    private let stackView = NSStackView()
    private var pillByHostKey: [String: WebsitePillButton] = [:]

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) { nil }

    private func setup() {
        stackView.orientation = .horizontal
        stackView.spacing = 6
        stackView.alignment = .centerY
        stackView.edgeInsets = NSEdgeInsets(top: 0, left: 2, bottom: 0, right: 2)
        stackView.translatesAutoresizingMaskIntoConstraints = false

        let docView = NSView()
        docView.translatesAutoresizingMaskIntoConstraints = false
        docView.addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.leadingAnchor.constraint(equalTo: docView.leadingAnchor),
            stackView.trailingAnchor.constraint(equalTo: docView.trailingAnchor),
            stackView.topAnchor.constraint(equalTo: docView.topAnchor),
            stackView.bottomAnchor.constraint(equalTo: docView.bottomAnchor),
            docView.heightAnchor.constraint(equalToConstant: TouchBarStyle.pillHeight)
        ])

        scrollView.documentView = docView
        scrollView.hasHorizontalScroller = false
        scrollView.hasVerticalScroller = false
        scrollView.drawsBackground = false
        scrollView.horizontalScrollElasticity = .allowed
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    func update(
        snapshot: WindowSnapshot,
        faviconService: FaviconService,
        onTapAllTabs: @escaping () -> Void,
        onTapWebsite: @escaping (WebsiteGroup) -> Void
    ) {
        let previousOffset = scrollView.contentView.bounds.origin

        for view in stackView.arrangedSubviews {
            stackView.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        pillByHostKey.removeAll()

        let allIcon = NSImage(systemSymbolName: "square.grid.2x2", accessibilityDescription: "All Tabs")
            ?? NSImage()
        allIcon.isTemplate = true
        let allButton = WebsitePillButton(
            hostKey: nil,
            title: "All Tabs",
            count: snapshot.tabs.count,
            showCountWhenSingle: true,
            icon: allIcon,
            isHighlighted: false,
            onTap: onTapAllTabs
        )
        stackView.addArrangedSubview(allButton)

        for site in snapshot.websites {
            let initialIcon = faviconService.cachedOrFallbackIcon(
                for: site.hostKey,
                displayName: site.displayName,
                isLocalFile: site.isLocalFile
            )
            let pill = WebsitePillButton(
                hostKey: site.hostKey,
                title: site.displayName,
                count: site.tabCount,
                icon: initialIcon,
                isHighlighted: site.hasActiveTab,
                onTap: { onTapWebsite(site) }
            )
            pillByHostKey[site.hostKey] = pill
            stackView.addArrangedSubview(pill)

            faviconService.loadFaviconIfNeeded(
                hostKey: site.hostKey,
                displayName: site.displayName,
                faviconURL: site.faviconURL,
                isLocalFile: site.isLocalFile
            ) { [weak self, weak pill] image in
                guard let self, let pill, self.pillByHostKey[site.hostKey] === pill else { return }
                pill.updateIcon(image)
            }
        }

        layoutSubtreeIfNeeded()
        let maxX = max(0, (scrollView.documentView?.frame.width ?? 0) - scrollView.contentView.bounds.width)
        scrollView.contentView.scroll(to: NSPoint(x: min(previousOffset.x, maxX), y: 0))
    }
}

// MARK: - Tab Pill View (used inside TabScrubStripView)

final class TabPillView: NSView {
    let tabIndex: Int
    let hostKey: String
    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let closeBadge = NSView()
    private let closeIcon = NSImageView()
    private let holdFillLayer = CALayer()
    private(set) var showsCloseButton: Bool = false

    init(tab: BrowserTab, icon: NSImage, showsCloseButton: Bool) {
        self.tabIndex = tab.index
        self.hostKey = tab.hostKey
        self.showsCloseButton = showsCloseButton
        super.init(frame: .zero)

        wantsLayer = true
        layer?.cornerRadius = TouchBarStyle.cornerRadius
        layer?.masksToBounds = true
        layer?.backgroundColor = tab.isActive
            ? TouchBarStyle.pillActiveBackground
            : TouchBarStyle.pillBackground

        holdFillLayer.backgroundColor = TouchBarStyle.holdFillColor
        holdFillLayer.anchorPoint = CGPoint(x: 0, y: 0.5)
        holdFillLayer.frame = .zero
        layer?.addSublayer(holdFillLayer)

        iconView.image = icon
        iconView.imageScaling = .scaleProportionallyDown
        iconView.wantsLayer = true
        iconView.layer?.cornerRadius = 3
        iconView.layer?.masksToBounds = true
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.stringValue = tab.cleanTitle
        titleLabel.font = NSFont.systemFont(ofSize: 12, weight: tab.isActive ? .semibold : .regular)
        titleLabel.textColor = .white
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconView)
        addSubview(titleLabel)

        closeBadge.wantsLayer = true
        closeBadge.layer?.backgroundColor = TouchBarStyle.closeButtonBg
        closeBadge.layer?.cornerRadius = 9
        closeBadge.translatesAutoresizingMaskIntoConstraints = false
        closeBadge.isHidden = !showsCloseButton

        let xImg = NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close Tab") ?? NSImage()
        xImg.isTemplate = true
        closeIcon.image = xImg
        closeIcon.contentTintColor = .white
        closeIcon.imageScaling = .scaleProportionallyDown
        closeIcon.translatesAutoresizingMaskIntoConstraints = false
        closeBadge.addSubview(closeIcon)
        addSubview(closeBadge)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 14),
            iconView.heightAnchor.constraint(equalToConstant: 14),

            closeBadge.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            closeBadge.centerYAnchor.constraint(equalTo: centerYAnchor),
            closeBadge.widthAnchor.constraint(equalToConstant: 18),
            closeBadge.heightAnchor.constraint(equalToConstant: 18),

            closeIcon.centerXAnchor.constraint(equalTo: closeBadge.centerXAnchor),
            closeIcon.centerYAnchor.constraint(equalTo: closeBadge.centerYAnchor),
            closeIcon.widthAnchor.constraint(equalToConstant: 9),
            closeIcon.heightAnchor.constraint(equalToConstant: 9),

            titleLabel.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            titleLabel.trailingAnchor.constraint(
                equalTo: showsCloseButton ? closeBadge.leadingAnchor : trailingAnchor,
                constant: showsCloseButton ? -5 : -8
            )
        ])
    }

    required init?(coder: NSCoder) { nil }

    func updateIcon(_ image: NSImage) {
        iconView.image = image
    }

    func setActive(_ active: Bool) {
        layer?.backgroundColor = active
            ? TouchBarStyle.pillActiveBackground
            : TouchBarStyle.pillBackground
        titleLabel.font = NSFont.systemFont(ofSize: 12, weight: active ? .semibold : .regular)
    }

    func isPointInCloseButton(_ pointInSelf: NSPoint) -> Bool {
        guard showsCloseButton else { return false }
        let hitRect = closeBadge.frame.insetBy(dx: -5, dy: -6)
        return hitRect.contains(pointInSelf)
    }

    func startHoldCloseAnimation(duration: TimeInterval) {
        holdFillLayer.removeAllAnimations()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        holdFillLayer.frame = CGRect(x: 0, y: 0, width: 0, height: bounds.height)
        CATransaction.commit()

        let anim = CABasicAnimation(keyPath: "bounds.size.width")
        anim.fromValue = 0
        anim.toValue = bounds.width
        anim.duration = duration
        anim.timingFunction = CAMediaTimingFunction(name: .linear)
        anim.fillMode = .forwards
        anim.isRemovedOnCompletion = false

        let posAnim = CABasicAnimation(keyPath: "position.x")
        posAnim.fromValue = 0
        posAnim.toValue = 0
        posAnim.duration = duration

        holdFillLayer.bounds = CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height)
        holdFillLayer.position = CGPoint(x: 0, y: bounds.height / 2)
        holdFillLayer.add(anim, forKey: "holdWidth")
    }

    func cancelHoldCloseAnimation() {
        holdFillLayer.removeAllAnimations()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        holdFillLayer.frame = .zero
        CATransaction.commit()
    }
}

// MARK: - Live-Scrubbing Tab Strip View (Level 2 & All Tabs)

final class TabScrubStripView: NSView {
    private let scrollView = NSScrollView()
    private let documentView = ScrubDocumentView()

    private var tabs: [BrowserTab] = []
    private var pillViews: [TabPillView] = []
    private var lastLayoutWidth: CGFloat = 0
    private var isScrubbing = false
    private var hasScrolledInitialActiveTab = false
    private var lastSignature: String = ""

    var onSelectTab: ((Int) -> Void)?
    var onCloseTab: ((Int) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) { nil }

    private func setup() {
        documentView.owner = self
        documentView.wantsLayer = true

        scrollView.documentView = documentView
        scrollView.hasHorizontalScroller = false
        scrollView.hasVerticalScroller = false
        scrollView.drawsBackground = false
        scrollView.horizontalScrollElasticity = .allowed
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    override func layout() {
        super.layout()
        if !isScrubbing && abs(bounds.width - lastLayoutWidth) > 1 {
            lastLayoutWidth = bounds.width
            relayoutPills(animated: false)
        }
    }

    func update(tabs: [BrowserTab], faviconService: FaviconService) {
        // Freeze layout while user's finger is actively scrubbing
        if isScrubbing { return }

        let sig = tabs.map { "\($0.index)|\($0.isActive)|\($0.cleanTitle)" }.joined(separator: ";")
        if sig == lastSignature && !pillViews.isEmpty {
            return
        }
        lastSignature = sig
        self.tabs = tabs

        for view in pillViews {
            view.removeFromSuperview()
        }
        pillViews.removeAll()

        let availableWidth = max(bounds.width, 400)
        let layoutItems = TouchBarStateMachine.layoutTabStrip(tabs: tabs, availableWidth: availableWidth)

        for item in layoutItems {
            let icon = faviconService.cachedOrFallbackIcon(
                for: item.tab.hostKey,
                displayName: item.tab.displayHost,
                isLocalFile: item.tab.isLocalFile
            )
            let pill = TabPillView(
                tab: item.tab,
                icon: icon,
                showsCloseButton: item.showsCloseButton
            )
            documentView.addSubview(pill)
            pillViews.append(pill)

            faviconService.loadFaviconIfNeeded(
                hostKey: item.tab.hostKey,
                displayName: item.tab.displayHost,
                faviconURL: item.tab.faviconURL,
                isLocalFile: item.tab.isLocalFile
            ) { [weak pill] image in
                pill?.updateIcon(image)
            }
        }

        relayoutPills(animated: false)

        if !hasScrolledInitialActiveTab {
            scrollActiveTabIntoView(animated: false)
            hasScrolledInitialActiveTab = true
        }
    }

    func resetInitialScrollFlag() {
        hasScrolledInitialActiveTab = false
        lastSignature = ""
    }

    fileprivate func relayoutPills(animated: Bool) {
        guard !tabs.isEmpty, tabs.count == pillViews.count else {
            documentView.frame = NSRect(x: 0, y: 0, width: bounds.width, height: TouchBarStyle.pillHeight)
            return
        }

        let spacing: CGFloat = 6
        let availableWidth = max(bounds.width, 400)
        let layoutItems = TouchBarStateMachine.layoutTabStrip(
            tabs: tabs,
            availableWidth: availableWidth,
            spacing: spacing
        )

        var x: CGFloat = 2
        var targetFrames: [NSRect] = []
        targetFrames.reserveCapacity(layoutItems.count)

        for item in layoutItems {
            targetFrames.append(NSRect(x: x, y: 0, width: item.width, height: TouchBarStyle.pillHeight))
            x += item.width + spacing
        }
        let totalWidth = max(availableWidth, x - spacing + 2)
        documentView.frame = NSRect(x: 0, y: 0, width: totalWidth, height: TouchBarStyle.pillHeight)

        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.14
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                for (pill, frame) in zip(pillViews, targetFrames) {
                    pill.animator().frame = frame
                }
            }
        } else {
            for (pill, frame) in zip(pillViews, targetFrames) {
                pill.frame = frame
            }
        }
    }

    private func scrollActiveTabIntoView(animated: Bool) {
        guard let activeIdx = tabs.firstIndex(where: \.isActive),
              activeIdx < pillViews.count else { return }
        let frame = pillViews[activeIdx].frame
        let visible = scrollView.contentView.bounds
        var targetX = visible.origin.x
        if frame.minX < visible.minX {
            targetX = max(0, frame.minX - 8)
        } else if frame.maxX > visible.maxX {
            targetX = frame.maxX - visible.width + 8
        }
        if targetX != visible.origin.x {
            if animated {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.15
                    scrollView.contentView.animator().setBoundsOrigin(NSPoint(x: targetX, y: 0))
                }
            } else {
                scrollView.contentView.scroll(to: NSPoint(x: targetX, y: 0))
            }
        }
    }

    // MARK: - Touch Scrubbing & 1s Hold-to-Close

    private var activeClosePill: TabPillView?
    private var holdCloseTimer: Timer?
    private var settleTimer: Timer?
    private var edgeScrollTimer: Timer?
    private var pendingScrubTabIndex: Int?
    private var lastCommittedTabIndex: Int?
    private var currentFingerXInScrollView: CGFloat = 0

    fileprivate func handleTouchesBegan(_ event: NSEvent) {
        guard let touch = event.touches(matching: .began, in: documentView).first else { return }
        let ptInDoc = touch.location(in: documentView)
        let ptInScroll = scrollView.convert(ptInDoc, from: documentView)
        currentFingerXInScrollView = ptInScroll.x

        guard let pill = pillAt(ptInDoc) else { return }
        let ptInPill = pill.convert(ptInDoc, from: documentView)

        if pill.isPointInCloseButton(ptInPill) {
            beginHoldToClose(pill: pill)
            return
        }

        // Start scrubbing (freeze pill widths so layout doesn't jump under finger)
        isScrubbing = true
        lastCommittedTabIndex = tabs.first(where: \.isActive)?.index
        highlightTab(index: pill.tabIndex)
        scheduleSettleSwitch(to: pill.tabIndex)
    }

    fileprivate func handleTouchesMoved(_ event: NSEvent) {
        guard let touch = event.touches(matching: .moved, in: documentView).first else { return }
        let ptInDoc = touch.location(in: documentView)
        let ptInScroll = scrollView.convert(ptInDoc, from: documentView)
        currentFingerXInScrollView = ptInScroll.x

        if let closing = activeClosePill {
            let ptInPill = closing.convert(ptInDoc, from: documentView)
            if !closing.isPointInCloseButton(ptInPill) {
                cancelHoldToClose()
            }
            return
        }

        guard isScrubbing else { return }
        updateEdgeAutoScroll()

        if let pill = pillAt(ptInDoc) {
            highlightTab(index: pill.tabIndex)
            scheduleSettleSwitch(to: pill.tabIndex)
        }
    }

    fileprivate func handleTouchesEndedOrCancelled(_ event: NSEvent) {
        if activeClosePill != nil {
            cancelHoldToClose()
            return
        }

        guard isScrubbing else { return }
        stopEdgeAutoScroll()
        settleTimer?.invalidate()
        settleTimer = nil

        if let pending = pendingScrubTabIndex, pending != lastCommittedTabIndex {
            lastCommittedTabIndex = pending
            onSelectTab?(pending)
        }
        pendingScrubTabIndex = nil
        isScrubbing = false

        // Smoothly expand the newly selected active tab on release
        if let activeIdx = lastCommittedTabIndex {
            tabs = tabs.map { tab in
                BrowserTab(
                    index: tab.index,
                    url: tab.url,
                    title: tab.title,
                    cleanTitle: tab.cleanTitle,
                    hostKey: tab.hostKey,
                    displayHost: tab.displayHost,
                    faviconURL: tab.faviconURL,
                    isActive: tab.index == activeIdx,
                    isLocalFile: tab.isLocalFile
                )
            }
            relayoutPills(animated: true)
            scrollActiveTabIntoView(animated: true)
        }
    }

    private func pillAt(_ ptInDoc: NSPoint) -> TabPillView? {
        for pill in pillViews where pill.frame.contains(ptInDoc) {
            return pill
        }
        return nil
    }

    private func highlightTab(index: Int) {
        for pill in pillViews {
            pill.setActive(pill.tabIndex == index)
        }
    }

    private func scheduleSettleSwitch(to tabIndex: Int) {
        if pendingScrubTabIndex == tabIndex { return }
        pendingScrubTabIndex = tabIndex
        settleTimer?.invalidate()
        // 40ms settle delay: fast swipes skip intermediate tabs; pausing 40ms switches live
        settleTimer = Timer.scheduledTimer(withTimeInterval: 0.04, repeats: false) { [weak self] _ in
            guard let self else { return }
            if tabIndex != self.lastCommittedTabIndex {
                self.lastCommittedTabIndex = tabIndex
                self.onSelectTab?(tabIndex)
            }
        }
    }

    private func beginHoldToClose(pill: TabPillView) {
        cancelHoldToClose()
        activeClosePill = pill
        pill.startHoldCloseAnimation(duration: 1.0)
        holdCloseTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: false) { [weak self] _ in
            guard let self, let target = self.activeClosePill else { return }
            let idx = target.tabIndex
            self.cancelHoldToClose()
            self.onCloseTab?(idx)
        }
    }

    private func cancelHoldToClose() {
        holdCloseTimer?.invalidate()
        holdCloseTimer = nil
        activeClosePill?.cancelHoldCloseAnimation()
        activeClosePill = nil
    }

    private func updateEdgeAutoScroll() {
        let edgeZone: CGFloat = 28
        let width = scrollView.bounds.width
        let needsLeft = currentFingerXInScrollView < edgeZone
        let needsRight = currentFingerXInScrollView > (width - edgeZone)

        if !needsLeft && !needsRight {
            stopEdgeAutoScroll()
            return
        }

        if edgeScrollTimer == nil {
            edgeScrollTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
                guard let self, self.isScrubbing else {
                    self?.stopEdgeAutoScroll()
                    return
                }
                let width = self.scrollView.bounds.width
                let maxX = max(0, self.documentView.frame.width - width)
                var origin = self.scrollView.contentView.bounds.origin
                if self.currentFingerXInScrollView < 28 {
                    origin.x = max(0, origin.x - 5.5)
                } else if self.currentFingerXInScrollView > width - 28 {
                    origin.x = min(maxX, origin.x + 5.5)
                }
                self.scrollView.contentView.scroll(to: origin)
            }
        }
    }

    private func stopEdgeAutoScroll() {
        edgeScrollTimer?.invalidate()
        edgeScrollTimer = nil
    }
}

private final class ScrubDocumentView: NSView {
    weak var owner: TabScrubStripView?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        allowedTouchTypes = [.direct]
    }

    required init?(coder: NSCoder) { nil }

    override func touchesBegan(with event: NSEvent) {
        owner?.handleTouchesBegan(event)
    }

    override func touchesMoved(with event: NSEvent) {
        owner?.handleTouchesMoved(event)
    }

    override func touchesEnded(with event: NSEvent) {
        owner?.handleTouchesEndedOrCancelled(event)
    }

    override func touchesCancelled(with event: NSEvent) {
        owner?.handleTouchesEndedOrCancelled(event)
    }
}

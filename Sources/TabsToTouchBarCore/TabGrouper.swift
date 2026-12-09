import Foundation

public enum TabGrouper {
    public static let localFilesHostKey = "__local_files__"

    private static let ignoredPrefixes: [String] = [
        "chrome://newtab",
        "chrome://new-tab-page",
        "chrome-search://local-ntp",
        "edge://newtab",
        "brave://newtab",
        "arc://newtab",
        "vivaldi://newtab",
        "favorites://",
        "about:blank",
        "about:newtab"
    ]

    public static func isNewTabOrBlank(url rawURL: String) -> Bool {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.isEmpty {
            return true
        }
        return ignoredPrefixes.contains { trimmed.hasPrefix($0) }
    }

    /// Builds a normalized snapshot from raw browser tabs:
    /// - Ignores New Tab / Start Page tabs
    /// - Treats `file://` as a "Local Files" website
    /// - Groups by host (stripping only leading `www.`)
    /// - Sorts websites alphabetically by displayName
    /// - Keeps tabs in browser tab order
    public static func buildSnapshot(browser: BrowserKind, rawTabs: [RawBrowserTab]) -> WindowSnapshot {
        var filteredTabs: [BrowserTab] = []
        filteredTabs.reserveCapacity(rawTabs.count)

        var activeTabIndex: Int?
        var activeHostKey: String?

        for raw in rawTabs {
            if isNewTabOrBlank(url: raw.url) {
                continue
            }

            let classified = classify(url: raw.url, browser: browser)
            let rawTitle = raw.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let effectiveTitle: String
            if !rawTitle.isEmpty {
                effectiveTitle = rawTitle
            } else if classified.isLocalFile, let last = URL(string: raw.url)?.lastPathComponent, !last.isEmpty {
                effectiveTitle = last
            } else {
                effectiveTitle = classified.displayHost
            }

            let cleanTitle = stripSiteSuffix(from: effectiveTitle, displayHost: classified.displayHost)

            let tab = BrowserTab(
                index: raw.index,
                url: raw.url,
                title: effectiveTitle,
                cleanTitle: cleanTitle,
                hostKey: classified.hostKey,
                displayHost: classified.displayHost,
                faviconURL: classified.faviconURL,
                isActive: raw.isActive,
                isLocalFile: classified.isLocalFile
            )
            filteredTabs.append(tab)

            if raw.isActive {
                activeTabIndex = raw.index
                activeHostKey = classified.hostKey
            }
        }

        // Group tabs while preserving browser tab order inside each group
        var buckets: [String: [BrowserTab]] = [:]
        var meta: [String: (displayName: String, faviconURL: URL?, isLocalFile: Bool)] = [:]

        for tab in filteredTabs {
            buckets[tab.hostKey, default: []].append(tab)
            if meta[tab.hostKey] == nil {
                meta[tab.hostKey] = (tab.displayHost, tab.faviconURL, tab.isLocalFile)
            }
        }

        let websites: [WebsiteGroup] = buckets.compactMap { hostKey, tabs in
            guard let info = meta[hostKey] else { return nil }
            let hasActive = tabs.contains(where: \.isActive)
            return WebsiteGroup(
                hostKey: hostKey,
                displayName: info.displayName,
                faviconURL: info.faviconURL,
                tabs: tabs,
                hasActiveTab: hasActive,
                isLocalFile: info.isLocalFile
            )
        }
        .sorted { lhs, rhs in
            let cmp = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
            if cmp != .orderedSame {
                return cmp == .orderedAscending
            }
            return lhs.hostKey < rhs.hostKey
        }

        return WindowSnapshot(
            browser: browser,
            tabs: filteredTabs,
            websites: websites,
            activeTabIndex: activeTabIndex,
            activeHostKey: activeHostKey
        )
    }

    private struct ClassifiedURL {
        let hostKey: String
        let displayHost: String
        let faviconURL: URL?
        let isLocalFile: Bool
    }

    private static func classify(url rawURL: String, browser: BrowserKind) -> ClassifiedURL {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = URL(string: trimmed) else {
            return ClassifiedURL(
                hostKey: "__browser_\(browser.shortName.lowercased())__",
                displayHost: browser.shortName,
                faviconURL: nil,
                isLocalFile: false
            )
        }

        let scheme = (parsed.scheme ?? "").lowercased()
        if scheme == "file" {
            return ClassifiedURL(
                hostKey: localFilesHostKey,
                displayHost: "Local Files",
                faviconURL: nil,
                isLocalFile: true
            )
        }

        if (scheme == "http" || scheme == "https"), let rawHost = parsed.host, !rawHost.isEmpty {
            let lowered = rawHost.lowercased()
            let stripped = lowered.hasPrefix("www.") ? String(lowered.dropFirst(4)) : lowered
            let portSuffix: String
            if let port = parsed.port {
                portSuffix = ":\(port)"
            } else {
                portSuffix = ""
            }
            let hostWithPort = stripped + portSuffix
            let faviconURL = URL(string: "\(scheme)://\(rawHost)\(portSuffix)/favicon.ico")
            return ClassifiedURL(
                hostKey: hostWithPort,
                displayHost: hostWithPort,
                faviconURL: faviconURL,
                isLocalFile: false
            )
        }

        // Internal browser pages (e.g., chrome://settings, safari-resource://)
        return ClassifiedURL(
            hostKey: "__browser_\(browser.shortName.lowercased())__",
            displayHost: browser.shortName,
            faviconURL: nil,
            isLocalFile: false
        )
    }

    /// Strips redundant trailing site suffixes like " - YouTube", " · GitHub", " | Google Docs".
    public static func stripSiteSuffix(from title: String, displayHost: String) -> String {
        let separators = [" - ", " — ", " – ", " | ", " · ", " : "]
        let hostBase = displayHost
            .split(separator: ":")
            .first
            .map(String.init)?
            .split(separator: ".")
            .first
            .map { $0.lowercased() } ?? ""

        for sep in separators {
            guard let range = title.range(of: sep, options: .backwards) else { continue }
            let prefix = String(title[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let suffix = String(title[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !prefix.isEmpty, !suffix.isEmpty else { continue }

            let normalizedSuffix = suffix.lowercased().replacingOccurrences(of: " ", with: "")
            let normalizedHost = displayHost.lowercased()
            if normalizedSuffix == normalizedHost ||
                (!hostBase.isEmpty && hostBase.count >= 3 && normalizedSuffix.contains(hostBase)) {
                return prefix
            }
        }
        return title
    }
}

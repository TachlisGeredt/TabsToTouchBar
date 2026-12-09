import Foundation

public enum BrowserDialect: Equatable, Sendable {
    case chromium
    case safari
}

public enum BrowserKind: String, CaseIterable, Equatable, Sendable {
    case chrome = "com.google.Chrome"
    case chromeCanary = "com.google.Chrome.canary"
    case safari = "com.apple.Safari"
    case safariTechnologyPreview = "com.apple.SafariTechnologyPreview"
    case brave = "com.brave.Browser"
    case edge = "com.microsoft.edgemac"
    case arc = "company.thebrowser.Browser"
    case vivaldi = "com.vivaldi.Vivaldi"
    case chromium = "org.chromium.Chromium"

    public var bundleIdentifier: String { rawValue }

    public var displayName: String {
        switch self {
        case .chrome: return "Google Chrome"
        case .chromeCanary: return "Chrome Canary"
        case .safari: return "Safari"
        case .safariTechnologyPreview: return "Safari TP"
        case .brave: return "Brave"
        case .edge: return "Microsoft Edge"
        case .arc: return "Arc"
        case .vivaldi: return "Vivaldi"
        case .chromium: return "Chromium"
        }
    }

    public var shortName: String {
        switch self {
        case .chrome, .chromeCanary: return "Chrome"
        case .safari, .safariTechnologyPreview: return "Safari"
        case .brave: return "Brave"
        case .edge: return "Edge"
        case .arc: return "Arc"
        case .vivaldi: return "Vivaldi"
        case .chromium: return "Chromium"
        }
    }

    public var dialect: BrowserDialect {
        switch self {
        case .safari, .safariTechnologyPreview:
            return .safari
        default:
            return .chromium
        }
    }

    /// Name used in AppleScript `tell application "..."`
    public var appleScriptAppName: String {
        switch self {
        case .chrome: return "Google Chrome"
        case .chromeCanary: return "Google Chrome Canary"
        case .safari: return "Safari"
        case .safariTechnologyPreview: return "Safari Technology Preview"
        case .brave: return "Brave Browser"
        case .edge: return "Microsoft Edge"
        case .arc: return "Arc"
        case .vivaldi: return "Vivaldi"
        case .chromium: return "Chromium"
        }
    }
}

public struct RawBrowserTab: Equatable, Sendable {
    public let index: Int // 1-based index in the browser window
    public let url: String
    public let title: String
    public let isActive: Bool

    public init(index: Int, url: String, title: String, isActive: Bool) {
        self.index = index
        self.url = url
        self.title = title
        self.isActive = isActive
    }
}

public struct BrowserTab: Equatable, Identifiable, Sendable {
    public var id: Int { index }
    public let index: Int
    public let url: String
    public let title: String
    public let cleanTitle: String
    public let hostKey: String
    public let displayHost: String
    public let faviconURL: URL?
    public let isActive: Bool
    public let isLocalFile: Bool

    public init(
        index: Int,
        url: String,
        title: String,
        cleanTitle: String,
        hostKey: String,
        displayHost: String,
        faviconURL: URL?,
        isActive: Bool,
        isLocalFile: Bool
    ) {
        self.index = index
        self.url = url
        self.title = title
        self.cleanTitle = cleanTitle
        self.hostKey = hostKey
        self.displayHost = displayHost
        self.faviconURL = faviconURL
        self.isActive = isActive
        self.isLocalFile = isLocalFile
    }
}

public struct WebsiteGroup: Equatable, Identifiable, Sendable {
    public var id: String { hostKey }
    public let hostKey: String
    public let displayName: String
    public let faviconURL: URL?
    public let tabs: [BrowserTab]
    public let hasActiveTab: Bool
    public let isLocalFile: Bool

    public var tabCount: Int { tabs.count }

    public init(
        hostKey: String,
        displayName: String,
        faviconURL: URL?,
        tabs: [BrowserTab],
        hasActiveTab: Bool,
        isLocalFile: Bool
    ) {
        self.hostKey = hostKey
        self.displayName = displayName
        self.faviconURL = faviconURL
        self.tabs = tabs
        self.hasActiveTab = hasActiveTab
        self.isLocalFile = isLocalFile
    }
}

public struct WindowSnapshot: Equatable, Sendable {
    public let browser: BrowserKind
    public let tabs: [BrowserTab]
    public let websites: [WebsiteGroup]
    public let activeTabIndex: Int?
    public let activeHostKey: String?

    public init(
        browser: BrowserKind,
        tabs: [BrowserTab],
        websites: [WebsiteGroup],
        activeTabIndex: Int?,
        activeHostKey: String?
    ) {
        self.browser = browser
        self.tabs = tabs
        self.websites = websites
        self.activeTabIndex = activeTabIndex
        self.activeHostKey = activeHostKey
    }

    public static func empty(browser: BrowserKind) -> WindowSnapshot {
        WindowSnapshot(browser: browser, tabs: [], websites: [], activeTabIndex: nil, activeHostKey: nil)
    }
}

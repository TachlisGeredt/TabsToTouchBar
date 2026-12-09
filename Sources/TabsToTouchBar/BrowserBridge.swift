import Foundation
import OSAKit
import TabsToTouchBarCore

enum BrowserBridgeResult {
    case success(WindowSnapshot)
    case permissionDenied(BrowserKind)
    case failure(BrowserKind, String)
}

final class BrowserBridge {
    private enum ScriptKind: Hashable {
        case read(BrowserKind)
        case switchTab(BrowserKind)
        case closeTab(BrowserKind)
    }

    private let queue = DispatchQueue(label: "com.tabstotouchbar.osa", qos: .userInteractive)
    private var scriptCache: [ScriptKind: OSAScript] = [:]

    func fetchSnapshot(for browser: BrowserKind, completion: @escaping (BrowserBridgeResult) -> Void) {
        queue.async { [weak self] in
            guard let self else { return }
            let result = self.performFetch(for: browser)
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }

    func switchTab(in browser: BrowserKind, toIndex index: Int, completion: ((Bool) -> Void)? = nil) {
        queue.async { [weak self] in
            guard let self else { return }
            let ok = self.callHandler(
                kind: .switchTab(browser),
                handlerName: "switchTab",
                argument: index
            )
            if let completion {
                DispatchQueue.main.async {
                    completion(ok)
                }
            }
        }
    }

    func closeTab(in browser: BrowserKind, atIndex index: Int, completion: ((Bool) -> Void)? = nil) {
        queue.async { [weak self] in
            guard let self else { return }
            let ok = self.callHandler(
                kind: .closeTab(browser),
                handlerName: "closeTab",
                argument: index
            )
            if let completion {
                DispatchQueue.main.async {
                    completion(ok)
                }
            }
        }
    }

    // MARK: - Private

    private func performFetch(for browser: BrowserKind) -> BrowserBridgeResult {
        guard let script = compiledScript(for: .read(browser)) else {
            return .failure(browser, "Failed to compile AppleScript")
        }

        var errorDict: NSDictionary?
        guard let result = script.executeAndReturnError(&errorDict) else {
            let errorNumber = (errorDict?[OSAScriptErrorNumber] as? NSNumber)?.intValue ?? 0
            if errorNumber == -1743 {
                return .permissionDenied(browser)
            }
            let message = (errorDict?[OSAScriptErrorMessage] as? String) ?? "AppleScript error (\(errorNumber))"
            return .failure(browser, message)
        }

        // Result is {urlsList, titlesList, activeIndex}
        guard result.numberOfItems >= 3,
              let urlsDesc = result.atIndex(1),
              let titlesDesc = result.atIndex(2),
              let activeDesc = result.atIndex(3) else {
            return .success(.empty(browser: browser))
        }

        let count = urlsDesc.numberOfItems
        if count == 0 {
            return .success(.empty(browser: browser))
        }

        let activeIndex = Int(activeDesc.int32Value)
        var rawTabs: [RawBrowserTab] = []
        rawTabs.reserveCapacity(count)

        for i in 1...count {
            let url = urlsDesc.atIndex(i)?.stringValue ?? ""
            let title = titlesDesc.atIndex(i)?.stringValue ?? ""
            rawTabs.append(RawBrowserTab(
                index: i,
                url: url,
                title: title,
                isActive: (i == activeIndex)
            ))
        }

        let snapshot = TabGrouper.buildSnapshot(browser: browser, rawTabs: rawTabs)
        return .success(snapshot)
    }

    private func callHandler(kind: ScriptKind, handlerName: String, argument: Int) -> Bool {
        guard let script = compiledScript(for: kind) else { return false }

        let event = NSAppleEventDescriptor.appleEvent(
            withEventClass: AEEventClass(kASAppleScriptSuite),
            eventID: AEEventID(kASSubroutineEvent),
            targetDescriptor: NSAppleEventDescriptor.null(),
            returnID: AEReturnID(kAutoGenerateReturnID),
            transactionID: AETransactionID(kAnyTransactionID)
        )
        event.setParam(
            NSAppleEventDescriptor(string: handlerName),
            forKeyword: AEKeyword(keyASSubroutineName)
        )

        let params = NSAppleEventDescriptor.list()
        params.insert(NSAppleEventDescriptor(int32: Int32(argument)), at: 1)
        event.setParam(params, forKeyword: AEKeyword(keyDirectObject))

        var errorDict: NSDictionary?
        _ = script.executeAppleEvent(event, error: &errorDict)
        return errorDict == nil
    }

    private func compiledScript(for kind: ScriptKind) -> OSAScript? {
        if let cached = scriptCache[kind] {
            return cached
        }
        let source = scriptSource(for: kind)
        let script = OSAScript(source: source)
        var compileError: NSDictionary?
        guard script.compileAndReturnError(&compileError) else {
            return nil
        }
        scriptCache[kind] = script
        return script
    }

    private func scriptSource(for kind: ScriptKind) -> String {
        switch kind {
        case .read(let browser):
            let appName = browser.appleScriptAppName
            switch browser.dialect {
            case .chromium:
                return """
                tell application "\(appName)"
                    if (count of windows) is 0 then return {{}, {}, 0}
                    tell front window
                        return {URL of every tab, title of every tab, active tab index}
                    end tell
                end tell
                """
            case .safari:
                return """
                tell application "\(appName)"
                    if (count of windows) is 0 then return {{}, {}, 0}
                    tell front window
                        if (count of tabs) is 0 then return {{}, {}, 0}
                        set activeIdx to index of current tab
                        return {URL of every tab, name of every tab, activeIdx}
                    end tell
                end tell
                """
            }

        case .switchTab(let browser):
            let appName = browser.appleScriptAppName
            switch browser.dialect {
            case .chromium:
                return """
                on switchTab(tabIdx)
                    tell application "\(appName)"
                        if (count of windows) > 0 then
                            tell front window
                                if tabIdx >= 1 and tabIdx <= (count of tabs) then
                                    set active tab index to tabIdx
                                end if
                            end tell
                        end if
                    end tell
                end switchTab
                """
            case .safari:
                return """
                on switchTab(tabIdx)
                    tell application "\(appName)"
                        if (count of windows) > 0 then
                            tell front window
                                if tabIdx >= 1 and tabIdx <= (count of tabs) then
                                    set current tab to tab tabIdx
                                end if
                            end tell
                        end if
                    end tell
                end switchTab
                """
            }

        case .closeTab(let browser):
            let appName = browser.appleScriptAppName
            return """
            on closeTab(tabIdx)
                tell application "\(appName)"
                    if (count of windows) > 0 then
                        tell front window
                            if tabIdx >= 1 and tabIdx <= (count of tabs) then
                                close tab tabIdx
                            end if
                        end tell
                    end if
                end tell
            end closeTab
            """
        }
    }
}

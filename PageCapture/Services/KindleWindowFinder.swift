import AppKit
import ApplicationServices
import CoreGraphics

struct KindleWindowFinder {
    static let bundleIdentifiers = [
        "com.amazon.Lassen",
        "com.amazon.Kindle",
    ]

    func isKindleRunning() -> Bool {
        runningKindleApp() != nil
    }

    @discardableResult
    func launchKindleIfNeeded() -> Bool {
        if isKindleRunning() { return true }

        for bundleID in Self.bundleIdentifiers {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                let config = NSWorkspace.OpenConfiguration()
                config.activates = true
                NSWorkspace.shared.openApplication(at: url, configuration: config) { _, _ in }
                return true
            }
        }
        return false
    }

    func findWindows() -> [KindleWindow] {
        guard let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        let kindlePIDs = Set(runningKindleProcesses().map(\.processIdentifier))

        return infoList.compactMap { info -> KindleWindow? in
            guard
                let pid = info[kCGWindowOwnerPID as String] as? Int32,
                kindlePIDs.contains(pid),
                let layer = info[kCGWindowLayer as String] as? Int,
                layer == 0,
                let windowID = info[kCGWindowNumber as String] as? CGWindowID,
                let boundsDict = info[kCGWindowBounds as String] as? [String: CGFloat]
            else {
                return nil
            }

            let width = boundsDict["Width"] ?? 0
            let height = boundsDict["Height"] ?? 0
            guard width > 100, height > 100 else { return nil }

            let title = info[kCGWindowName as String] as? String
            let bounds = CGRect(
                x: boundsDict["X"] ?? 0,
                y: boundsDict["Y"] ?? 0,
                width: width,
                height: height
            )
            return KindleWindow(windowID: windowID, title: title, bounds: bounds)
        }
    }

    func resolveSingleWindow() throws -> KindleWindow {
        if !isKindleRunning() {
            throw KindleWindowError.notRunning
        }

        let windows = findWindows()
        switch windows.count {
        case 0:
            throw KindleWindowError.notFound
        case 1:
            return windows[0]
        default:
            throw KindleWindowError.multipleFound(count: windows.count)
        }
    }

    func activate(window: KindleWindow) {
        guard let app = runningKindleApp() else { return }
        app.activate(options: [.activateIgnoringOtherApps])

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &value)
        guard result == .success, let windows = value as? [AXUIElement] else { return }

        for axWindow in windows {
            var windowIDRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(axWindow, "AXWindowNumber" as CFString, &windowIDRef) == .success,
               let number = windowIDRef as? Int,
               CGWindowID(number) == window.windowID {
                AXUIElementPerformAction(axWindow, kAXRaiseAction as CFString)
                return
            }
        }
    }

    private func runningKindleApp() -> NSRunningApplication? {
        for bundleID in Self.bundleIdentifiers {
            if let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first {
                return app
            }
        }
        return nil
    }

    private func runningKindleProcesses() -> [NSRunningApplication] {
        Self.bundleIdentifiers.flatMap {
            NSRunningApplication.runningApplications(withBundleIdentifier: $0)
        }
    }
}

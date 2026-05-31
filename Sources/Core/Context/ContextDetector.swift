import AppKit
import ApplicationServices
import OSLog

protocol ContextDetecting {
    func detectCurrentContext() -> ContextSnapshot?
    func isAccessibilityGranted() -> Bool
    func requestAccessibilityPermission()
}

final class ContextDetector: ContextDetecting {
    private let logger = Logger(subsystem: "com.inputcontextrestore", category: "ContextDetector")

    func detectCurrentContext() -> ContextSnapshot? {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            logger.warning("No frontmost application")
            return nil
        }

        let bundleID = app.bundleIdentifier ?? "unknown"
        let appName = app.localizedName ?? "Unknown"
        let pid = app.processIdentifier

        var windowTitle: String? = nil

        if isAccessibilityGranted() {
            windowTitle = readFocusedWindowTitle(pid: pid)
        }

        let normalizedTitle = ContextKey.normalizeTitle(windowTitle)
        let key = ContextKey(bundleID: bundleID, windowTitle: normalizedTitle)

        return ContextSnapshot(
            bundleID: bundleID,
            appName: appName,
            processID: pid,
            windowTitle: windowTitle,
            key: key,
            capturedAt: Date()
        )
    }

    func isAccessibilityGranted() -> Bool {
        AXIsProcessTrusted()
    }

    func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    private func readFocusedWindowTitle(pid: pid_t) -> String? {
        let appElement = AXUIElementCreateApplication(pid)

        var windowValue: CFTypeRef?
        let windowResult = AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &windowValue)

        guard windowResult == .success, let window = windowValue else {
            logger.debug("Cannot read focused window for pid \(pid): \(windowResult.rawValue)")
            return nil
        }

        var titleValue: CFTypeRef?
        let titleResult = AXUIElementCopyAttributeValue(window as! AXUIElement, kAXTitleAttribute as CFString, &titleValue)

        guard titleResult == .success, let title = titleValue as? String else {
            return nil
        }

        return title
    }
}

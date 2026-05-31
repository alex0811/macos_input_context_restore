import ApplicationServices
import OSLog

final class AccessibilityFocusObserver {
    private let logger = Logger(subsystem: "com.inputcontextrestore", category: "AXFocus")
    private var observer: AXObserver?
    private var observedPID: pid_t?
    var onFocusChanged: (() -> Void)?

    func observe(pid: pid_t) {
        stop()

        var axObserver: AXObserver?
        let result = AXObserverCreate(pid, axCallback, &axObserver)
        guard result == .success, let axObserver else {
            logger.warning("Failed to create AXObserver for pid \(pid): \(result.rawValue)")
            return
        }

        self.observer = axObserver
        self.observedPID = pid

        let appElement = AXUIElementCreateApplication(pid)
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        AXObserverAddNotification(axObserver, appElement, kAXFocusedWindowChangedNotification as CFString, selfPtr)
        AXObserverAddNotification(axObserver, appElement, kAXFocusedUIElementChangedNotification as CFString, selfPtr)

        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(axObserver), .defaultMode)
        logger.debug("Observing AX focus for pid \(pid)")
    }

    func stop() {
        if let observer, let pid = observedPID {
            let appElement = AXUIElementCreateApplication(pid)
            AXObserverRemoveNotification(observer, appElement, kAXFocusedWindowChangedNotification as CFString)
            AXObserverRemoveNotification(observer, appElement, kAXFocusedUIElementChangedNotification as CFString)
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        }
        observer = nil
        observedPID = nil
    }
}

private func axCallback(
    observer: AXObserver,
    element: AXUIElement,
    notification: CFString,
    refcon: UnsafeMutableRawPointer?
) {
    guard let refcon else { return }
    let obj = Unmanaged<AccessibilityFocusObserver>.fromOpaque(refcon).takeUnretainedValue()
    DispatchQueue.main.async {
        obj.onFocusChanged?()
    }
}

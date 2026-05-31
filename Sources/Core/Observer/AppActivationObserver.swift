import AppKit
import OSLog

final class AppActivationObserver {
    private let logger = Logger(subsystem: "com.inputcontextrestore", category: "AppActivation")
    private var observation: NSObjectProtocol?
    var onAppActivated: ((NSRunningApplication) -> Void)?

    func start() {
        observation = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            self?.logger.debug("App activated: \(app.bundleIdentifier ?? "unknown")")
            self?.onAppActivated?(app)
        }
    }

    func stop() {
        if let observation {
            NSWorkspace.shared.notificationCenter.removeObserver(observation)
        }
        observation = nil
    }
}

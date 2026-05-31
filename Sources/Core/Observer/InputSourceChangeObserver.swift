import AppKit
import OSLog

final class InputSourceChangeObserver {
    private let logger = Logger(subsystem: "com.inputcontextrestore", category: "InputSourceChange")
    private var observation: NSObjectProtocol?
    private var rimeObservation: NSObjectProtocol?
    var onInputSourceChanged: (() -> Void)?
    var onRIMEAsciiModeChanged: ((_ isAscii: Bool) -> Void)?

    func start() {
        observation = NotificationCenter.default.addObserver(
            forName: NSTextInputContext.keyboardSelectionDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.logger.debug("Input source changed")
            self?.onInputSourceChanged?()
        }

        rimeObservation = DistributedNotificationCenter.default().addObserver(
            forName: .init("SquirrelAsciiModeChanged"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            // B1: stock Squirrel doesn't broadcast this, but if user installs
            // a patched version it will work automatically.
            // Otherwise, Shift heuristic in KeyboardEventMonitor handles detection.
            let isAscii = (notification.userInfo?["ascii_mode"] as? Bool) ?? false
            self?.logger.debug("RIME ascii_mode: \(isAscii)")
            self?.onRIMEAsciiModeChanged?(isAscii)
        }
    }

    func stop() {
        if let observation {
            NotificationCenter.default.removeObserver(observation)
        }
        if let rimeObservation {
            DistributedNotificationCenter.default().removeObserver(rimeObservation)
        }
        observation = nil
        rimeObservation = nil
    }
}

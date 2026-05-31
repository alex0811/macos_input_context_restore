import AppKit
import OSLog

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBarController: MenuBarController?
    private var coordinator: ContextRestoreCoordinator?
    private let logger = Logger(subsystem: "com.inputcontextrestore", category: "AppDelegate")

    func applicationDidFinishLaunching(_ notification: Notification) {
        logger.info("App launched")

        let trusted = AXIsProcessTrusted()
        logger.info("Accessibility permission: \(trusted)")
        if !trusted {
            logger.warning("CGEventTap will NOT work without accessibility permission")
        }

        let coord = ContextRestoreCoordinator()
        coordinator = coord
        menuBarController = MenuBarController(coordinator: coord)
        coord.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator?.stop()
    }
}

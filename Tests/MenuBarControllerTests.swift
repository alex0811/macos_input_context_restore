import AppKit
import XCTest
@testable import InputContextRestore

@MainActor
final class MenuBarControllerTests: XCTestCase {

    func testStatusItemDoesNotUseKeyboardIcon() throws {
        let controller = MenuBarController(coordinator: ContextRestoreCoordinator())
        let statusItem = try XCTUnwrap(Mirror(reflecting: controller).descendant("statusItem") as? NSStatusItem)

        XCTAssertNil(statusItem.button?.image)
    }
}

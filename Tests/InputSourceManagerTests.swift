import XCTest
@testable import InputContextRestore

final class InputSourceManagerTests: XCTestCase {

    let manager = InputSourceManager()

    func testCurrentInputSourceIDIsNotNil() {
        let id = manager.currentInputSourceID()
        XCTAssertNotNil(id, "Should be able to read current input source")
    }

    func testAvailableInputSourcesNotEmpty() {
        let sources = manager.availableInputSources()
        XCTAssertFalse(sources.isEmpty, "Should have at least one input source")
    }

    func testAvailableInputSourcesHaveIDs() {
        let sources = manager.availableInputSources()
        for source in sources {
            XCTAssertFalse(source.id.isEmpty)
            XCTAssertFalse(source.localizedName.isEmpty)
        }
    }

    func testCurrentInputSourceExistsInAvailable() {
        guard let currentID = manager.currentInputSourceID() else {
            XCTFail("No current input source")
            return
        }
        XCTAssertTrue(manager.inputSourceExists(id: currentID))
    }

    func testNonExistentInputSourceDoesNotExist() {
        XCTAssertFalse(manager.inputSourceExists(id: "com.nonexistent.fake.input.source"))
    }

    func testSelectNonExistentInputSourceReturnsFalse() {
        let result = manager.selectInputSource(id: "com.nonexistent.fake.input.source")
        XCTAssertFalse(result)
    }
}

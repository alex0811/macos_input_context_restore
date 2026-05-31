import XCTest
@testable import InputContextRestore

final class ContextKeyTests: XCTestCase {

    func testNilTitleBecomesAppMarker() {
        XCTAssertEqual(ContextKey.normalizeTitle(nil), "__app__")
    }

    func testEmptyTitleBecomesAppMarker() {
        XCTAssertEqual(ContextKey.normalizeTitle(""), "__app__")
        XCTAssertEqual(ContextKey.normalizeTitle("   "), "__app__")
    }

    func testTrimsWhitespace() {
        XCTAssertEqual(ContextKey.normalizeTitle("  hello  "), "hello")
    }

    func testCollapsesConsecutiveWhitespace() {
        XCTAssertEqual(ContextKey.normalizeTitle("a   b\t\tc"), "a b c")
    }

    func testTruncatesLongTitle() {
        let long = String(repeating: "x", count: 200)
        let result = ContextKey.normalizeTitle(long)
        XCTAssertEqual(result.count, 120)
    }

    func testRawValue() {
        let key = ContextKey(bundleID: "com.apple.Xcode", windowTitle: "MyProject")
        XCTAssertEqual(key.rawValue, "com.apple.Xcode::MyProject")
    }

    func testEquality() {
        let a = ContextKey(bundleID: "com.app", windowTitle: "win")
        let b = ContextKey(bundleID: "com.app", windowTitle: "win")
        XCTAssertEqual(a, b)
    }

    func testInequality() {
        let a = ContextKey(bundleID: "com.app", windowTitle: "win1")
        let b = ContextKey(bundleID: "com.app", windowTitle: "win2")
        XCTAssertNotEqual(a, b)
    }
}

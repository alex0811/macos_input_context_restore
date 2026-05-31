import XCTest
@testable import InputContextRestore

final class RuleEngineTests: XCTestCase {
    let engine = RuleEngine()

    func makeContext(bundleID: String = "com.test", windowTitle: String = "Win") -> ContextSnapshot {
        ContextSnapshot(
            bundleID: bundleID,
            appName: "Test",
            processID: 1,
            windowTitle: windowTitle,
            key: ContextKey(bundleID: bundleID, windowTitle: windowTitle),
            capturedAt: Date()
        )
    }

    func testBlacklistedAppReturnsNoOp() {
        let ctx = makeContext(bundleID: "com.blocked")
        var state = StoredState()
        state.disabledBundleIDs = ["com.blocked"]
        let result = engine.decision(for: ctx, storedState: state, availableInputSourceIDs: ["abc"])
        XCTAssertEqual(result, .noOp(reason: "App is blacklisted"))
    }

    func testHistoryMatchReturnsRestore() {
        let ctx = makeContext()
        var state = StoredState()
        state.contextStates["com.test::Win"] = StoredContextState(
            inputSourceID: "com.apple.keylayout.ABC",
            appName: "Test", windowTitle: "Win", updatedAt: Date()
        )
        let result = engine.decision(for: ctx, storedState: state, availableInputSourceIDs: ["com.apple.keylayout.ABC"])
        XCTAssertEqual(result, .restore(inputSourceID: "com.apple.keylayout.ABC", reason: "History for com.test::Win"))
    }

    func testHistoryUnavailableReturnsNoOp() {
        let ctx = makeContext()
        var state = StoredState()
        state.contextStates["com.test::Win"] = StoredContextState(
            inputSourceID: "com.gone", appName: "Test", windowTitle: "Win", updatedAt: Date()
        )
        let result = engine.decision(for: ctx, storedState: state, availableInputSourceIDs: ["com.apple.keylayout.ABC"])
        if case .noOp = result { } else { XCTFail("Expected noOp") }
    }

    func testAppDefaultRuleFallback() {
        let ctx = makeContext(bundleID: "com.apple.dt.Xcode")
        var state = StoredState()
        state.appRules["com.apple.dt.Xcode"] = "com.apple.keylayout.ABC"
        let result = engine.decision(for: ctx, storedState: state, availableInputSourceIDs: ["com.apple.keylayout.ABC"])
        XCTAssertEqual(result, .restore(inputSourceID: "com.apple.keylayout.ABC", reason: "App default rule for com.apple.dt.Xcode"))
    }

    func testNoRuleReturnsNoOp() {
        let ctx = makeContext()
        let state = StoredState()
        let result = engine.decision(for: ctx, storedState: state, availableInputSourceIDs: ["abc"])
        XCTAssertEqual(result, .noOp(reason: "No rule matched"))
    }
}

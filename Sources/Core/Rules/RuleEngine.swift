import Foundation

enum RestoreDecision: Equatable {
    case restore(inputSourceID: String, reason: String)
    case noOp(reason: String)
}

protocol RuleEvaluating {
    func decision(
        for context: ContextSnapshot,
        storedState: StoredState,
        availableInputSourceIDs: Set<String>
    ) -> RestoreDecision
}

final class RuleEngine: RuleEvaluating {
    func decision(
        for context: ContextSnapshot,
        storedState: StoredState,
        availableInputSourceIDs: Set<String>
    ) -> RestoreDecision {
        if storedState.disabledBundleIDs.contains(context.bundleID) {
            return .noOp(reason: "App is blacklisted")
        }

        if let stored = storedState.contextStates[context.key.rawValue] {
            if availableInputSourceIDs.contains(stored.inputSourceID) {
                return .restore(inputSourceID: stored.inputSourceID, reason: "History for \(context.key.rawValue)")
            } else {
                return .noOp(reason: "Stored input source \(stored.inputSourceID) no longer available")
            }
        }

        if storedState.isDefaultRuleEnabled, let appDefault = storedState.appRules[context.bundleID] {
            if availableInputSourceIDs.contains(appDefault) {
                return .restore(inputSourceID: appDefault, reason: "App default rule for \(context.bundleID)")
            }
        }

        return .noOp(reason: "No rule matched")
    }
}

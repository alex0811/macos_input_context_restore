import Foundation
import OSLog

struct StoredContextState: Codable {
    let inputSourceID: String
    let appName: String
    let windowTitle: String
    let updatedAt: Date
}

struct StoredState: Codable {
    var version: Int = 1
    var contextStates: [String: StoredContextState] = [:]
    var appRules: [String: String] = [:]
    var disabledBundleIDs: Set<String> = []
    var isRestoreEnabled: Bool = true
    var isDefaultRuleEnabled: Bool = true
}

protocol StateStoring {
    var state: StoredState { get set }
    func save()
}

final class StateStore: StateStoring {
    private let logger = Logger(subsystem: "com.inputcontextrestore", category: "StateStore")
    private let key = "InputContextRestoreState"
    private let saveDebouncer: Debouncer

    var state: StoredState

    init() {
        saveDebouncer = Debouncer(delay: 0.5)
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(StoredState.self, from: data) {
            state = decoded
            logger.info("Loaded state with \(decoded.contextStates.count) contexts")
        } else {
            state = StoredState()
        }
    }

    func save() {
        saveDebouncer.schedule { [weak self] in
            self?.flush()
        }
    }

    func flush() {
        guard let data = try? JSONEncoder().encode(state) else { return }
        UserDefaults.standard.set(data, forKey: key)
        logger.debug("State flushed to UserDefaults")
    }
}

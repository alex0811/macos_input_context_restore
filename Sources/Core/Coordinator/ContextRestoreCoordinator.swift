import AppKit
import OSLog

enum ContextChangeReason {
    case appActivated
    case windowFocusChanged
}

final class ContextRestoreCoordinator {
    private let logger = Logger(subsystem: "com.inputcontextrestore", category: "Coordinator")

    private let contextDetector: ContextDetector
    private let inputSourceManager: InputSourceManager
    private let stateStore: StateStore
    private let ruleEngine: RuleEngine

    private let appObserver = AppActivationObserver()
    private let focusObserver = AccessibilityFocusObserver()
    private let inputSourceObserver = InputSourceChangeObserver()
    private let keyboardMonitor = KeyboardEventMonitor()
    private let debouncer: Debouncer

    private var currentContext: ContextSnapshot?
    private var lastObservedInputSourceID: String?
    private var restoreInProgress = false
    private var selfWasActivated = false
    private(set) var isRIMEAsciiMode = false

    private let selfBundleID = Bundle.main.bundleIdentifier ?? "com.inputcontextrestore"

    var onStateChanged: (() -> Void)?

    init(
        contextDetector: ContextDetector = ContextDetector(),
        inputSourceManager: InputSourceManager = InputSourceManager(),
        stateStore: StateStore = StateStore(),
        ruleEngine: RuleEngine = RuleEngine(),
        debounceDelay: TimeInterval = 0.15
    ) {
        self.contextDetector = contextDetector
        self.inputSourceManager = inputSourceManager
        self.stateStore = stateStore
        self.ruleEngine = ruleEngine
        self.debouncer = Debouncer(delay: debounceDelay)
    }

    func start() {
        lastObservedInputSourceID = inputSourceManager.currentInputSourceID()
        currentContext = contextDetector.detectCurrentContext()

        appObserver.onAppActivated = { [weak self] app in
            guard let self else { return }
            if app.bundleIdentifier == self.selfBundleID {
                self.selfWasActivated = true
                return
            }
            self.focusObserver.observe(pid: app.processIdentifier)
            self.handlePotentialContextChange(reason: .appActivated)
        }

        focusObserver.onFocusChanged = { [weak self] in
            self?.handlePotentialContextChange(reason: .windowFocusChanged)
        }

        inputSourceObserver.onInputSourceChanged = { [weak self] in
            self?.handleInputSourceChanged()
        }

        inputSourceObserver.onRIMEAsciiModeChanged = { [weak self] isAscii in
            self?.isRIMEAsciiMode = isAscii
            self?.onStateChanged?()
        }

        keyboardMonitor.onShiftToggle = { [weak self] in
            self?.handleShiftToggle()
        }

        appObserver.start()
        inputSourceObserver.start()
        keyboardMonitor.start()

        if let app = NSWorkspace.shared.frontmostApplication,
           contextDetector.isAccessibilityGranted() {
            focusObserver.observe(pid: app.processIdentifier)
        }

        logger.info("Coordinator started")
    }

    func stop() {
        appObserver.stop()
        focusObserver.stop()
        inputSourceObserver.stop()
        keyboardMonitor.stop()
        debouncer.cancel()
        stateStore.flush()
        logger.info("Coordinator stopped")
    }

    var isEnabled: Bool {
        get { stateStore.state.isRestoreEnabled }
        set {
            stateStore.state.isRestoreEnabled = newValue
            stateStore.save()
        }
    }

    var isDefaultRuleEnabled: Bool {
        get { stateStore.state.isDefaultRuleEnabled }
        set {
            stateStore.state.isDefaultRuleEnabled = newValue
            stateStore.save()
        }
    }

    func resetCurrentContextState() {
        guard let context = currentContext else { return }
        stateStore.state.contextStates.removeValue(forKey: context.key.rawValue)
        stateStore.save()
        logger.info("Reset state for \(context.key.rawValue)")
        onStateChanged?()
    }

    var storedContextCount: Int {
        stateStore.state.contextStates.count
    }

    var currentContextDescription: String {
        guard let ctx = currentContext else { return "None" }
        return "\(ctx.appName) / \(ctx.windowTitle ?? "__app__")"
    }

    var currentInputSourceIDDescription: String {
        lastObservedInputSourceID ?? "Unknown"
    }

    var lastRestoreDescription: String?

    // MARK: - Event Handlers

    private func handlePotentialContextChange(reason: ContextChangeReason) {
        debouncer.schedule { [weak self] in
            self?.processContextChange(reason: reason)
        }
    }

    private func processContextChange(reason: ContextChangeReason) {
        guard let newContext = contextDetector.detectCurrentContext() else { return }
        guard newContext.bundleID != selfBundleID else { return }

        if let current = currentContext, current.key == newContext.key, !selfWasActivated {
            onStateChanged?()
            return
        }

        selfWasActivated = false

        if stateStore.state.isRestoreEnabled {
            saveCurrentContext()
        }

        currentContext = newContext

        guard stateStore.state.isRestoreEnabled else {
            EventLog.shared.append(LogEntry(
                timestamp: Date(),
                context: "\(newContext.appName)/\(newContext.windowTitle ?? "__app__")",
                inputSource: inputSourceManager.currentInputSourceID() ?? "unknown",
                result: "disabled", detail: "自动恢复已关闭"))
            onStateChanged?()
            return
        }

        let availableIDs = Set(inputSourceManager.availableInputSources().map(\.id))
        let decision = ruleEngine.decision(
            for: newContext,
            storedState: stateStore.state,
            availableInputSourceIDs: availableIDs
        )

        let contextDesc = "\(newContext.appName)/\(newContext.windowTitle ?? "__app__")"

        switch decision {
        case .restore(let targetID, let reason):
            let currentID = inputSourceManager.currentInputSourceID()
            guard targetID != currentID else {
                logger.debug("Already on target input source")
                let result = reason.contains("History") ? "history_hit" : "rule_hit"
                EventLog.shared.append(LogEntry(
                    timestamp: Date(), context: contextDesc,
                    inputSource: targetID, result: "already_active",
                    detail: "\(result), 已是当前输入法"))
                return
            }

            restoreInProgress = true
            let success = inputSourceManager.selectInputSource(id: targetID)
            logger.info("Restore \(targetID) for \(newContext.key.rawValue): \(success ? "OK" : "FAIL") (\(reason))")
            lastRestoreDescription = "\(newContext.key.rawValue) -> \(targetID)"

            let result = reason.contains("History") ? "history_hit" : "rule_hit"
            EventLog.shared.append(LogEntry(
                timestamp: Date(), context: contextDesc,
                inputSource: targetID, result: result,
                detail: reason))

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.lastObservedInputSourceID = self?.inputSourceManager.currentInputSourceID()
                self?.restoreInProgress = false
            }

        case .noOp(let reason):
            logger.debug("No restore: \(reason)")
            let result = reason.contains("blacklist") ? "blacklisted" : "no_match"
            EventLog.shared.append(LogEntry(
                timestamp: Date(), context: contextDesc,
                inputSource: inputSourceManager.currentInputSourceID() ?? "unknown",
                result: result, detail: reason))
        }

        onStateChanged?()
    }

    private func handleInputSourceChanged() {
        guard let newID = inputSourceManager.currentInputSourceID() else { return }

        if restoreInProgress {
            lastObservedInputSourceID = newID
            return
        }

        lastObservedInputSourceID = newID

        if !newID.lowercased().contains("rime") {
            isRIMEAsciiMode = false
        }

        if let context = currentContext {
            stateStore.state.contextStates[context.key.rawValue] = StoredContextState(
                inputSourceID: newID,
                appName: context.appName,
                windowTitle: context.windowTitle ?? "__app__",
                updatedAt: Date()
            )
            stateStore.save()
            logger.debug("Saved \(newID) for \(context.key.rawValue)")
        }

        onStateChanged?()
    }

    private func handleShiftToggle() {
        logger.debug("handleShiftToggle called, sourceID=\(self.lastObservedInputSourceID ?? "nil")")
        guard let sourceID = lastObservedInputSourceID, sourceID.lowercased().contains("rime") else {
            logger.debug("handleShiftToggle: guard failed, not rime input source")
            return
        }
        isRIMEAsciiMode.toggle()
        onStateChanged?()
    }

    private func saveCurrentContext() {
        guard let context = currentContext, let inputSourceID = lastObservedInputSourceID else { return }

        stateStore.state.contextStates[context.key.rawValue] = StoredContextState(
            inputSourceID: inputSourceID,
            appName: context.appName,
            windowTitle: context.windowTitle ?? "__app__",
            updatedAt: Date()
        )
        stateStore.save()
    }
}

import SwiftUI
import Combine

final class DashboardViewModel: ObservableObject {
    @Published var currentContext: String = "None"
    @Published var currentInputSource: String = "Unknown"
    @Published var lastRestore: String = "无"
    @Published var storedCount: Int = 0
    @Published var accessibilityStatus: String = "未知"

    @Published var isEnabled: Bool = true {
        didSet { coordinator?.isEnabled = isEnabled }
    }
    @Published var isDefaultRuleEnabled: Bool = true {
        didSet { coordinator?.isDefaultRuleEnabled = isDefaultRuleEnabled }
    }

    private weak var coordinator: ContextRestoreCoordinator?

    func bind(to coordinator: ContextRestoreCoordinator) {
        self.coordinator = coordinator
        isEnabled = coordinator.isEnabled
        isDefaultRuleEnabled = coordinator.isDefaultRuleEnabled
        refresh()
    }

    func refresh() {
        guard let coordinator else { return }
        objectWillChange.send()
        currentContext = coordinator.currentContextDescription
        currentInputSource = coordinator.currentInputSourceIDDescription
        lastRestore = coordinator.lastRestoreDescription ?? "无"
        storedCount = coordinator.storedContextCount
        accessibilityStatus = ContextDetector().isAccessibilityGranted() ? "已授权" : "未授权"
    }

    func resetCurrentContext() {
        coordinator?.resetCurrentContextState()
        refresh()
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

import AppKit
import SwiftUI

final class DashboardWindowController {
    private var window: NSPanel?
    private let viewModel: DashboardViewModel

    init(viewModel: DashboardViewModel) {
        self.viewModel = viewModel
    }

    var isVisible: Bool {
        window?.isVisible ?? false
    }

    func toggle() {
        if let window, window.isVisible {
            window.orderOut(nil)
        } else {
            show()
        }
    }

    func show() {
        if window == nil {
            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 280, height: 340),
                styleMask: [.titled, .closable, .nonactivatingPanel, .utilityWindow],
                backing: .buffered,
                defer: false
            )
            panel.title = "InputContextRestore"
            panel.isFloatingPanel = true
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.isReleasedWhenClosed = false
            panel.contentView = NSHostingView(rootView: DashboardView(viewModel: viewModel))

            // Position at top-right
            if let screen = NSScreen.main {
                let screenFrame = screen.visibleFrame
                let x = screenFrame.maxX - 296
                let y = screenFrame.maxY - 356
                panel.setFrameOrigin(NSPoint(x: x, y: y))
            }

            window = panel
        }

        viewModel.refresh()
        window?.orderFront(nil)
    }
}

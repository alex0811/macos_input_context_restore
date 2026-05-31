import AppKit

final class ActionMenuItemView: NSView {
    private let onTap: () -> Void
    private let label: NSTextField
    private var trackingArea: NSTrackingArea?
    private var isHighlighted = false

    init(title: String, onTap: @escaping () -> Void) {
        self.onTap = onTap

        label = NSTextField(labelWithString: title)
        label.font = NSFont.menuFont(ofSize: 14)

        super.init(frame: NSRect(x: 0, y: 0, width: 250, height: 22))

        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: 22),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInActiveApp],
            owner: self
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        isHighlighted = true
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        isHighlighted = false
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        if isHighlighted {
            NSColor.selectedContentBackgroundColor.setFill()
            NSBezierPath.fill(bounds)
            label.textColor = .white
        } else {
            label.textColor = .labelColor
        }
    }

    override func mouseUp(with event: NSEvent) {
        onTap()

        let original = label.stringValue
        label.stringValue = "\(original) ✔︎"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            self?.label.stringValue = original
        }

        isHighlighted = false
        needsDisplay = true
    }
}

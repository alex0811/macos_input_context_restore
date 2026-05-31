import AppKit

final class ToggleMenuItemView: NSView {
    private let onTap: () -> Void
    private let label: NSTextField
    private let checkmark: NSTextField
    private var isOn: Bool
    private var trackingArea: NSTrackingArea?
    private var isHighlighted = false

    init(title: String, isOn: Bool, onTap: @escaping () -> Void) {
        self.onTap = onTap
        self.isOn = isOn

        checkmark = NSTextField(labelWithString: isOn ? "✓" : "")
        checkmark.font = NSFont.menuFont(ofSize: 14)
        checkmark.alignment = .center

        label = NSTextField(labelWithString: title)
        label.font = NSFont.menuFont(ofSize: 14)

        super.init(frame: NSRect(x: 0, y: 0, width: 250, height: 22))

        checkmark.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false

        addSubview(checkmark)
        addSubview(label)

        NSLayoutConstraint.activate([
            checkmark.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            checkmark.widthAnchor.constraint(equalToConstant: 16),
            checkmark.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(equalTo: checkmark.trailingAnchor, constant: 4),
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
            checkmark.textColor = .white
        } else {
            label.textColor = .labelColor
            checkmark.textColor = .labelColor
        }
    }

    override func mouseUp(with event: NSEvent) {
        isOn.toggle()
        checkmark.stringValue = isOn ? "✓" : ""
        isHighlighted = false
        needsDisplay = true
        onTap()
    }
}

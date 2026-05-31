import Cocoa
import OSLog

final class KeyboardEventMonitor {
    private let logger = Logger(subsystem: "com.inputcontextrestore", category: "KeyboardMonitor")
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var shiftDownAlone = false

    var onShiftToggle: (() -> Void)?

    func start() {
        let mask: CGEventMask = (1 << CGEventType.flagsChanged.rawValue) | (1 << CGEventType.keyDown.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon = refcon else { return Unmanaged.passUnretained(event) }
                let monitor = Unmanaged<KeyboardEventMonitor>.fromOpaque(refcon).takeUnretainedValue()
                monitor.handleEvent(type: type, event: event)
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            logger.error("Failed to create event tap - accessibility permission required")
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(nil, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        logger.info("Keyboard event monitor started")
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let source = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            }
        }
        eventTap = nil
        runLoopSource = nil
    }

    private func handleEvent(type: CGEventType, event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            logger.warning("Event tap disabled by system (type=\(type.rawValue)), re-enabling")
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return
        }

        logger.debug("RAW event: type=\(type.rawValue) flags=\(event.flags.rawValue)")

        if type == .flagsChanged {
            let flags = event.flags
            let shiftPressed = flags.contains(.maskShift)
            let otherModifiers = flags.intersection([.maskControl, .maskAlternate, .maskCommand])

            logger.debug("flagsChanged: shift=\(shiftPressed) otherMods=\(otherModifiers.rawValue) shiftDownAlone=\(self.shiftDownAlone)")

            if shiftPressed && otherModifiers.isEmpty {
                shiftDownAlone = true
            } else if !shiftPressed && shiftDownAlone {
                shiftDownAlone = false
                logger.info("Shift toggle detected")
                DispatchQueue.main.async { [weak self] in
                    self?.onShiftToggle?()
                }
            } else {
                shiftDownAlone = false
            }
        } else if type == .keyDown {
            shiftDownAlone = false
        }
    }
}

import Carbon
import Foundation

protocol InputSourceManaging {
    func currentInputSourceID() -> String?
    func availableInputSources() -> [InputSource]
    func selectInputSource(id: String) -> Bool
    func inputSourceExists(id: String) -> Bool
}

final class InputSourceManager: InputSourceManaging {

    func currentInputSourceID() -> String? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return nil
        }
        return stringProperty(source, kTISPropertyInputSourceID)
    }

    func availableInputSources() -> [InputSource] {
        let conditions: CFDictionary = [
            kTISPropertyInputSourceIsSelectCapable as String: true
        ] as CFDictionary

        guard let cfSources = TISCreateInputSourceList(conditions, false)?.takeRetainedValue() as? [TISInputSource] else {
            return []
        }

        return cfSources.compactMap { source in
            guard let id = stringProperty(source, kTISPropertyInputSourceID),
                  let name = stringProperty(source, kTISPropertyLocalizedName) else {
                return nil
            }

            let isEnabled = boolProperty(source, kTISPropertyInputSourceIsEnabled)
            let categoryRaw = stringProperty(source, kTISPropertyInputSourceCategory) ?? ""
            let category = InputSource.Category(rawValue: categoryRaw) ?? .unknown

            return InputSource(
                id: id,
                localizedName: name,
                isEnabled: isEnabled,
                category: category
            )
        }
    }

    func selectInputSource(id: String) -> Bool {
        let conditions: CFDictionary = [
            kTISPropertyInputSourceID as String: id
        ] as CFDictionary

        guard let cfSources = TISCreateInputSourceList(conditions, false)?.takeRetainedValue() as? [TISInputSource],
              let source = cfSources.first else {
            return false
        }

        let status = TISSelectInputSource(source)
        return status == noErr
    }

    func inputSourceExists(id: String) -> Bool {
        let conditions: CFDictionary = [
            kTISPropertyInputSourceID as String: id,
            kTISPropertyInputSourceIsSelectCapable as String: true,
        ] as CFDictionary

        guard let cfSources = TISCreateInputSourceList(conditions, false)?.takeRetainedValue() as? [TISInputSource] else {
            return false
        }

        return !cfSources.isEmpty
    }

    // MARK: - Private

    private func stringProperty(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let raw = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
    }

    private func boolProperty(_ source: TISInputSource, _ key: CFString) -> Bool {
        guard let raw = TISGetInputSourceProperty(source, key) else { return false }
        return Unmanaged<CFBoolean>.fromOpaque(raw).takeUnretainedValue() == kCFBooleanTrue
    }
}

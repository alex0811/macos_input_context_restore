import Foundation

struct ContextKey: Hashable, Codable {
    let bundleID: String
    let windowTitle: String

    var rawValue: String {
        "\(bundleID)::\(windowTitle)"
    }

    static func normalizeTitle(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "__app__" }

        var result = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        result = result.replacingOccurrences(
            of: "\\s+",
            with: " ",
            options: .regularExpression
        )

        if result.isEmpty { return "__app__" }

        if result.count > 120 {
            result = String(result.prefix(120))
        }

        return result
    }
}

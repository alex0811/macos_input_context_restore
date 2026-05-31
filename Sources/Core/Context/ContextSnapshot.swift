import Foundation

struct ContextSnapshot: Equatable, Codable {
    let bundleID: String
    let appName: String
    let processID: Int32
    let windowTitle: String?
    let key: ContextKey
    let capturedAt: Date
}

import Foundation

struct LogEntry: Codable {
    let timestamp: Date
    let context: String
    let inputSource: String
    let result: String // "history_hit", "rule_hit", "no_match", "blacklisted", "already_active", "disabled"
    let detail: String

    var formattedTime: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: timestamp)
    }

    var summary: String {
        "[\(formattedTime)] \(context) → \(inputSource) (\(result))"
    }
}

final class EventLog {
    static let shared = EventLog()

    private let maxEntries = 200
    private let fileURL: URL
    private(set) var entries: [LogEntry] = []

    private init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("InputContextRestore", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("event_log.json")
        load()
    }

    func append(_ entry: LogEntry) {
        entries.append(entry)
        if entries.count > maxEntries {
            entries.removeFirst(entries.count - maxEntries)
        }
        save()
    }

    func clear() {
        entries.removeAll()
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([LogEntry].self, from: data) else { return }
        entries = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

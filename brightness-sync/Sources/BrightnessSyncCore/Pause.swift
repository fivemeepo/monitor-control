import Foundation

/// The next occurrence of `hour`:00 strictly after `after`.
public func nextMorning(after: Date, hour: Int = 6, calendar: Calendar = .current) -> Date {
    calendar.nextDate(
        after: after,
        matching: DateComponents(hour: hour, minute: 0, second: 0),
        matchingPolicy: .nextTime
    ) ?? after.addingTimeInterval(12 * 3600)
}

/// Pause state stored as a single ISO 8601 timestamp ("paused until").
public enum PauseFile {
    private static func formatter() -> ISO8601DateFormatter { ISO8601DateFormatter() }

    public static func read(_ url: URL) -> Date? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return formatter().date(from: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    public static func write(_ date: Date, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try (formatter().string(from: date) + "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    public static func clear(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    /// Paused only if the file holds a valid timestamp later than `now`.
    public static func isPaused(_ url: URL, now: Date = Date()) -> Bool {
        guard let until = read(url) else { return false }
        return until > now
    }
}

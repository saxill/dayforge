import Foundation

/// How many habits you finished on each day. Only real data goes in: one number per day, written whenever your
/// habits change. The streak heatmap in the app and on the Home Screen both read it.
enum HabitDayLog {
    private static let key = "habitDayLog"
    private static let legacyKey = "dayforge.habitDayLog"

    private static func dayKey(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private static var log: [String: Int] {
        get {
            if let stored = DayforgeWidgetStorage.read([String: Int]?.self, key: key, fallback: nil) { return stored }
            // Written by an earlier version in UserDefaults: carry it over.
            return UserDefaults.standard.dictionary(forKey: legacyKey) as? [String: Int] ?? [:]
        }
        set { DayforgeWidgetStorage.write(newValue, key: key) }
    }

    /// Every recorded day, keyed "yyyy-MM-dd". The whole history is kept: it is a few bytes a day.
    static var all: [String: Int] { log }

    static func record(_ done: Int, on date: Date = Date()) {
        var current = log
        current[dayKey(date)] = done
        log = current
    }

    /// Adds days from the cloud. A day already known keeps the larger count.
    static func merge(_ incoming: [String: Int]?) {
        guard let incoming, !incoming.isEmpty else { return }
        var current = log
        for (day, count) in incoming { current[day] = max(current[day] ?? 0, count) }
        log = current
    }

    static func counts() -> [Date: Int] {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        var out: [Date: Int] = [:]
        for (day, count) in log { if let date = formatter.date(from: day) { out[date] = count } }
        return out
    }

    /// Days in a row, ending today or yesterday, with at least one habit finished.
    static func currentStreak(now: Date = Date()) -> Int {
        let calendar = Calendar.current
        let data = log
        var day = calendar.startOfDay(for: now)
        if (data[dayKey(day)] ?? 0) == 0, let yesterday = calendar.date(byAdding: .day, value: -1, to: day) { day = yesterday }
        var streak = 0
        while (data[dayKey(day)] ?? 0) > 0 {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }
}

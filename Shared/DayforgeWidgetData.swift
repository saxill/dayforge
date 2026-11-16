import Foundation

// These snapshots deliberately use only Codable value types. The widget extension can read them safely
// from the App Group without importing AppState, FocusTimer, Theme, or any other app-only type.

enum DayforgeDayKey {
    static var today: String { key(for: Date()) }

    static func key(for date: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }
}

enum FocusWidgetPhase: String, Codable, Hashable {
    case idle
    case running
    case paused
    case finished

    var title: String {
        switch self {
        case .idle: return "Ready"
        case .running: return "In focus"
        case .paused: return "Paused"
        case .finished: return "Complete"
        }
    }
}

struct FocusWidgetSnapshot: Codable, Equatable {
    var remainingSeconds: Int
    var totalSeconds: Int
    var phase: FocusWidgetPhase
    var status: String

    static let empty = FocusWidgetSnapshot(remainingSeconds: 25 * 60,
                                           totalSeconds: 25 * 60,
                                           phase: .idle,
                                           status: "Ready when you are")

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return min(1, max(0, Double(totalSeconds - remainingSeconds) / Double(totalSeconds)))
    }

    var clockText: String {
        let seconds = max(0, remainingSeconds)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

struct HabitWidgetItem: Codable, Equatable, Identifiable {
    var id: String
    var title: String
    var detail: String
    var icon: String
    var accent: String
    var streak: Int
    var isDone: Bool
}

struct HabitsWidgetSnapshot: Codable, Equatable {
    var completed: Int
    var total: Int
    var items: [HabitWidgetItem]
    /// The day the ticks belong to ("yyyy-MM-dd"). Older snapshots have none.
    var day: String? = nil

    static let empty = HabitsWidgetSnapshot(completed: 0, total: 0, items: [])

    var progress: Double {
        total == 0 ? 0 : min(1, max(0, Double(completed) / Double(total)))
    }

    /// The snapshot as it should read on `date`: ticks saved on an earlier day are cleared,
    /// so the widget starts fresh at midnight even if the app hasn't been opened.
    func asOf(_ date: Date) -> HabitsWidgetSnapshot {
        guard let day, day != DayforgeDayKey.key(for: date) else { return self }
        var fresh = self
        fresh.items = items.map { item in
            var item = item
            item.isDone = false
            return item
        }
        fresh.completed = 0
        fresh.day = DayforgeDayKey.key(for: date)
        return fresh
    }
}

struct AlarmWidgetSnapshot: Codable, Equatable {
    var hour: Int
    var minute: Int
    var label: String
    var repeatText: String
    var isOn: Bool

    static let empty = AlarmWidgetSnapshot(hour: 6, minute: 30, label: "Wake-up", repeatText: "Every day", isOn: false)

    var clockText: String {
        let h = hour % 12 == 0 ? 12 : hour % 12
        return String(format: "%d:%02d", h, minute)
    }

    var periodText: String { hour < 12 ? "AM" : "PM" }

    func countdownText(from now: Date = Date(), calendar: Calendar = .current) -> String {
        guard isOn else { return "Off" }
        guard let next = AlarmTiming.nextFire(hour: hour, minute: minute, repeatText: repeatText,
                                              after: now, calendar: calendar) else { return "On" }
        return AlarmTiming.countdownText(to: next, from: now)
    }
}

/// When the alarm next rings, honouring its repeat days. Shared by the app and the widget.
enum AlarmTiming {
    /// Calendar weekdays (1 is Sunday) the alarm rings on. "Once" rings on the next matching day.
    static func weekdays(forRepeatText repeatText: String) -> Set<Int> {
        switch repeatText.lowercased() {
        case "mon to fri", "weekdays": return [2, 3, 4, 5, 6]
        case "weekends": return [1, 7]
        default: return Set(1...7)
        }
    }

    static func nextFire(hour: Int, minute: Int, repeatText: String,
                         after now: Date = Date(), calendar: Calendar = .current) -> Date? {
        let days = weekdays(forRepeatText: repeatText)
        let today = calendar.startOfDay(for: now)
        for offset in 0...7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  days.contains(calendar.component(.weekday, from: day)),
                  let fire = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  fire > now else { continue }
            return fire
        }
        return nil
    }

    /// "Rings in 7h 12m", or "Rings Mon 6:30" style when it's more than a day away.
    static func countdownText(to fire: Date, from now: Date) -> String {
        let minutes = max(1, Int(fire.timeIntervalSince(now) / 60))
        if minutes >= 24 * 60 {
            return "Rings \(fire.formatted(.dateTime.weekday(.abbreviated).hour().minute()))"
        }
        let hours = minutes / 60
        let remainder = minutes % 60
        if hours == 0 { return "Rings in \(remainder)m" }
        return "Rings in \(hours)h \(remainder)m"
    }
}

struct AIBriefWidgetSnapshot: Codable, Equatable {
    var tag: String
    var title: String
    var summary: String
    var minutes: Int
    var icon: String
    /// The article the widget shows, so a tap can open it. Nil in snapshots saved before this existed.
    var articleID: String? = nil

    static let empty = AIBriefWidgetSnapshot(tag: "Daily brief",
                                              title: "A useful idea for today",
                                              summary: "Open Dayforge for a short, curated read.",
                                              minutes: 3,
                                              icon: "sparkles")
}

struct BrainTrainingWidgetSnapshot: Codable, Equatable {
    var dailyDate: String?
    var dailyScore: Int?
    var dailyStreak: Int
    var bestSprint: Int?
    var bestMarathon: Int?
    var rounds: Int

    static let empty = BrainTrainingWidgetSnapshot(dailyDate: nil,
                                                    dailyScore: nil,
                                                    dailyStreak: 0,
                                                    bestSprint: nil,
                                                    bestMarathon: nil,
                                                    rounds: 0)

    var playedDailyToday: Bool { dailyDate == DayforgeDayKey.today }

    /// The Daily streak as of today: it only survives if the last Daily was today or yesterday.
    var currentDailyStreak: Int {
        guard let dailyDate else { return 0 }
        let calendar = Calendar(identifier: .gregorian)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: Date()))
            .map { DayforgeDayKey.key(for: $0, calendar: calendar) }
        return dailyDate == DayforgeDayKey.today || dailyDate == yesterday ? dailyStreak : 0
    }

    var dailyStatus: String {
        guard playedDailyToday, let dailyScore else { return "Daily ready" }
        return "Daily \(dailyScore)/15"
    }
}

private enum DayforgeWidgetStorage {
    static let defaults = UserDefaults(suiteName: "group.com.omnirush.dayforge") ?? .standard

    static func read<Value: Decodable>(_ type: Value.Type, key: String, fallback: Value) -> Value {
        guard let data = defaults.data(forKey: key),
              let value = try? JSONDecoder().decode(type, from: data) else { return fallback }
        return value
    }

    static func write<Value: Encodable>(_ value: Value, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}

enum FocusWidgetStore {
    static var snapshot: FocusWidgetSnapshot {
        get { DayforgeWidgetStorage.read(FocusWidgetSnapshot.self, key: "focusWidgetSnapshot", fallback: .empty) }
        set { DayforgeWidgetStorage.write(newValue, key: "focusWidgetSnapshot") }
    }
}

enum HabitsWidgetStore {
    static var snapshot: HabitsWidgetSnapshot {
        get { DayforgeWidgetStorage.read(HabitsWidgetSnapshot.self, key: "habitsWidgetSnapshot", fallback: .empty) }
        set { DayforgeWidgetStorage.write(newValue, key: "habitsWidgetSnapshot") }
    }
}

enum AlarmWidgetStore {
    static var snapshot: AlarmWidgetSnapshot {
        get { DayforgeWidgetStorage.read(AlarmWidgetSnapshot.self, key: "alarmWidgetSnapshot", fallback: .empty) }
        set { DayforgeWidgetStorage.write(newValue, key: "alarmWidgetSnapshot") }
    }
}

enum AIBriefWidgetStore {
    static var snapshot: AIBriefWidgetSnapshot {
        DayforgeNewsStore.snapshot.widgetSnapshot
    }
}

enum BrainTrainingWidgetStore {
    static var snapshot: BrainTrainingWidgetSnapshot {
        get { DayforgeWidgetStorage.read(BrainTrainingWidgetSnapshot.self, key: "brainTrainingWidgetSnapshot", fallback: .empty) }
        set { DayforgeWidgetStorage.write(newValue, key: "brainTrainingWidgetSnapshot") }
    }
}

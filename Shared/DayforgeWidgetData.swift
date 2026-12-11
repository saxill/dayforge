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
    var target: Int = 1
    var count: Int = 0
    var unit: String = ""

    var isCounter: Bool { target > 1 }
}

extension HabitWidgetItem {
    enum CodingKeys: String, CodingKey { case id, title, detail, icon, accent, streak, isDone, target, count, unit }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), title: try c.decode(String.self, forKey: .title),
                  detail: try c.decode(String.self, forKey: .detail), icon: try c.decode(String.self, forKey: .icon),
                  accent: try c.decode(String.self, forKey: .accent), streak: try c.decode(Int.self, forKey: .streak),
                  isDone: try c.decode(Bool.self, forKey: .isDone),
                  target: try c.decodeIfPresent(Int.self, forKey: .target) ?? 1,
                  count: try c.decodeIfPresent(Int.self, forKey: .count) ?? 0,
                  unit: try c.decodeIfPresent(String.self, forKey: .unit) ?? "")
    }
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
            item.count = 0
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

/// Widget data lives in small files inside the App Group container, not in UserDefaults. UserDefaults caches
/// per process, so a count written by one widget tap could be read back stale by another widget's refresh.
/// A file is read fresh every time, which is what keeps the Habits and Water widgets showing the same number.
enum DayforgeWidgetStorage {
    static let groupID = "group.com.omnirush.dayforge"
    static let defaults = UserDefaults(suiteName: groupID) ?? .standard

    private static func url(for key: String) -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)?.appendingPathComponent("\(key).json")
    }

    static func readData(key: String) -> Data? {
        if let url = url(for: key), let data = try? Data(contentsOf: url) { return data }
        return defaults.data(forKey: key) // data written by an older version
    }

    static func writeData(_ data: Data, key: String) {
        if let url = url(for: key) { try? data.write(to: url, options: .atomic) } else { defaults.set(data, forKey: key) }
    }

    static func removeData(key: String) {
        if let url = url(for: key) { try? FileManager.default.removeItem(at: url) }
        defaults.removeObject(forKey: key)
    }

    static func read<Value: Decodable>(_ type: Value.Type, key: String, fallback: Value) -> Value {
        guard let data = readData(key: key),
              let value = try? JSONDecoder().decode(type, from: data) else { return fallback }
        return value
    }

    static func write<Value: Encodable>(_ value: Value, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        writeData(data, key: key)
    }
}

enum FocusWidgetStore {
    static var snapshot: FocusWidgetSnapshot {
        get { DayforgeWidgetStorage.read(FocusWidgetSnapshot.self, key: "focusWidgetSnapshot", fallback: .empty) }
        set { DayforgeWidgetStorage.write(newValue, key: "focusWidgetSnapshot") }
    }
}

enum HabitsWidgetStore {
    /// The counter habit you changed most recently. The Water widget shows this one, so it always follows the
    /// habit you are actually counting, even when you have more than one counter.
    static var lastCounterID: String? {
        get { DayforgeWidgetStorage.read(String?.self, key: "lastCounterHabitID", fallback: nil) }
        set { DayforgeWidgetStorage.write(newValue, key: "lastCounterHabitID") }
    }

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

import Foundation

struct Habit: Identifiable, Hashable, Codable {
    let id: String
    var title: String
    var detail: String
    var icon: String
    var accent: Accent
    /// Worked out from `doneDays`; stored so the widget and older saves can read it.
    var streak: Int
    /// Whether today is in `doneDays`; stored for the same reason.
    var isDone: Bool
    /// Days this habit was completed, as "yyyy-MM-dd" keys, oldest first.
    var doneDays: [String] = []
    /// Counter habits (water, pages): done once `count` reaches `target`. A target of 1 is a plain tick.
    var target: Int = 1
    var count: Int = 0
    var unit: String = ""

    var isCounter: Bool { target > 1 }
    var countText: String { unit.isEmpty ? "\(count)/\(target)" : "\(count)/\(target) \(unit)" }

    /// About a year of history: enough for streaks and the week strip, small enough to sync.
    static let historyLimit = 400

    private enum CodingKeys: String, CodingKey {
        case id, title, detail, icon, accent, streak, isDone, doneDays, target, count, unit
    }
}

extension Habit {
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        title = try values.decode(String.self, forKey: .title)
        detail = try values.decode(String.self, forKey: .detail)
        icon = try values.decode(String.self, forKey: .icon)
        accent = try values.decode(Accent.self, forKey: .accent)
        streak = try values.decode(Int.self, forKey: .streak)
        isDone = try values.decode(Bool.self, forKey: .isDone)
        if let days = try values.decodeIfPresent([String].self, forKey: .doneDays) {
            doneDays = days
        } else {
            // Saves from before history existed only knew "done" and a streak count.
            doneDays = HabitHistory.migratedDays(isDone: isDone, streak: streak)
        }
        // Saves from before counters existed (on the phone or in the cloud) are plain ticks.
        target = try values.decodeIfPresent(Int.self, forKey: .target) ?? 1
        count = try values.decodeIfPresent(Int.self, forKey: .count) ?? 0
        unit = try values.decodeIfPresent(String.self, forKey: .unit) ?? ""
    }

    /// Lines `isDone` and `streak` up with the history for the given day.
    mutating func refresh(on date: Date = Date(), calendar: Calendar = HabitHistory.calendar) {
        isDone = doneDays.contains(HabitHistory.key(for: date, calendar: calendar))
        streak = HabitHistory.streak(doneDays: doneDays, on: date, calendar: calendar)
    }

    mutating func setDone(_ done: Bool, on date: Date = Date(), calendar: Calendar = HabitHistory.calendar) {
        let key = HabitHistory.key(for: date, calendar: calendar)
        if done {
            if !doneDays.contains(key) {
                doneDays.append(key)
                doneDays.sort()
            }
        } else {
            doneDays.removeAll { $0 == key }
        }
        if doneDays.count > Self.historyLimit {
            doneDays.removeFirst(doneDays.count - Self.historyLimit)
        }
        refresh(on: date, calendar: calendar)
    }

    var streakText: String {
        switch streak {
        case 0: return "No streak yet"
        case 1: return "1 day streak"
        default: return "\(streak) day streak"
        }
    }
}

/// Day arithmetic for habit history. Keys use the same "yyyy-MM-dd" format as the rest of the app.
enum HabitHistory {
    /// Gregorian like every other day key in the app, but in the phone's time zone and with its first weekday.
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        calendar.firstWeekday = Calendar.current.firstWeekday
        return calendar
    }

    static func key(for date: Date, calendar: Calendar = HabitHistory.calendar) -> String {
        DayforgeDayKey.key(for: date, calendar: calendar)
    }

    /// The key for the day `daysBefore` days earlier than `date` (1 is yesterday).
    static func key(for date: Date, daysBefore: Int, calendar: Calendar = HabitHistory.calendar) -> String {
        let day = calendar.date(byAdding: .day, value: -daysBefore, to: calendar.startOfDay(for: date)) ?? date
        return key(for: day, calendar: calendar)
    }

    /// Consecutive completed days ending today. An unfinished today doesn't break the streak until it's over.
    static func streak(doneDays: [String], on date: Date = Date(), calendar: Calendar = HabitHistory.calendar) -> Int {
        let done = Set(doneDays)
        var day = calendar.startOfDay(for: date)
        if !done.contains(key(for: day, calendar: calendar)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = yesterday
        }
        var count = 0
        while done.contains(key(for: day, calendar: calendar)) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    /// The seven days of the week containing `date`, in the calendar's own week order.
    static func week(containing date: Date = Date(), calendar: Calendar = HabitHistory.calendar) -> [Date] {
        guard let start = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return [] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// Rebuilds history for a habit saved before `doneDays` existed: today if it was ticked,
    /// plus enough earlier days to keep its streak.
    static func migratedDays(isDone: Bool, streak: Int, on date: Date = Date(), calendar: Calendar = HabitHistory.calendar) -> [String] {
        let today = calendar.startOfDay(for: date)
        let count = max(streak, isDone ? 1 : 0)
        guard count > 0 else { return [] }
        let lastDay = isDone ? 0 : -1
        return (0..<min(count, Habit.historyLimit)).reversed().compactMap { back in
            calendar.date(byAdding: .day, value: lastDay - back, to: today).map { key(for: $0, calendar: calendar) }
        }
    }
}

struct Alarm: Hashable, Codable {
    var hour: Int
    var minute: Int
    var label: String
    var repeatText: String
    var isOn: Bool

    /// "6:30" style text without the day period.
    var clockText: String {
        let h = hour % 12 == 0 ? 12 : hour % 12
        return String(format: "%d:%02d", h, minute)
    }

    var periodText: String { hour < 12 ? "AM" : "PM" }

    var spokenTime: String { "\(clockText) \(periodText)" }

    /// "Rings in 7h 12m" for the next occurrence on one of its repeat days, or "Off".
    func countdownText(from now: Date = Date(), calendar: Calendar = .current) -> String {
        guard isOn else { return "Off" }
        guard let next = nextFire(after: now, calendar: calendar) else { return "On" }
        return AlarmTiming.countdownText(to: next, from: now)
    }

    func nextFire(after now: Date = Date(), calendar: Calendar = .current) -> Date? {
        AlarmTiming.nextFire(hour: hour, minute: minute, repeatText: repeatText, after: now, calendar: calendar)
    }
}

enum AlarmRepeatOption: String, CaseIterable, Identifiable, Hashable {
    case everyDay
    case weekdays
    case weekends
    case once

    var id: String { rawValue }

    var title: String {
        switch self {
        case .everyDay: return "Every day"
        case .weekdays: return "Weekdays"
        case .weekends: return "Weekends"
        case .once: return "Once"
        }
    }

    init(repeatText: String) {
        switch repeatText.lowercased() {
        case "mon to fri", "weekdays": self = .weekdays
        case "weekends": self = .weekends
        case "once": self = .once
        default: self = .everyDay
        }
    }
}

enum ExpenseCategory: String, CaseIterable, Identifiable, Hashable, Codable {
    case food, transport, home, fun, health, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: return "Food"
        case .transport: return "Transport"
        case .home: return "Home"
        case .fun: return "Fun"
        case .health: return "Health"
        case .other: return "Other"
        }
    }

    var icon: String {
        switch self {
        case .food: return "fork.knife"
        case .transport: return "tram.fill"
        case .home: return "house.fill"
        case .fun: return "popcorn.fill"
        case .health: return "cross.case.fill"
        case .other: return "ellipsis.circle.fill"
        }
    }

    var accent: Accent {
        switch self {
        case .food: return .clay
        case .transport: return .blue
        case .home: return .moss
        case .fun: return .yellow
        case .health: return .moss
        case .other: return .blue
        }
    }
}

struct Expense: Identifiable, Hashable, Codable {
    let id: UUID
    var amount: Double
    var category: ExpenseCategory
    var note: String
    var date: Date

    init(id: UUID = UUID(), amount: Double, category: ExpenseCategory, note: String = "", date: Date = Date()) {
        self.id = id
        self.amount = amount
        self.category = category
        self.note = note
        self.date = date
    }
}

struct AIArticle: Identifiable, Hashable {
    let id: String
    var tag: String
    var title: String
    var summary: String
    var keyPoints: [String] = []
    var paragraphs: [String]
    var minutes: Int
    var accent: Accent
    var icon: String
    var sourceURL: URL? = nil
    var sourceName: String? = nil
    /// Set for live stories: where the full article lives.
    var url: String? = nil
    var isLive: Bool = false
    var summarisedByAI: Bool = false
    var published: Date? = nil
    /// Who wrote the summary: "nim", "workers-ai" or "feed" (the publisher's own text).
    var engine: String? = nil

    var hasInAppBrief: Bool {
        !summary.isEmpty
    }
}

extension AIArticle {
    init(newsArticle: DayforgeNewsArticle) {
        self.init(id: newsArticle.id,
                   tag: newsArticle.tag,
                   title: newsArticle.title,
                   summary: newsArticle.summary,
                   keyPoints: newsArticle.keyPoints,
                   // Older builds saved menus and banners along with the story; drop them here too.
                   paragraphs: DayforgeNewsHTMLParser.cleanParagraphs(newsArticle.paragraphs),
                  minutes: newsArticle.minutes,
                  accent: Accent(rawValue: newsArticle.accent) ?? .blue,
                  icon: newsArticle.icon,
                  sourceURL: newsArticle.sourceURL.flatMap(URL.init(string:)),
                  sourceName: newsArticle.sourceName)
    }

    var newsArticle: DayforgeNewsArticle {
        DayforgeNewsArticle(id: id,
                            tag: tag,
                            title: title,
                            brief: hasInAppBrief ? DayforgeNewsBrief(summary: summary, keyPoints: keyPoints) : nil,
                            paragraphs: paragraphs,
                            minutes: minutes,
                            accent: accent.rawValue,
                            icon: icon,
                            sourceURL: sourceURL?.absoluteString ?? url,
                            sourceName: sourceName ?? tag)
    }
}

enum MangaArtStyle: String, CaseIterable, Hashable {
    case lanternHollow, tideAndTinder, quietRail, glassOrchard, emberParade, paperMoon
}

struct Manga: Identifiable, Hashable {
    let id: String
    var title: String
    var author: String
    var genre: String
    /// Latest chapter number. Fractional for extras, e.g. 170.5.
    var chapters: Double
    var status: String
    var blurb: String
    var chapterTitles: [String]
    var art: MangaArtStyle
    /// Set for series that came from a backup: the real cover image and where it was tracked.
    var coverData: Data? = nil
    var source: String? = nil
    var addedAt: Date? = nil
    var latestAt: Date? = nil
    /// This series' own page on its source site, when the backup had enough to build it.
    var pageURL: String? = nil

    var isImported: Bool { source != nil }
}

/// "21" for whole chapters, "170.5" for extras.
func chapterText(_ value: Double) -> String {
    value.rounded() == value ? String(Int(value)) : String(value)
}

enum LibraryStatus: String, CaseIterable, Identifiable, Hashable {
    case reading, planned, completed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .reading: return "Reading"
        case .planned: return "Plan to read"
        case .completed: return "Completed"
        }
    }

    var icon: String {
        switch self {
        case .reading: return "book.fill"
        case .planned: return "bookmark.fill"
        case .completed: return "checkmark.seal.fill"
        }
    }

    var accent: Accent {
        switch self {
        case .reading: return .clay
        case .planned: return .blue
        case .completed: return .moss
        }
    }
}

struct ChapterUpdate: Identifiable, Hashable {
    var id: String { "\(mangaID)-\(chapter)" }
    var mangaID: String
    var chapter: Double
    var title: String
    var hoursAgo: Int
    /// The real update time for imported series.
    var date: Date? = nil
}

/// A PDF or CBZ you added to a series. `stored` is the file name inside the app's Files folder.
struct LocalChapter: Identifiable, Hashable, Codable {
    var id: String
    var name: String
    var stored: String

    var isPDF: Bool { stored.lowercased().hasSuffix(".pdf") }
}

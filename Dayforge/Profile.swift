import Foundation

/// The cards on Today that can be switched off or reordered. The greeting header always stays on top.
enum TodaySection: String, CaseIterable, Codable, Identifiable {
    case pulse, streak, partner, shortcuts, habits, alarm, spending, brain, news

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pulse: return "Pulse"
        case .partner: return "Partner status"
        case .shortcuts: return "Shortcuts"
        case .habits: return "Habits"
        case .alarm: return "Alarm"
        case .spending: return "Spending"
        case .brain: return "Brain training"
        case .news: return "AI news"
        case .streak: return "Habit streak"
        }
    }

    /// One line shown under the name in the customize screen.
    var blurb: String {
        switch self {
        case .pulse: return "Your daily score and the next thing to do"
        case .partner: return "How your paired partner's day is going"
        case .shortcuts: return "Focus, Habits, Expense and Alarm buttons"
        case .habits: return "Today's checklist, week strip and history"
        case .alarm: return "Wake-up time and what rings next"
        case .spending: return "This month against your budget"
        case .brain: return "Daily drills and your best scores"
        case .news: return "One curated AI story"
        case .streak: return "Your habit streak as a year of squares"
        }
    }

    var icon: String {
        switch self {
        case .pulse: return "waveform.path.ecg"
        case .partner: return "person.2.fill"
        case .shortcuts: return "square.grid.2x2.fill"
        case .habits: return "checkmark.circle.fill"
        case .alarm: return "alarm.fill"
        case .spending: return "creditcard.fill"
        case .brain: return "brain.head.profile"
        case .news: return "newspaper.fill"
        case .streak: return "square.grid.3x3.fill"
        }
    }
}

/// Everything you can customise about the app. Saved on the phone and synced with the account.
struct Profile: Codable, Equatable {
    var name = ""
    var theme: ThemePreset = .moss
    /// Profile photo (a small JPEG), synced with the account.
    var avatarData: Data?
    var hiddenSections: Set<TodaySection> = []
    /// The order of the cards on Today. Sections missing from a saved order (added later) slot in by their default place.
    var sectionOrder: [TodaySection] = TodaySection.allCases

    func shows(_ section: TodaySection) -> Bool { !hiddenSections.contains(section) }

    /// Every section exactly once, in the saved order. A section the save has never seen (added by a later build)
    /// goes after the section that precedes it in the default order, not at the very bottom where it would be missed.
    var orderedSections: [TodaySection] {
        var seen = Set<TodaySection>()
        var result = sectionOrder.filter { seen.insert($0).inserted }
        for (index, section) in TodaySection.allCases.enumerated() where !seen.contains(section) {
            let earlier = TodaySection.allCases[..<index].last { result.contains($0) }
            let position = earlier.flatMap { result.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
            result.insert(section, at: position)
        }
        return result
    }

    init() {}

    // Written by hand so saves from before `sectionOrder` existed (and from the account) still load, and so
    // a theme or card that a different build named differently cannot make the whole save unreadable:
    // one unknown value used to throw, and the app then started empty and lost the photo with it.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        name = (try? values.decodeIfPresent(String.self, forKey: .name)) ?? ""
        let themeName = (try? values.decodeIfPresent(String.self, forKey: .theme)) ?? nil
        theme = themeName.flatMap { ThemePreset(rawValue: $0) } ?? .moss
        avatarData = (try? values.decodeIfPresent(Data.self, forKey: .avatarData)) ?? nil
        let hidden = (try? values.decodeIfPresent([String].self, forKey: .hiddenSections)) ?? nil
        hiddenSections = Set((hidden ?? []).compactMap { TodaySection(rawValue: $0) })
        let order = (try? values.decodeIfPresent([String].self, forKey: .sectionOrder)) ?? nil
        sectionOrder = order.map { $0.compactMap { TodaySection(rawValue: $0) } } ?? TodaySection.allCases
    }
}

struct Account: Codable, Equatable {
    var email: String
    var name: String
}

enum SyncState: Equatable {
    case signedOut
    case idle
    case syncing
    case failed(String)
}

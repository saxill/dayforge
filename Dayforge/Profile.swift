import Foundation

/// The cards on Today that can be switched off or reordered. The greeting header always stays on top.
enum TodaySection: String, CaseIterable, Codable, Identifiable {
    case pulse, partner, shortcuts, habits, alarm, spending, brain, news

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
    /// The order of the cards on Today. Sections missing from a saved order (added later) go at the end.
    var sectionOrder: [TodaySection] = TodaySection.allCases

    func shows(_ section: TodaySection) -> Bool { !hiddenSections.contains(section) }

    /// Every section exactly once, in the saved order.
    var orderedSections: [TodaySection] {
        var seen = Set<TodaySection>()
        let saved = sectionOrder.filter { seen.insert($0).inserted }
        return saved + TodaySection.allCases.filter { !seen.contains($0) }
    }

    init() {}

    // Written by hand so saves from before `sectionOrder` existed (and from the account) still load.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
        theme = try values.decodeIfPresent(ThemePreset.self, forKey: .theme) ?? .moss
        avatarData = try values.decodeIfPresent(Data.self, forKey: .avatarData)
        hiddenSections = try values.decodeIfPresent(Set<TodaySection>.self, forKey: .hiddenSections) ?? []
        sectionOrder = try values.decodeIfPresent([TodaySection].self, forKey: .sectionOrder) ?? TodaySection.allCases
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

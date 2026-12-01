import SwiftUI

/// Habits finished per day (SwiftPieces "Activity Heatmap").
struct StreakCard: View {
    @EnvironmentObject private var app: AppState

    /// Shows how many activities there were instead of "No activity".
    static var messages: ActivityHeatmap.Messages {
        let total = HabitDayLog.counts().values.reduce(0, +)
        return ActivityHeatmap.Messages(title: "Habits", empty: "\(total) \(total == 1 ? "activity" : "activities")", noActivity: "0 activity")
    }

    static func valueText(_ value: Double) -> String {
        let n = Int(value)
        return "\(n) \(n == 1 ? "activity" : "activities")"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Habit streak", trailing: "\(HabitDayLog.currentStreak()) day\(HabitDayLog.currentStreak() == 1 ? "" : "s")")
            ActivityHeatmap(HabitDayLog.counts(), messages: Self.messages, valueLabel: Self.valueText)
                .accessibilityLabel("Habits finished per day")
            Text("A darker square means more habits finished that day. Only real days are shown.")
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(Theme.inkSoft)
        }
        .id("\(app.habitsDone)-\(app.habitLogVersion)")
        .dayCard()
    }
}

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

/// Brain-training rounds per day, the same grid as the habit streak.
struct BrainStreakCard: View {
    @EnvironmentObject private var app: AppState

    var body: some View {
        let streak = BrainDayLog.currentStreak()
        let total = BrainDayLog.counts().values.reduce(0, +)
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Brain training streak", trailing: "\(streak) day\(streak == 1 ? "" : "s")")
            ActivityHeatmap(BrainDayLog.counts(),
                            messages: ActivityHeatmap.Messages(title: "Brain training", empty: "\(total) \(total == 1 ? "round" : "rounds")", noActivity: "0 rounds"),
                            valueLabel: { "\(Int($0)) \(Int($0) == 1 ? "round" : "rounds")" })
                .accessibilityLabel("Brain training rounds per day")
            Text("Each round of a drill counts for the day. It fills in from your next round.")
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(Theme.inkSoft)
        }
        .id("\(app.drillRounds)-\(app.habitLogVersion)")
        .dayCard()
    }
}

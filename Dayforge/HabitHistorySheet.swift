import SwiftUI

/// How consistent each habit and each day has been, back through the saved history.
struct HabitHistorySheet: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedDay: Date?

    private let weeksShown = 12
    private var calendar: Calendar { HabitHistory.calendar }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    summary
                    grid
                    if let day = selectedDay { dayDetail(day) }
                    perHabit
                }
                .padding(20)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Habit history")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    // MARK: Numbers

    private func share(on day: Date) -> Double {
        guard !app.habits.isEmpty else { return 0 }
        let key = HabitHistory.key(for: day, calendar: calendar)
        return Double(app.habits.filter { $0.doneDays.contains(key) }.count) / Double(app.habits.count)
    }

    /// Average share of habits done over the last `days` days, today included.
    private func rate(days: Int) -> Double {
        guard !app.habits.isEmpty else { return 0 }
        let today = calendar.startOfDay(for: Date())
        let values = (0..<days).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }.map(share(on:))
        return values.reduce(0, +) / Double(values.count)
    }

    private func rate(of habit: Habit, days: Int) -> Double {
        let today = calendar.startOfDay(for: Date())
        let done = (0..<days).filter { back in
            let day = calendar.date(byAdding: .day, value: -back, to: today) ?? today
            return habit.doneDays.contains(HabitHistory.key(for: day, calendar: calendar))
        }.count
        return Double(done) / Double(days)
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }

    // MARK: Pieces

    private var summary: some View {
        HStack(spacing: 10) {
            stat("7 days", rate(days: 7))
            stat("30 days", rate(days: 30))
            stat("90 days", rate(days: 90))
        }
    }

    private func stat(_ title: String, _ value: Double) -> some View {
        VStack(spacing: 4) {
            Text(percent(value)).font(Theme.number(26)).foregroundStyle(Theme.moss)
            Text(title).font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(Theme.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .dayCard(padding: 14)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(percent(value)) of habits done")
    }

    private var grid: some View {
        let today = calendar.startOfDay(for: Date())
        let thisWeek = HabitHistory.week(containing: today, calendar: calendar)
        let firstOfThisWeek = thisWeek.first ?? today
        let starts: [Date] = (0..<weeksShown).reversed().compactMap { calendar.date(byAdding: .weekOfYear, value: -$0, to: firstOfThisWeek) }
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Last \(weeksShown) weeks", trailing: "tap a day")
            HStack(spacing: 6) {
                ForEach(thisWeek, id: \.self) { day in
                    Text(day.formatted(.dateTime.weekday(.narrow)))
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                        .frame(maxWidth: .infinity)
                }
            }
            ForEach(starts, id: \.self) { start in
                HStack(spacing: 6) {
                    ForEach(0..<7, id: \.self) { offset in
                        let day = calendar.date(byAdding: .day, value: offset, to: start) ?? start
                        cell(for: day, today: today)
                    }
                }
            }
        }
        .dayCard()
    }

    private func cell(for day: Date, today: Date) -> some View {
        let future = day > today
        let value = future ? 0 : share(on: day)
        let isSelected = selectedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        return Button {
            if !future { selectedDay = day }
        } label: {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(future ? Color.clear : Theme.moss.opacity(value == 0 ? 0.08 : 0.2 + 0.8 * value))
                .aspectRatio(1, contentMode: .fit)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(isSelected ? Theme.ink : (calendar.isDate(day, inSameDayAs: today) ? Theme.ink.opacity(0.45) : .clear),
                                      lineWidth: isSelected ? 2 : 1.2)
                )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .disabled(future)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).month().day()))
        .accessibilityValue(future ? "Upcoming" : "\(percent(value)) of habits done")
    }

    private func dayDetail(_ day: Date) -> some View {
        let key = HabitHistory.key(for: day, calendar: calendar)
        return VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: day.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()),
                          trailing: percent(share(on: day)))
            ForEach(app.habits) { habit in
                let done = habit.doneDays.contains(key)
                Button {
                    withAnimation(.snappy) { app.setHabit(habit.id, done: !done, on: day) }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: done ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(done ? Theme.moss : Theme.inkSoft.opacity(0.5))
                        Text(habit.title)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(done ? Theme.ink : Theme.inkSoft)
                        Spacer()
                    }
                    .padding(.vertical, 3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(done ? "Done" : "Not done")
                .accessibilityHint("Double tap to change this day")
            }
            Text("Tap a habit to fix this day.")
                .font(.system(size: 12, design: .rounded))
                .foregroundStyle(Theme.inkSoft)
        }
        .dayCard()
    }

    private var perHabit: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "By habit", trailing: "last 30 days")
            if app.habits.isEmpty {
                Text("Add a habit to start building history.")
                    .font(.system(size: 14, design: .rounded)).foregroundStyle(Theme.inkSoft)
            }
            ForEach(app.habits) { habit in
                let value = rate(of: habit, days: 30)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(habit.title).font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(Theme.ink)
                        Spacer()
                        Text(percent(value)).font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(Theme.moss)
                    }
                    ProgressBar(progress: value, tint: Theme.moss)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(habit.title), \(percent(value)) over the last 30 days")
            }
        }
        .dayCard()
    }
}

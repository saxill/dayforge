import SwiftUI
import UIKit

// MARK: Header and pulse

struct TodayHeader: View {
    @EnvironmentObject private var app: AppState
    var greeting: String
    var dateText: String
    var openProfile: () -> Void = {}
    var customize: () -> Void = {}

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(dateText.uppercased())
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(Theme.inkSoft)
                Text(greeting)
                    .font(Theme.title(32))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Spacer()
            Button(action: customize) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.moss)
                    .frame(width: 40, height: 40)
                    .background(Theme.moss.opacity(0.13), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Customize Today")
            Button(action: openProfile) {
                AvatarView(data: app.profile.avatarData, name: app.profile.name, size: 48)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open your profile")
        }
    }
}

struct PulseCard: View {
    @EnvironmentObject private var app: AppState
    var onFocus: () -> Void = {}
    @State private var shareImage: UIImage?

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 18) {
                ZStack {
                    ProgressRing(progress: Double(app.pulse) / 100, lineWidth: 11, tint: Theme.onBrand)
                    // SwiftPieces "Odometer": the score's digits roll when it changes.
                    Odometer(value: Double(app.pulse), showsDelta: false,
                             style: OdometerStyle(up: Theme.onBrand, down: Theme.onBrand, ink: Theme.moss, muted: Theme.onBrand.opacity(0.6)))
                        .font(Theme.number(30))
                        .foregroundStyle(Theme.onBrand)
                }
                .frame(width: 92, height: 92)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("Dayforge pulse")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .tracking(0.8)
                            .foregroundStyle(Theme.onBrand.opacity(0.8))
                        Spacer(minLength: 0)
                        Button(action: makeShareImage) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Theme.onBrand)
                                .padding(8)
                                .background(Theme.onBrand.opacity(0.16), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Share your Dayforge pulse")
                    }
                    Text(message)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.onBrand)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(app.habitsDone) of \(app.habits.count) habits, \(app.focusMinutesToday) focus min")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(Theme.onBrand.opacity(0.82))
                }
                Spacer(minLength: 0)
            }

            Button(action: nextMoveAction) {
                HStack(spacing: 8) {
                    Image(systemName: nextMoveIcon)
                    Text(nextMoveTitle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 11, weight: .bold))
                }
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.onBrand == .white ? Theme.deep : .white)
                .padding(.horizontal, 13)
                .padding(.vertical, 11)
                .background(Theme.onBrand.opacity(0.92), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(nextMoveTitle)
            .accessibilityHint(nextHabit == nil ? "Opens the focus timer" : "Marks the next habit complete")
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [Theme.moss, Theme.deep], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .shadow(color: Theme.deep.opacity(0.28), radius: 16, x: 0, y: 10)
        .accessibilityElement(children: .contain)
        .sheet(isPresented: shareSheetPresented) {
            if let shareImage {
                PulseShareSheet(image: shareImage)
                    .themedSheet()
            }
        }
    }

    private var shareSheetPresented: Binding<Bool> {
        Binding(
            get: { shareImage != nil },
            set: { if !$0 { shareImage = nil } }
        )
    }

    private var nextHabit: Habit? { app.habits.first(where: { !$0.isDone }) }

    private var nextMoveTitle: String {
        if let nextHabit { return "Next: \(nextHabit.title)" }
        return "Start a focus session"
    }

    private var nextMoveIcon: String { nextHabit == nil ? "timer" : "checkmark" }

    private func nextMoveAction() {
        if let nextHabit {
            withAnimation(.snappy) { app.toggleHabit(nextHabit.id) }
        } else {
            onFocus()
        }
    }

    @MainActor
    private func makeShareImage() {
        let renderer = ImageRenderer(content: PulseArtifact(
            pulse: app.pulse,
            message: message,
            habitsDone: app.habitsDone,
            habitsTotal: app.habits.count,
            focusMinutes: app.focusMinutesToday,
            nextMove: nextMoveTitle
        ).frame(width: 1080, height: 1350))
        renderer.scale = 2
        shareImage = renderer.uiImage
    }

    private var message: String {
        switch app.pulse {
        case 0..<25: return "A calm start. One small win gets you moving."
        case 25..<60: return "Good momentum. Keep stacking the day."
        case 60..<85: return "Strong day so far. Protect your focus time."
        default: return "Everything is clicking. Nicely forged."
        }
    }
}

// MARK: Shortcuts

struct ShortcutGrid: View {
    @EnvironmentObject private var app: AppState
    var onFocus: () -> Void
    var onHabits: () -> Void
    var onExpense: () -> Void
    var onAlarm: () -> Void

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ShortcutCard(title: "Focus", subtitle: "\(app.focusDurationMinutes) min timer", icon: "timer", accent: .blue, action: onFocus)
            ShortcutCard(title: "Habits", subtitle: "Today's list", icon: "checkmark.circle.fill", accent: .moss, action: onHabits)
            ShortcutCard(title: "Expense", subtitle: "Log spending", icon: "creditcard.fill", accent: .clay, action: onExpense)
            ShortcutCard(title: "Alarm", subtitle: "Wake-up time", icon: "alarm.fill", accent: .yellow, action: onAlarm)
        }
    }
}

struct ShortcutCard: View {
    var title: String
    var subtitle: String
    var icon: String
    var accent: Accent
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                IconBadge(systemName: icon, accent: accent, size: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                    Text(subtitle)
                        .font(.system(size: 12, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .dayCard(padding: 12)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) shortcut")
        .accessibilityHint(subtitle)
    }
}

// MARK: Habits

struct HabitsCard: View {
    /// The same corner radius as the other cards, so swiped rows do not look rounder than the rest of Today.
    static var swipeStyle: SwipeActionRowStyle {
        var style = SwipeActionRowStyle()
        style.cornerRadius = 18
        style.tileWidth = 74
        return style
    }

    @EnvironmentObject private var app: AppState
    @State private var showManager = false
    @State private var showHistory = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("Habits")
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.ink)
                Spacer()
                if !app.habits.isEmpty {
                    Text("\(app.habitsDone) of \(app.habits.count)")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                }
                Button {
                    showManager = true
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.moss)
                        .padding(8)
                        .background(Theme.moss.opacity(0.13), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Manage habits")
            }

            if app.habits.isEmpty {
                EmptyStateView(icon: "leaf", title: "No habits yet", message: "Add a habit and it will show up here as a daily checklist.")
            } else {
                ProgressBar(progress: app.habitProgress, tint: Theme.moss)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Habit progress")
                    .accessibilityValue("\(Int(app.habitProgress * 100)) percent")

                Button { showHistory = true } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        HabitWeekStrip(habits: app.habits)
                        HStack(spacing: 4) {
                            Text("History and rates")
                            Image(systemName: "chevron.right")
                        }
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.moss)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityHint("Shows habit completion for past days")

                VStack(spacing: 12) {
                    ForEach(app.habits) { habit in
                        // SwiftPieces "Swipe Action Row": swipe right to tick or add one, swipe left to reset.
                        SwipeActionRow(
                            id: habit.id,
                            leading: [.init(habit.isCounter ? "+1" : (habit.isDone ? "Undo" : "Done"),
                                            systemImage: habit.isCounter ? "plus" : "checkmark", tint: Theme.moss) {
                                withAnimation(.snappy) { app.toggleHabit(habit.id) }
                            }],
                            trailing: [.init("Reset", systemImage: "arrow.counterclockwise", tint: Theme.clay) {
                                withAnimation(.snappy) {
                                    if habit.isCounter { app.addCount(habit.id, by: -habit.count) }
                                    else if habit.isDone { app.toggleHabit(habit.id) }
                                }
                            }],
                            background: Theme.card,
                            style: Self.swipeStyle
                        ) {
                            HabitRow(habit: habit, toggle: {
                                withAnimation(.snappy) { app.toggleHabit(habit.id) }
                            }, minus: { withAnimation(.snappy) { app.addCount(habit.id, by: -1) } })
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                        }
                    }
                }
            }
        }
        .dayCard()
        .sheet(isPresented: $showHistory) {
            HabitHistorySheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showManager) {
            HabitManagerSheet(habits: app.habits) { updated in
                app.updateHabits(updated)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
                .themedSheet()
        }
    }
}

struct HabitRow: View {
    var habit: Habit
    var toggle: () -> Void

    var minus: (() -> Void)? = nil

    var body: some View {
        // A tap gesture, not a Button: a Button inside a Swipe Action Row swallows the sideways drag.
        HStack(spacing: 14) {
                IconBadge(systemName: habit.icon, accent: habit.accent, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(habit.title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.ink)
                        .strikethrough(habit.isDone, color: Theme.inkSoft)
                    HStack(spacing: 4) {
                        if habit.isCounter {
                            Text("\(habit.countText) ·")
                        } else if !habit.detail.isEmpty {
                            Text("\(habit.detail) ·")
                        }
                        if habit.streak > 0 {
                            Image(systemName: "flame.fill")
                                .foregroundStyle(habit.isDone ? Theme.clay : Theme.inkSoft)
                        }
                        Text(habit.streakText)
                    }
                    .font(.system(size: 12, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(1)
                }
                Spacer()
                if habit.isCounter, let minus, habit.count > 0 {
                    Button(action: minus) {
                        Image(systemName: "minus.circle")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove one from \(habit.title)")
                }
                if habit.isCounter {
                    ZStack {
                        ProgressRing(progress: Double(habit.count) / Double(max(1, habit.target)), lineWidth: 4, tint: habit.accent.color)
                        Image(systemName: habit.isDone ? "checkmark" : "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(habit.accent.color)
                    }
                    .frame(width: 30, height: 30)
                } else {
                    Image(systemName: habit.isDone ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(habit.isDone ? Theme.moss : Theme.inkSoft.opacity(0.5))
                        .symbolEffect(.bounce, value: habit.isDone)
                }
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
        .accessibilityElement(children: .ignore)
        .accessibilityAction(.default, toggle)
        .accessibilityLabel([habit.title, habit.isCounter ? habit.countText : habit.detail, habit.streakText].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityValue(habit.isDone ? "Done" : "Not done")
        .accessibilityHint("Double tap to mark \(habit.isDone ? "not done" : "done")")
        .accessibilityAddTraits(.isToggle)
    }
}

/// This week at a glance: one column per day, filled by the share of habits done that day.
struct HabitWeekStrip: View {
    var habits: [Habit]
    var now: Date = Date()

    private let barHeight: CGFloat = 30

    var body: some View {
        let calendar = HabitHistory.calendar
        let today = calendar.startOfDay(for: now)
        HStack(spacing: 8) {
            ForEach(HabitHistory.week(containing: now, calendar: calendar), id: \.self) { day in
                let isToday = calendar.isDate(day, inSameDayAs: today)
                let isFuture = day > today
                let share = isFuture ? 0 : completion(on: day, calendar: calendar)
                VStack(spacing: 6) {
                    Text(day.formatted(.dateTime.weekday(.narrow)))
                        .font(.system(size: 11, weight: isToday ? .heavy : .semibold, design: .rounded))
                        .foregroundStyle(isToday ? Theme.ink : Theme.inkSoft)
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(isFuture ? Color.clear : Theme.moss.opacity(0.12))
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.moss)
                            .frame(height: share > 0 ? max(8, barHeight * share) : 0)
                    }
                    .frame(height: barHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(isToday ? Theme.ink.opacity(0.55) : (isFuture ? Theme.hairline : .clear),
                                          lineWidth: isToday ? 1.5 : 1)
                    )
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(day.formatted(.dateTime.weekday(.wide)))
                .accessibilityValue(isFuture ? "Upcoming" : "\(Int((share * 100).rounded())) percent of habits done")
            }
        }
        .animation(.snappy, value: habits)
    }

    private func completion(on day: Date, calendar: Calendar) -> Double {
        guard !habits.isEmpty else { return 0 }
        let key = HabitHistory.key(for: day, calendar: calendar)
        return Double(habits.filter { $0.doneDays.contains(key) }.count) / Double(habits.count)
    }
}

// MARK: Alarm

struct AlarmCard: View {
    @EnvironmentObject private var app: AppState
    @State private var showEditor = false

    var body: some View {
        let alarm = app.alarm
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Alarm")
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Button {
                    showEditor = true
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                .buttonStyle(SoftButtonStyle(tint: Theme.yellow))
                .accessibilityHint("Changes the alarm time, label, and repeat schedule")
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(alarm.clockText)
                            .font(Theme.number(44))
                        Text(alarm.periodText)
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(alarm.isOn ? Theme.ink : Theme.inkSoft.opacity(0.7))

                    Text("\(alarm.label) · \(alarm.repeatText)")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)

                    // Ticks over each minute so "Rings in 1m" never sits there after it has rung.
                    TimelineView(.everyMinute) { context in
                        Label(alarm.isOn && !isRinging ? "Not set to ring yet" : alarm.countdownText(from: context.date),
                              systemImage: alarm.isOn ? (isRinging ? "bell.fill" : "exclamationmark.triangle.fill") : "bell.slash.fill")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(alarm.isOn ? (isRinging ? Theme.yellow : Theme.clay) : Theme.inkSoft)
                            .padding(.top, 2)
                    }
                }
                Spacer()
                Toggle("Alarm", isOn: Binding(get: { app.alarm.isOn }, set: { app.setAlarm($0) }))
                    .labelsHidden()
                    .tint(Theme.yellow)
                    .accessibilityLabel("Alarm \(alarm.spokenTime), \(alarm.label)")
                    .accessibilityValue(alarm.isOn ? "On" : "Off")
            }

            if alarm.isOn, let status = app.alarmStatus, status != .scheduled {
                AlarmStatusNote(status: status)
                    .transition(.opacity)
            }
        }
        .dayCard()
        .opacity(alarm.isOn ? 1 : 0.78)
        .animation(.easeInOut(duration: 0.2), value: alarm.isOn)
        .sheet(isPresented: $showEditor) {
            AlarmEditorSheet(alarm: app.alarm) { updated in
                app.updateAlarm(updated)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
                .themedSheet()
        }
    }
}

extension AlarmCard {
    /// Until the first check finishes, trust the switch rather than flash a warning.
    fileprivate var isRinging: Bool {
        guard let status = app.alarmStatus else { return true }
        return status == .scheduled
    }
}

/// Explains why an alarm that's switched on won't ring, with the one step that fixes it.
private struct AlarmStatusNote: View {
    @EnvironmentObject private var app: AppState
    var status: AlarmScheduler.Status

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(message)
                .font(.system(size: 13, design: .rounded))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: act) {
                Label(buttonTitle, systemImage: buttonIcon)
            }
            .buttonStyle(SoftButtonStyle(tint: Theme.clay))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.clay.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var isBlocked: Bool { status == .needsPermission(canAsk: false) }

    private var message: String {
        let system = AlarmScheduler.usesSystemAlarm
        switch status {
        case .needsPermission(canAsk: true):
            return system ? "Allow Dayforge to set alarms so this one rings, even in silent mode."
                          : "Allow notifications so this alarm can ring."
        case .needsPermission(canAsk: false):
            return system ? "Alarms are off for Dayforge in Settings, so this won't ring."
                          : "Notifications are off for Dayforge in Settings, so this won't ring."
        case .failed(let reason):
            return reason
        case .scheduled, .off:
            return ""
        }
    }

    private var buttonTitle: String {
        if isBlocked { return "Open Settings" }
        if case .failed = status { return "Try again" }
        return "Allow alarms"
    }

    private var buttonIcon: String { isBlocked ? "gear" : "bell.badge.fill" }

    private func act() {
        if isBlocked, let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        } else {
            app.scheduleAlarm(askPermission: true)
        }
    }
}

// MARK: Spending

struct SpendingCard: View {
    @EnvironmentObject private var app: AppState
    var onAdd: () -> Void
    @State private var showBudget = false
    @State private var showHistory = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("This month")
                    .font(Theme.title(20))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text("of \(app.money(app.monthlyBudget))")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                Button {
                    showBudget = true
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.clay)
                        .padding(8)
                        .background(Theme.clay.opacity(0.13), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Edit monthly budget")
            }

            Text(app.money(app.monthlySpend))
                .font(Theme.number(36))
                .foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
                .animation(.snappy, value: app.monthlySpend)
                .accessibilityLabel("Spent this month \(app.money(app.monthlySpend))")

            VStack(alignment: .leading, spacing: 8) {
                ProgressBar(progress: app.budgetProgress, tint: app.budgetProgress > 0.9 ? Theme.clay : Theme.blue)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Budget used")
                    .accessibilityValue("\(Int(app.budgetProgress * 100)) percent")
                Text(budgetLine)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(app.budgetRemaining < 0 ? Theme.clay : Theme.inkSoft)
            }

            if app.monthlyByCategory.count >= 1 {
                // SwiftPieces "Ring Breakdown": tap a slice to see that category's share.
                RingBreakdown(
                    slices: app.monthlyByCategory.map { RingBreakdown.Slice(label: $0.category.title, value: $0.total, color: $0.category.accent.color) },
                    thickness: 26,
                    tint: Theme.ink,
                    format: .currency(code: app.currencyCode),
                    showsLegend: true,
                    style: Theme.ringStyle
                )
                .frame(height: 260)
                .accessibilityLabel("Spending by category this month")
            }

            if app.recentExpenses.isEmpty {
                EmptyStateView(icon: "tray", title: "Nothing logged yet", message: "Add your first expense to start the month's total.")
            } else {
                VStack(spacing: 10) {
                    HStack {
                        Text("Recent")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.inkSoft)
                        Spacer()
                        Button("See all") { showHistory = true }
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.clay)
                            .accessibilityHint("Shows every expense, with totals by category")
                    }
                    ForEach(app.recentExpenses) { expense in
                        ExpenseRow(expense: expense, showsDate: true)
                            .contextMenu {
                                Button(role: .destructive) {
                                    withAnimation(.snappy) { app.deleteExpense(expense.id) }
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                }
            }

            Button(action: onAdd) {
                Label("Add expense", systemImage: "plus")
            }
            .buttonStyle(FilledButtonStyle(tint: Theme.clay))
            .accessibilityHint("Opens a form to log an expense")
        }
        .dayCard()
        .onChange(of: app.requestEditBudget) { _, wanted in
            if wanted { showBudget = true; app.requestEditBudget = false }
        }
        .onAppear {
            if app.requestEditBudget { showBudget = true; app.requestEditBudget = false }
        }
        .sheet(isPresented: $showBudget) {
            BudgetSheet(currentBudget: app.monthlyBudget) { value in
                _ = app.setMonthlyBudget(value)
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
                .themedSheet()
        }
        .sheet(isPresented: $showHistory) {
            ExpenseHistorySheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private var budgetLine: String {
        let remaining = app.budgetRemaining
        if remaining < 0 { return "\(app.money(-remaining)) over budget" }
        let days = app.daysLeftInMonth
        let dayText = days == 1 ? "1 day" : "\(days) days"
        return "\(app.money(remaining)) left · \(dayText) to go"
    }
}

// MARK: Brain training and news

struct BrainTrainingCard: View {
    @EnvironmentObject private var app: AppState
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 60, height: 60)
                    .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text("Brain training")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    let streak = BrainDayLog.currentStreak()
                    Text(streak > 0 ? "\u{1F525} \(streak) day streak \u{00B7} \(app.drillRounds) rounds" : "Sprint, Marathon and Daily drills. Up to level Brutal.")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundStyle(.white.opacity(0.85))
                }
                Spacer()
                Image(systemName: "arrow.right.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(.white)
            }
            .padding(18)
            .background(
                LinearGradient(colors: [Theme.blue, Theme.deep], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 26, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Start brain training")
        .accessibilityHint("Opens the mental maths drills")
    }
}

struct NewsCard: View {
    var article: AIArticle
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    TagPill(text: article.tag, accent: article.accent)
                    Spacer()
                    Text("\(article.minutes) min read")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                }
                Text(article.title)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                if article.hasInAppBrief {
                    Text(article.summary)
                        .font(.system(size: 14, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.leading)
                }
                Label(article.hasInAppBrief ? "Read the brief" : "Open the article", systemImage: "arrow.up.right")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(article.accent.color)
            }
            .dayCard()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("AI news: \(article.title)")
        .accessibilityHint(article.hasInAppBrief ? "Opens the in-app brief" : "Opens the article and can generate an in-app brief")
    }
}

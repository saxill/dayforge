import SwiftUI

/// Every expense, a month at a time: the total, where it went, and each entry grouped by day.
/// Swipe an entry to delete it.
struct ExpenseHistorySheet: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var month = Date()
    @State private var showAdd = false

    private var calendar: Calendar { .current }
    private var monthExpenses: [Expense] { app.expenses(inMonthOf: month) }
    private var monthTotal: Double { monthExpenses.reduce(0) { $0 + $1.amount } }
    private var isCurrentMonth: Bool { calendar.isDate(month, equalTo: Date(), toGranularity: .month) }

    /// Months with spending go no further back than the oldest expense.
    private var canGoBack: Bool {
        guard let oldest = app.expenses.map(\.date).min() else { return false }
        return calendar.compare(oldest, to: month, toGranularity: .month) == .orderedAscending
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    summary
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                        .listRowBackground(Color.clear)
                }

                if monthExpenses.isEmpty {
                    Section {
                        EmptyStateView(icon: "tray",
                                       title: "Nothing logged",
                                       message: isCurrentMonth ? "Expenses you add this month show up here." : "No expenses in this month.")
                            .listRowBackground(Theme.card)
                    }
                } else {
                    ForEach(days, id: \.self) { day in
                        Section {
                            ForEach(expenses(on: day)) { expense in
                                ExpenseRow(expense: expense, showsDate: false)
                                    .listRowBackground(Theme.card)
                                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                        Button(role: .destructive) {
                                            withAnimation(.snappy) { app.deleteExpense(expense.id) }
                                        } label: {
                                            Label("Delete", systemImage: "trash")
                                        }
                                    }
                            }
                        } header: {
                            HStack {
                                Text(dayTitle(day))
                                Spacer()
                                Text(app.money(expenses(on: day).reduce(0) { $0 + $1.amount }))
                                    .monospacedDigit()
                            }
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.inkSoft)
                            .textCase(nil)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Expenses")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add expense")
                }
            }
            .sheet(isPresented: $showAdd) {
                AddExpenseSheet()
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
    }

    // MARK: Summary

    private var summary: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                monthButton(systemName: "chevron.left", label: "Previous month", enabled: canGoBack) { shiftMonth(by: -1) }
                Spacer()
                Text(month.formatted(.dateTime.month(.wide).year()))
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                Spacer()
                monthButton(systemName: "chevron.right", label: "Next month", enabled: !isCurrentMonth) { shiftMonth(by: 1) }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(app.money(monthTotal))
                    .font(Theme.number(34))
                    .foregroundStyle(Theme.ink)
                    .contentTransition(.numericText())
                Text(summaryLine)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(isCurrentMonth && app.budgetRemaining < 0 ? Theme.clay : Theme.inkSoft)
            }

            if !categoryTotals.isEmpty {
                CategorySplitBar(totals: categoryTotals, total: monthTotal)
                VStack(spacing: 8) {
                    ForEach(categoryTotals) { item in
                        HStack(spacing: 10) {
                            Circle().fill(item.category.accent.color).frame(width: 8, height: 8)
                            Text(item.category.title)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            Text(percentText(item.amount))
                                .font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundStyle(Theme.inkSoft)
                            Text(app.money(item.amount))
                                .font(.system(size: 14, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(Theme.ink)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .dayCard()
    }

    private func monthButton(systemName: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(enabled ? Theme.clay : Theme.inkSoft.opacity(0.35))
                .frame(width: 34, height: 34)
                .background(Theme.clay.opacity(enabled ? 0.13 : 0.05), in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private var summaryLine: String {
        let count = monthExpenses.count
        let entries = count == 0 ? "No expenses" : (count == 1 ? "1 expense" : "\(count) expenses")
        guard isCurrentMonth else { return entries }
        let remaining = app.budgetRemaining
        let budget = remaining < 0 ? "\(app.money(-remaining)) over budget" : "\(app.money(remaining)) left of \(app.money(app.monthlyBudget))"
        return "\(entries) · \(budget)"
    }

    private func shiftMonth(by value: Int) {
        guard let next = calendar.date(byAdding: .month, value: value, to: month) else { return }
        withAnimation(.snappy) { month = next }
    }

    private var categoryTotals: [CategoryTotal] {
        let grouped = Dictionary(grouping: monthExpenses, by: \.category)
        return grouped.map { CategoryTotal(category: $0.key, amount: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.amount > $1.amount }
    }

    private func percentText(_ amount: Double) -> String {
        guard monthTotal > 0 else { return "" }
        return (amount / monthTotal).formatted(.percent.precision(.fractionLength(0)))
    }

    // MARK: Days

    private var days: [Date] {
        Array(Set(monthExpenses.map { calendar.startOfDay(for: $0.date) })).sorted(by: >)
    }

    private func expenses(on day: Date) -> [Expense] {
        monthExpenses.filter { calendar.isDate($0.date, inSameDayAs: day) }
    }

    private func dayTitle(_ day: Date) -> String {
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }
}

private struct CategoryTotal: Identifiable {
    var category: ExpenseCategory
    var amount: Double
    var id: ExpenseCategory { category }
}

/// One proportional bar split by category, largest first.
private struct CategorySplitBar: View {
    var totals: [CategoryTotal]
    var total: Double

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(totals) { item in
                    Rectangle()
                        .fill(item.category.accent.color)
                        .frame(width: max(2, (proxy.size.width - CGFloat(totals.count - 1) * 2) * item.amount / max(total, 0.01)))
                }
            }
        }
        .frame(height: 10)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}

/// An expense as a single line: category icon, note, and amount.
struct ExpenseRow: View {
    @EnvironmentObject private var app: AppState
    var expense: Expense
    /// Shows the day ("Today", "Mon 20 Oct") under the note; off inside day-grouped lists.
    var showsDate: Bool

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(systemName: expense.category.icon, accent: expense.category.accent, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(expense.note.isEmpty ? expense.category.title : expense.note)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 12, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
            }
            Spacer()
            Text(app.money(expense.amount))
                .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(Theme.ink)
        }
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        let time = expense.date.formatted(.dateTime.hour().minute())
        guard showsDate else { return "\(expense.category.title) · \(time)" }
        let calendar = Calendar.current
        let day: String
        if calendar.isDateInToday(expense.date) {
            day = "Today"
        } else if calendar.isDateInYesterday(expense.date) {
            day = "Yesterday"
        } else {
            day = expense.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        }
        return "\(expense.category.title) · \(day)"
    }
}

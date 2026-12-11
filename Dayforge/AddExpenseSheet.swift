import SwiftUI

struct AddExpenseSheet: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var amount: Decimal = 0
    @State private var category: ExpenseCategory = .food
    @State private var note = ""
    @State private var amountFocused = false

    private let noteLimit = 80

    private var amountValue: Double { NSDecimalNumber(decimal: amount).doubleValue }

    /// The field refuses anything over its limit, so only an empty amount is left to catch.
    private var canSave: Bool { amount > 0 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    amountField
                    categoryPicker
                    noteField

                    Button {
                        save()
                    } label: {
                        Label("Save expense", systemImage: "checkmark")
                    }
                    .buttonStyle(FilledButtonStyle(tint: canSave ? Theme.clay : Theme.inkSoft.opacity(0.4)))
                    .disabled(!canSave)
                    .accessibilityHint(canSave ? "Adds the expense to this month" : "Enter a valid amount first")
                }
                .padding(20)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Add expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear { amountFocused = true }
        }
    }

    private var amountField: some View {
        AmountField("Amount", value: $amount, limit: 1_000_000, size: .hero, isFocused: $amountFocused,
                    style: .init(amount: Theme.ink, secondaryLabel: Theme.inkSoft, caret: Theme.clay))
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Expense amount")
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Category")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.inkSoft)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 10)], spacing: 10) {
                ForEach(ExpenseCategory.allCases) { item in
                    Button {
                        category = item
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: item.icon)
                                .font(.system(size: 18, weight: .semibold))
                            Text(item.title)
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(category == item ? .white : item.accent.color)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            category == item ? item.accent.color : item.accent.soft,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(item.title) category")
                    .accessibilityAddTraits(category == item ? [.isSelected] : [])
                }
            }
        }
    }

    private var noteField: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Note (optional)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                Spacer()
                Text("\(note.count)/\(noteLimit)")
                    .font(.system(size: 12, design: .rounded).monospacedDigit())
                    .foregroundStyle(Theme.inkSoft)
            }
            TextField("What was it for?", text: $note)
                .font(.system(size: 16, design: .rounded))
                .padding(16)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.hairline, lineWidth: 1))
                .onChange(of: note) { _, newValue in
                    if newValue.count > noteLimit { note = String(newValue.prefix(noteLimit)) }
                }
                .accessibilityLabel("Expense note, optional")
        }
    }

    private func save() {
        guard canSave else { return }
        app.addExpense(amount: amountValue, category: category, note: note)
        dismiss()
    }
}

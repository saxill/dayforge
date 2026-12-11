import SwiftUI

struct BudgetSheet: View {
    let currentBudget: Double
    var onSave: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var amount: Decimal
    @State private var amountFocused = false

    init(currentBudget: Double, onSave: @escaping (Double) -> Void) {
        self.currentBudget = currentBudget
        self.onSave = onSave
        _amount = State(initialValue: Decimal(string: String(format: "%.2f", currentBudget)) ?? 0)
    }

    private var amountValue: Double { NSDecimalNumber(decimal: amount).doubleValue }

    /// The field refuses anything over its limit, so only an empty amount is left to catch.
    private var canSave: Bool { amount > 0 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Monthly budget")
                            .font(Theme.title(26))
                            .foregroundStyle(Theme.ink)
                        Text("Set the amount you want to keep this month's spending under.")
                            .font(.system(size: 15, design: .rounded))
                            .foregroundStyle(Theme.inkSoft)
                    }

                    amountField

                    Button {
                        save()
                    } label: {
                        Label("Save budget", systemImage: "checkmark")
                    }
                    .buttonStyle(FilledButtonStyle(tint: canSave ? Theme.clay : Theme.inkSoft.opacity(0.4)))
                    .disabled(!canSave)
                }
                .padding(20)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Edit budget")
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
            .accessibilityLabel("Monthly budget")
    }

    private func save() {
        guard canSave else { return }
        onSave(amountValue)
        dismiss()
    }
}

import Foundation
import AppIntents
import WidgetKit

/// Taps made on the Habits widget. The widget runs in its own process, so it updates its own snapshot at once
/// and leaves the action here for the app to apply the next time it opens.
struct PendingHabitAction: Codable {
    var habitID: String
    var delta: Int
    /// For plain habits: the state to set. nil means "flip it".
    var setDone: Bool?
    var date: Date
}

enum HabitActionStore {
    private static var defaults: UserDefaults { UserDefaults(suiteName: "group.com.omnirush.dayforge") ?? .standard }
    private static let key = "pendingHabitActions"

    static func enqueue(_ action: PendingHabitAction) {
        var list = pending
        list.append(action)
        defaults.set(try? JSONEncoder().encode(Array(list.suffix(200))), forKey: key)
    }

    private static var pending: [PendingHabitAction] {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode([PendingHabitAction].self, from: $0) } ?? []
    }

    static func takePending() -> [PendingHabitAction] {
        let list = pending
        defaults.removeObject(forKey: key)
        return list
    }
}

/// Asks every widget to rebuild. The tapped widget refreshes by itself when the intent returns, and a reload
/// requested at that same instant is coalesced with it, so the other widgets were left showing the old count.
/// Reloading again a moment later, after the system has settled, is what updates them.
func reloadEveryWidget() async {
    WidgetCenter.shared.reloadAllTimelines()
    try? await Task.sleep(nanoseconds: 600_000_000)
    WidgetCenter.shared.reloadAllTimelines()
}

/// Applies a tap to the widget's snapshot so it updates instantly.
private func applyToSnapshot(habitID: String, delta: Int, setDone: Bool?) {
    var snapshot = HabitsWidgetStore.snapshot
    guard let index = snapshot.items.firstIndex(where: { $0.id == habitID }) else { return }
    if snapshot.items[index].isCounter {
        HabitsWidgetStore.lastCounterID = habitID
        let next = min(999, max(0, snapshot.items[index].count + delta))
        snapshot.items[index].count = next
        snapshot.items[index].isDone = next >= snapshot.items[index].target
    } else {
        snapshot.items[index].isDone = setDone ?? !snapshot.items[index].isDone
    }
    snapshot.completed = snapshot.items.filter(\.isDone).count
    HabitsWidgetStore.snapshot = snapshot
}

struct ToggleHabitIntent: AppIntent {
    static var title: LocalizedStringResource = "Toggle habit"
    static var isDiscoverable = false

    @Parameter(title: "Habit") var habitID: String

    init() {}
    init(habitID: String) { self.habitID = habitID }

    func perform() async throws -> some IntentResult {
        let current = HabitsWidgetStore.snapshot.items.first { $0.id == habitID }
        let target = !(current?.isDone ?? false)
        applyToSnapshot(habitID: habitID, delta: 0, setDone: target)
        HabitActionStore.enqueue(PendingHabitAction(habitID: habitID, delta: 0, setDone: target, date: Date()))
        await reloadEveryWidget()
        return .result()
    }
}

struct AddHabitCountIntent: AppIntent {
    static var title: LocalizedStringResource = "Add to habit count"
    static var isDiscoverable = false

    @Parameter(title: "Habit") var habitID: String
    @Parameter(title: "Change") var delta: Int

    init() {}
    init(habitID: String, delta: Int) { self.habitID = habitID; self.delta = delta }

    func perform() async throws -> some IntentResult {
        applyToSnapshot(habitID: habitID, delta: delta, setDone: nil)
        HabitActionStore.enqueue(PendingHabitAction(habitID: habitID, delta: delta, setDone: nil, date: Date()))
        await reloadEveryWidget()
        return .result()
    }
}

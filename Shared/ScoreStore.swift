import Foundation

/// Numbers the Pulse and Brain widgets show. Written by the app, read by the widget extension.
struct ScoreSnapshot: Codable, Equatable {
    var pulse = 0
    var habitsDone = 0
    var habitsTotal = 0
    var focusMinutes = 0
    var brainBest = 0
    var brainRounds = 0
}

enum ScoreStore {
    private static var defaults: UserDefaults { UserDefaults(suiteName: "group.com.omnirush.dayforge") ?? .standard }
    private static let key = "scoreSnapshot"

    static var snapshot: ScoreSnapshot {
        get { defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(ScoreSnapshot.self, from: $0) } ?? ScoreSnapshot() }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: key) }
    }
}

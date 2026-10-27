import Foundation
import UserNotifications

struct BrainTrainingNotificationSettings: Codable, Equatable {
    var dailyReminderEnabled = false
    var dailyReminderHour = 9
    var dailyReminderMinute = 0
    var nudgesEnabled = false

    static let `default` = BrainTrainingNotificationSettings()

    var reminderDateComponents: DateComponents {
        DateComponents(hour: dailyReminderHour, minute: dailyReminderMinute)
    }
}

enum BrainTrainingNudgePlanner {
    static let horizonDays = 7
    static let startHour = 10
    static let endHour = 20

    /// Plans at most one nudge per day during a predictable daytime window. The
    /// caller supplies the RNG so this stays testable without making notifications
    /// deterministic for users.
    static func dates<R: RandomNumberGenerator>(startingAfter date: Date,
                                                calendar: Calendar = .current,
                                                using rng: inout R) -> [Date] {
        (1...horizonDays).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: date) else { return nil }
            var components = calendar.dateComponents([.year, .month, .day], from: day)
            components.hour = Int.random(in: startHour..<endHour, using: &rng)
            components.minute = Int.random(in: 0..<60, using: &rng)
            return calendar.date(from: components)
        }
    }
}

enum BrainTrainingNotificationScheduler {
    static let dailyIdentifier = "dayforge.brain-training.daily"
    private static let nudgePrefix = "dayforge.brain-training.nudge."

    static func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
                continuation.resume(returning: granted)
            }
        }
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus)
            }
        }
    }

    static func schedule(settings: BrainTrainingNotificationSettings,
                         now: Date = Date(),
                         calendar: Calendar = .current) async throws {
        await removeManagedRequests()

        var requests: [UNNotificationRequest] = []
        if settings.dailyReminderEnabled {
            let content = UNMutableNotificationContent()
            content.title = "Your Daily drill is ready"
            content.body = "Take a minute for 15 mixed problems when it suits you."
            content.sound = .default
            content.userInfo = ["dayforgeRoute": "brain-training"]
            requests.append(UNNotificationRequest(identifier: dailyIdentifier,
                                                   content: content,
                                                   trigger: UNCalendarNotificationTrigger(dateMatching: settings.reminderDateComponents,
                                                                                           repeats: true)))
        }

        if settings.nudgesEnabled {
            var rng = SystemRandomNumberGenerator()
            for date in BrainTrainingNudgePlanner.dates(startingAfter: now, calendar: calendar, using: &rng) {
                let content = UNMutableNotificationContent()
                content.title = "A quick brain break?"
                content.body = "Try a short Sprint or keep today's Daily streak moving."
                content.sound = .default
                content.userInfo = ["dayforgeRoute": "brain-training"]
                requests.append(UNNotificationRequest(identifier: nudgeIdentifier(for: date, calendar: calendar),
                                                       content: content,
                                                       trigger: UNCalendarNotificationTrigger(dateMatching: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date),
                                                                                               repeats: false)))
            }
        }

        for request in requests {
            try await add(request)
        }
    }

    static func cancel() async {
        await removeManagedRequests()
    }

    private static func nudgeIdentifier(for date: Date, calendar: Calendar) -> String {
        nudgePrefix + DayforgeDayKey.key(for: date, calendar: calendar)
    }

    private static func removeManagedRequests() async {
        let requests = await pendingRequests()
        let identifiers = requests.map(\.identifier).filter { $0 == dailyIdentifier || $0.hasPrefix(nudgePrefix) }
        guard !identifiers.isEmpty else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    private static func pendingRequests() async -> [UNNotificationRequest] {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
                continuation.resume(returning: requests)
            }
        }
    }

    private static func add(_ request: UNNotificationRequest) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            UNUserNotificationCenter.current().add(request) { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }
}

/// Lets Dayforge's notifications show while the app is open (iOS hides them otherwise) and
/// opens the screen a notification points to when it's tapped.
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()
    static let openRoute = Notification.Name("dayforge.openRoute")

    /// A route from a notification that launched the app before the UI was listening.
    private(set) var pendingRoute: String?

    func takePendingRoute() -> String? {
        defer { pendingRoute = nil }
        return pendingRoute
    }

    // These use the completion-handler forms on purpose. With the `async` forms, Swift calls the
    // system's completion handler from a background thread once the body finishes; for a tapped
    // notification UIKit asserts that's the main thread and aborts the app (it opened, then quit).

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // With the app open, the ringing screen takes over from the alarm's companion notification.
        let isCompanion = AlarmScheduler.isCompanion(notification.request.identifier)
        DispatchQueue.main.async {
            if isCompanion { self.open("alarm") }
            completionHandler(isCompanion ? [] : [.banner, .list, .sound])
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let route = response.notification.request.content.userInfo["dayforgeRoute"] as? String
        DispatchQueue.main.async {
            if let route { self.open(route) }
            completionHandler()
        }
    }

    /// Keeps the route for a UI that isn't listening yet (a launch from the notification) and tells
    /// one that is.
    private func open(_ route: String) {
        pendingRoute = route
        NotificationCenter.default.post(name: Self.openRoute, object: route)
    }
}

extension BrainTrainingNotificationScheduler {
    /// A one-off reminder a few seconds from now, so you can check notifications reach you.
    static func sendTest(after seconds: TimeInterval = 5) async throws {
        let content = UNMutableNotificationContent()
        content.title = "Your Daily drill is ready"
        content.body = "This is a test. Your real reminder comes at the time you picked."
        content.sound = .default
        content.userInfo = ["dayforgeRoute": "brain-training"]
        try await UNUserNotificationCenter.current().add(UNNotificationRequest(
            identifier: "dayforge.brain-training.test",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)))
    }
}

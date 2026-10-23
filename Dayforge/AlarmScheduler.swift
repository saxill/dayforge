import AlarmKit
import Foundation
import SwiftUI
import UserNotifications

/// Makes the Today alarm actually ring. On iOS 26 and later it is a system alarm (AlarmKit): it rings
/// through silent mode and Focus like the Clock app. Earlier versions get a notification with sound.
///
/// iOS only gives third-party alarms the full-screen, ringing treatment while the phone is locked.
/// While it's unlocked the alarm sits in the Dynamic Island with a short buzz, so a companion
/// notification goes off at the same moment, and Dayforge shows its own ringing screen when open.
enum AlarmScheduler {
    enum Status: Equatable {
        case scheduled
        case off
        /// Permission is missing. `canAsk` stays true until the system prompt has been answered.
        case needsPermission(canAsk: Bool)
        case failed(String)
    }

    private static let alarmIDKey = "dayforge.alarmKitID"
    private static let notificationPrefix = "dayforge.alarm."
    private static let companionPrefix = "dayforge.alarm-companion."

    /// True when the alarm rings like the Clock app; false when it's a notification.
    static var usesSystemAlarm: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }

    /// Brings the system in line with `alarm`. With `askPermission` false it never shows a prompt.
    static func apply(_ alarm: Alarm, askPermission: Bool) async -> Status {
        if #available(iOS 26.0, *) {
            return await applyWithAlarmKit(alarm, askPermission: askPermission)
        }
        return await applyWithNotifications(alarm, askPermission: askPermission)
    }

    /// AlarmKit's weekday names for the alarm's repeat days.
    static func localeWeekdays(for alarm: Alarm) -> [Locale.Weekday] {
        let names: [Int: Locale.Weekday] = [1: .sunday, 2: .monday, 3: .tuesday, 4: .wednesday,
                                            5: .thursday, 6: .friday, 7: .saturday]
        return AlarmTiming.weekdays(forRepeatText: alarm.repeatText).sorted().compactMap { names[$0] }
    }

    // MARK: Ringing

    /// Whether a notification is the companion of the system alarm (Dayforge's own screen replaces it
    /// when the app is open).
    static func isCompanion(_ identifier: String) -> Bool { identifier.hasPrefix(companionPrefix) }

    /// Whether the system alarm is going off right now.
    static var isRinging: Bool {
        guard #available(iOS 26.0, *) else { return false }
        let alarms = (try? AlarmManager.shared.alarms) ?? []
        return alarms.contains { $0.id == storedAlarmID && $0.state == .alerting }
    }

    /// Calls `onChange` each time the system alarm starts or stops ringing, for as long as the app runs.
    static func watchRinging(_ onChange: @escaping @MainActor (Bool) -> Void) -> Task<Void, Never>? {
        guard #available(iOS 26.0, *) else { return nil }
        let id = storedAlarmID
        return Task {
            for await alarms in AlarmManager.shared.alarmUpdates {
                let ringing = alarms.contains { $0.id == id && $0.state == .alerting }
                await onChange(ringing)
            }
        }
    }

    /// Stops the ringing alarm (its repeats stay scheduled) and clears the companion notification.
    static func stopRinging() {
        if #available(iOS 26.0, *) {
            try? AlarmManager.shared.stop(id: storedAlarmID)
        }
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { delivered in
            center.removeDeliveredNotifications(withIdentifiers: delivered.map(\.request.identifier).filter(isCompanion))
        }
    }

    // MARK: AlarmKit

    @available(iOS 26.0, *)
    private struct WakeMetadata: AlarmMetadata {}

    /// One system alarm, reused so turning the alarm off or editing it replaces the old one.
    private static var storedAlarmID: UUID {
        if let saved = UserDefaults.standard.string(forKey: alarmIDKey).flatMap(UUID.init(uuidString:)) {
            return saved
        }
        let id = UUID()
        UserDefaults.standard.set(id.uuidString, forKey: alarmIDKey)
        return id
    }

    @available(iOS 26.0, *)
    private static func applyWithAlarmKit(_ alarm: Alarm, askPermission: Bool) async -> Status {
        let manager = AlarmManager.shared
        let id = storedAlarmID
        try? manager.cancel(id: id)
        await removePending(prefix: companionPrefix)
        guard alarm.isOn else { return .off }

        switch manager.authorizationState {
        case .authorized:
            break
        case .denied:
            return .needsPermission(canAsk: false)
        case .notDetermined:
            guard askPermission else { return .needsPermission(canAsk: true) }
            guard (try? await manager.requestAuthorization()) == .authorized else { return .needsPermission(canAsk: false) }
        @unknown default:
            return .needsPermission(canAsk: false)
        }

        let repeats: AlarmKit.Alarm.Schedule.Relative.Recurrence =
            AlarmRepeatOption(repeatText: alarm.repeatText) == .once ? .never : .weekly(localeWeekdays(for: alarm))
        let schedule = AlarmKit.Alarm.Schedule.relative(.init(time: .init(hour: alarm.hour, minute: alarm.minute),
                                                              repeats: repeats))
        let resource = LocalizedStringResource("\(title(for: alarm))")
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(title: resource)
        } else {
            alert = AlarmPresentation.Alert(title: resource,
                                            stopButton: AlarmButton(text: "Stop", textColor: .white,
                                                                    systemImageName: "stop.circle.fill"))
        }
        let attributes = AlarmAttributes<WakeMetadata>(presentation: AlarmPresentation(alert: alert),
                                                       tintColor: Theme.yellow)
        do {
            _ = try await manager.schedule(id: id, configuration: .alarm(schedule: schedule, attributes: attributes))
        } catch {
            return .failed("Couldn't set the alarm: \(error.localizedDescription)")
        }

        // Best effort: the system alarm is what matters, so a missing notification permission is fine.
        if await notificationsAllowed(askPermission: askPermission) {
            let content = notificationContent(for: alarm, body: "Your alarm is ringing. Tap to open Dayforge and stop it.")
            content.userInfo = ["dayforgeRoute": "alarm"]
            try? await addNotifications(for: alarm, prefix: companionPrefix, content: content)
        }
        return .scheduled
    }

    // MARK: Notifications (before iOS 26, and the companion above)

    private static func applyWithNotifications(_ alarm: Alarm, askPermission: Bool) async -> Status {
        await removePending(prefix: notificationPrefix)
        guard alarm.isOn else { return .off }

        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            break
        case .denied:
            return .needsPermission(canAsk: false)
        case .notDetermined:
            guard askPermission, await notificationsAllowed(askPermission: true) else {
                return .needsPermission(canAsk: !askPermission)
            }
        @unknown default:
            return .needsPermission(canAsk: false)
        }

        do {
            let content = notificationContent(for: alarm, body: "It's \(alarm.spokenTime). Time to start the day.")
            try await addNotifications(for: alarm, prefix: notificationPrefix, content: content)
            return .scheduled
        } catch {
            return .failed("Couldn't set the alarm: \(error.localizedDescription)")
        }
    }

    private static func title(for alarm: Alarm) -> String {
        let label = alarm.label.trimmingCharacters(in: .whitespacesAndNewlines)
        return label.isEmpty ? "Wake up" : label
    }

    private static func notificationContent(for alarm: Alarm, body: String) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = title(for: alarm)
        content.body = body
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        return content
    }

    private static func notificationsAllowed(askPermission: Bool) async -> Bool {
        let center = UNUserNotificationCenter.current()
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            guard askPermission else { return false }
            return (try? await center.requestAuthorization(options: [.alert, .sound])) == true
        default:
            return false
        }
    }

    /// One request per repeat day (or one daily/once request), all sharing `prefix`.
    private static func addNotifications(for alarm: Alarm, prefix: String, content: UNNotificationContent) async throws {
        let once = AlarmRepeatOption(repeatText: alarm.repeatText) == .once
        let days = AlarmTiming.weekdays(forRepeatText: alarm.repeatText)
        var triggers: [(String, DateComponents)] = []
        if once || days.count == 7 {
            triggers.append(("daily", DateComponents(hour: alarm.hour, minute: alarm.minute)))
        } else {
            for day in days.sorted() {
                triggers.append(("\(day)", DateComponents(hour: alarm.hour, minute: alarm.minute, weekday: day)))
            }
        }
        let center = UNUserNotificationCenter.current()
        for (suffix, components) in triggers {
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: !once)
            try await center.add(UNNotificationRequest(identifier: prefix + suffix, content: content, trigger: trigger))
        }
    }

    private static func removePending(prefix: String) async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
    }
}

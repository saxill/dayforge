import AlarmKit
import Foundation
import SwiftUI
import UserNotifications

/// Makes the Today alarm actually ring. On iOS 26 and later it is a system alarm (AlarmKit): it rings
/// through silent mode and Focus like the Clock app. Earlier versions get a notification with sound.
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
        let title = alarm.label.trimmingCharacters(in: .whitespacesAndNewlines)
        let resource = LocalizedStringResource("\(title.isEmpty ? "Wake up" : title)")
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
            return .scheduled
        } catch {
            return .failed("Couldn't set the alarm: \(error.localizedDescription)")
        }
    }

    // MARK: Notifications (before iOS 26)

    private static func applyWithNotifications(_ alarm: Alarm, askPermission: Bool) async -> Status {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(notificationPrefix) })
        guard alarm.isOn else { return .off }

        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            break
        case .denied:
            return .needsPermission(canAsk: false)
        case .notDetermined:
            guard askPermission else { return .needsPermission(canAsk: true) }
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else {
                return .needsPermission(canAsk: false)
            }
        @unknown default:
            return .needsPermission(canAsk: false)
        }

        let content = UNMutableNotificationContent()
        let title = alarm.label.trimmingCharacters(in: .whitespacesAndNewlines)
        content.title = title.isEmpty ? "Wake up" : title
        content.body = "It's \(alarm.spokenTime). Time to start the day."
        content.sound = .default
        content.interruptionLevel = .timeSensitive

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
        do {
            for (suffix, components) in triggers {
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: !once)
                try await center.add(UNNotificationRequest(identifier: notificationPrefix + suffix, content: content, trigger: trigger))
            }
            return .scheduled
        } catch {
            return .failed("Couldn't set the alarm: \(error.localizedDescription)")
        }
    }
}

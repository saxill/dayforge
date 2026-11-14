import Foundation
import UserNotifications

/// Free Apple IDs sign apps for 7 days. Once the profile lapses the app will not launch,
/// but notifications already scheduled with iOS still fire. So every launch reads the
/// profile's expiry date and schedules "reinstall me" reminders around it.
enum ExpiryReminder {
    private static let prefix = "dayforge.expiry."
    private static let daysAfterExpiry = 5

    /// Expiry of the provisioning profile this build was signed with, or nil for
    /// simulator or App Store builds (no embedded profile).
    static func profileExpiry() -> Date? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8)) else { return nil }
        let plist = data.subdata(in: start.lowerBound..<end.upperBound)
        guard let dict = try? PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any]
        else { return nil }
        return dict["ExpirationDate"] as? Date
    }

    /// Replaces any earlier reminders. Does nothing unless notifications are already
    /// allowed; it never asks for permission itself.
    static func reschedule(now: Date = Date(), calendar: Calendar = .current) async {
        guard let expiry = profileExpiry() else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })

        var fireDates: [(String, Date, String)] = []
        let day: TimeInterval = 24 * 3600
        fireDates.append(("before", expiry.addingTimeInterval(-day), "Dayforge expires tomorrow. Plug in your iPhone and run reinstall-ios.sh on the Mac."))
        for n in 0...daysAfterExpiry {
            var parts = calendar.dateComponents([.year, .month, .day], from: expiry.addingTimeInterval(Double(n) * day))
            parts.hour = 10
            if let date = calendar.date(from: parts), date > expiry {
                fireDates.append(("after\(n)", date, "Dayforge has expired. Plug in your iPhone and run reinstall-ios.sh on the Mac to bring it back."))
            }
        }

        for (id, date, body) in fireDates where date > now {
            let content = UNMutableNotificationContent()
            content.title = "Reinstall Dayforge"
            content.body = body
            content.sound = .default
            let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let request = UNNotificationRequest(identifier: prefix + id, content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
            try? await center.add(request)
        }
    }
}

import SwiftUI
import UserNotifications

@main
struct DayforgeApp: App {
    init() {
        // Set before launch finishes so a tap that opened the app is delivered here.
        UNUserNotificationCenter.current().delegate = NotificationRouter.shared
        Task { await ExpiryReminder.reschedule() }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.light)
        }
    }
}

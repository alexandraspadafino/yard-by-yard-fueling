import SwiftUI
import UserNotifications
import YardCore

/// Alerts on this phone only. They're handed to iOS ahead of time, so they arrive with the app closed and no signal.
@Observable
final class Reminders: NSObject, UNUserNotificationCenterDelegate {
    /// True when the person has turned notifications off for this app.
    private(set) var areBlocked = false
    @ObservationIgnored private var planned: [Reminder] = []
    @ObservationIgnored private var raceName = ""
    @ObservationIgnored private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
    }

    /// Replaces everything planned before.
    func plan(_ reminders: [Reminder], for name: String) {
        guard reminders != planned || name != raceName else { return }
        planned = reminders
        raceName = name
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
        for (i, reminder) in reminders.enumerated() where reminder.at > .now {
            let content = UNMutableNotificationContent()
            content.title = "Nothing logged for \(Self.text(reminder.quiet))"
            content.body = "\(name). Open the app to log what the athlete has had."
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, reminder.at.timeIntervalSinceNow), repeats: false)
            center.add(UNNotificationRequest(identifier: "reminder-\(i)", content: content, trigger: trigger))
        }
    }

    /// Asks the first time only. iOS remembers the answer.
    @MainActor func ask() async {
        if await center.notificationSettings().authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            // Alerts planned before the answer were refused, so plan them again.
            let (reminders, name) = (planned, raceName)
            planned = []
            plan(reminders, for: name)
        }
        await check()
    }

    @MainActor func check() async { areBlocked = await center.notificationSettings().authorizationStatus == .denied }

    private static func text(_ time: TimeInterval) -> String {
        let f = DateComponentsFormatter()
        f.unitsStyle = .full
        f.allowedUnits = time < 60 ? [.second] : [.hour, .minute]
        return f.string(from: time) ?? ""
    }

    // Shown even when the app is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) { done([.banner, .sound, .list]) }
}

/// Shown wherever a reminder is chosen but the phone won't deliver it.
struct BlockedNote: View {
    @Environment(\.openURL) private var openURL
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.reminders.areBlocked {
            VStack(spacing: 8) {
                Text("Notifications are off for this app, so the reminder can't alert you.").font(.yard(13.5, bold: true))
                Button("Turn on in Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
                .buttonStyle(OutlineButton())
            }
        }
    }
}

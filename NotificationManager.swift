import UserNotifications

final class NotificationManager {
    static let shared = NotificationManager()
    private init() {}

    private struct Spec {
        let id: String
        let hour: Int
        let minute: Int
        let body: String
    }

    private let schedule: [Spec] = [
        Spec(id: "kitchen",        hour: 21, minute: 0,  body: "Time to close the kitchen. Clean up now while you have energy."),
        Spec(id: "teethBrushed",   hour: 21, minute: 10, body: "Go brush your teeth."),
        Spec(id: "piano",          hour: 22, minute: 0,  body: "Laptop time is over. Go to the piano."),
        Spec(id: "pianoFollowUp",  hour: 22, minute: 15, body: "Still up there?"),
        Spec(id: "bed",            hour: 23, minute: 0,  body: "Are you in bed? Tap to close out tonight.")
    ]

    func scheduleNightly() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()

        for spec in schedule {
            let content = UNMutableNotificationContent()
            content.title = "Evening Watch"
            content.body = spec.body
            content.sound = .default

            var components = DateComponents()
            components.hour = spec.hour
            components.minute = spec.minute

            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            let request = UNNotificationRequest(identifier: spec.id, content: content, trigger: trigger)
            center.add(request)
        }
    }

    func cancelAll() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    func reschedule() {
        scheduleNightly()
    }

    func cancelPianoFollowUp() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ["pianoFollowUp"])
    }
}

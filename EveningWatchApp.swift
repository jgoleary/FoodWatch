import SwiftUI
import UserNotifications

@main
struct EveningWatchApp: App {
    init() {
        StreakStore.shared.resetPhasesIfNewDay()
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .task {
                    let granted = (try? await UNUserNotificationCenter.current()
                        .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
                    if granted {
                        NotificationManager.shared.scheduleNightly()
                    }
                }
        }
    }
}

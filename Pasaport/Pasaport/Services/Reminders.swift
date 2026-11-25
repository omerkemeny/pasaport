import Foundation
import UserNotifications

/// Daily "time to practice" reminder, delivered as a local notification (no server).
enum Reminders {
    private static let id = "pasaport.daily-reminder"

    /// Asks for permission if needed and schedules the reminder. Calls back with `false` when the user declined.
    static func enable(hour: Int, minute: Int, lang: AppLang, completion: @escaping (Bool) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                guard granted else { completion(false); return }
                schedule(hour: hour, minute: minute, lang: lang)
                completion(true)
            }
        }
    }

    /// (Re)schedules the repeating reminder; call again after the time or the language changes.
    static func schedule(hour: Int, minute: Int, lang: AppLang) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let content = UNMutableNotificationContent()
        content.title = lang == .he ? "Râsu מחכה לך" : "Râsu is waiting"
        content.body = lang == .he
            ? "חמש דקות רומנית היום מקרבות אותך לדרכון. Hai să învățăm!"
            : "Five minutes of Romanian today gets you closer to the passport. Hai să învățăm!"
        content.sound = .default
        var when = DateComponents()
        when.hour = min(max(hour, 0), 23)
        when.minute = min(max(minute, 0), 59)
        let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    static func disable() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    /// Keeps the system schedule in line with the saved profile (call at launch).
    static func sync(profile: Profile) {
        if profile.reminderOn {
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
                schedule(hour: profile.reminderHour, minute: profile.reminderMinute, lang: profile.lang)
            }
        } else {
            disable()
        }
    }
}

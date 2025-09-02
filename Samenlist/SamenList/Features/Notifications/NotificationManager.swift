import Foundation
import UserNotifications

/// Eenvoudige helper voor lokale notificaties
enum NotificationManager {

    // Vraag toestemming. Roep je al aan in SettingsView wanneer de toggle aan gaat,
    // maar je kunt dit ook hier handmatig gebruiken.
    static func requestPermission(completion: ((Bool) -> Void)? = nil) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { ok, _ in
            completion?(ok)
        }
    }

    // Melding bij toevoegen
    static func scheduleItemAdded(name: String, category: String?, store: String?) {
        let body = makeBody(prefix: "Nieuw item", name: name, category: category, store: store)
        schedule(title: "Toegevoegd", body: body, id: "added-\(UUID().uuidString)")
    }

    // Melding bij afvinken
    static func scheduleItemChecked(name: String, category: String?, store: String?) {
        let body = makeBody(prefix: "Afgevinkt", name: name, category: category, store: store)
        schedule(title: "Item afgevinkt", body: body, id: "checked-\(UUID().uuidString)")
    }

    // MARK: intern

    private static func makeBody(prefix: String, name: String, category: String?, store: String?) -> String {
        var parts: [String] = [name]
        if let c = category, !c.isEmpty { parts.append("· \(c)") }
        if let s = store, !s.isEmpty { parts.append("· \(s)") }
        return "\(prefix): \(parts.joined(separator: " "))"
    }

    private static func schedule(title: String, body: String, id: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = "samenlist-updates"

        // Korte delay zodat je de banner ziet, ook als je direct na de actie zit
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.3, repeats: false)
        let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }
}

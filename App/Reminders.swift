import Foundation
import UserNotifications

/// Lokalne powiadomienia. Listę liczy strona (funkcja reminders), tu tylko podmieniamy ją w całości.
@MainActor
enum Reminders {
    private static let prefix = "plan-"
    private static var center: UNUserNotificationCenter { .current() }

    static func state() async -> String {
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral: return "ok"
        case .notDetermined: return "ask"
        default: return "no"
        }
    }

    static func ask() async { _ = try? await center.requestAuthorization(options: [.alert, .sound]) }

    static func replace(with list: [[String: Any]]) async {
        let old = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: old)
        guard await state() == "ok" else { return }
        for item in list {
            guard let id = item["id"] as? String, let title = item["title"] as? String,
                  let hour = item["h"] as? Int, let minute = item["m"] as? Int else { continue }
            var when = DateComponents(hour: hour, minute: minute)
            when.weekday = item["wd"] as? Int
            await add(prefix + id, title, item["body"] as? String ?? "",
                      UNCalendarNotificationTrigger(dateMatching: when, repeats: true))
        }
        await addExpiry()
    }

    /// Dzień przed końcem ważności podpisu przypomina o odświeżeniu w AltStore.
    private static func addExpiry() async {
        guard let end = Status.expires else { return }
        let left = end.timeIntervalSinceNow - 86_400
        guard left > 60 else { return }
        await add(prefix + "waznosc", "Odśwież aplikację Progress", "Jutro aplikacja wygaśnie. Otwórz AltStore przy włączonym komputerze.",
                  UNTimeIntervalNotificationTrigger(timeInterval: left, repeats: false))
    }

    /// Koniec przerwy między seriami albo skupienia. sec = 0 odwołuje.
    static func timer(_ body: [String: Any]) async {
        guard let name = body["id"] as? String else { return }
        let id = "licznik-" + name
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard let sec = body["sec"] as? Int, sec > 0, await state() == "ok" else { return }
        await add(id, body["title"] as? String ?? "Progress", body["body"] as? String ?? "",
                  UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(sec), repeats: false))
    }

    private static func add(_ id: String, _ title: String, _ text: String, _ trigger: UNNotificationTrigger) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = text
        content.sound = .default
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

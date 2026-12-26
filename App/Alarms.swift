import AlarmKit
import Foundation
import SwiftUI

@available(iOS 26.0, *)
nonisolated struct WakeAlarm: AlarmMetadata {}

/// Jeden tygodniowy alarm na pobudkę. Działa od iOS 26 i nie wymaga osobnego uprawnienia w podpisie.
@MainActor
enum Alarms {
    private static let id = UUID(uuidString: "7B0C5B2E-3C1D-4B57-9A53-6D1F0E2A9C41")!
    private static let signatureKey = "alarm"
    private static let days: [Locale.Weekday] = [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]

    static var state: String {
        guard #available(iOS 26.0, *) else { return "old" }
        switch AlarmManager.shared.authorizationState {
        case .authorized: return "ok"
        case .notDetermined: return "ask"
        default: return "no"
        }
    }

    static var isSet: Bool {
        guard #available(iOS 26.0, *) else { return false }
        return ((try? AlarmManager.shared.alarms) ?? []).contains { $0.id == id }
    }

    static func ask() async {
        guard #available(iOS 26.0, *) else { return }
        _ = try? await AlarmManager.shared.requestAuthorization()
    }

    /// plan: h, m i days (1 = niedziela ... 7 = sobota); nil usuwa alarm.
    static func set(_ plan: [String: Any]?) async {
        guard #available(iOS 26.0, *) else { return }
        guard let plan, let hour = plan["h"] as? Int, let minute = plan["m"] as? Int,
              let picked = plan["days"] as? [Int], !picked.isEmpty else {
            if isSet { try? AlarmManager.shared.cancel(id: id) }
            UserDefaults.standard.removeObject(forKey: signatureKey)
            return
        }
        let signature = "\(hour):\(minute) \(picked.sorted())"
        // Bez zmian nie ruszamy alarmu, bo mógłby właśnie dzwonić.
        if isSet, UserDefaults.standard.string(forKey: signatureKey) == signature { return }
        guard state == "ok" else { return }
        if isSet { try? AlarmManager.shared.cancel(id: id) }

        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(title: "Pobudka", secondaryButton: nil, secondaryButtonBehavior: nil)
        } else {
            alert = AlarmPresentation.Alert(title: "Pobudka",
                                            stopButton: AlarmButton(text: "Wyłącz", textColor: .white, systemImageName: "stop.circle"),
                                            secondaryButton: nil, secondaryButtonBehavior: nil)
        }
        let attributes = AlarmAttributes<WakeAlarm>(presentation: AlarmPresentation(alert: alert), metadata: WakeAlarm(),
                                                    tintColor: Color(red: 0.776, green: 0.949, blue: 0.235))
        let weekdays = picked.filter { (1...7).contains($0) }.map { days[$0 - 1] }
        let schedule = Alarm.Schedule.relative(.init(time: .init(hour: hour, minute: minute), repeats: .weekly(weekdays)))
        let configuration = AlarmManager.AlarmConfiguration<WakeAlarm>(schedule: schedule, attributes: attributes)
        do {
            _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
            UserDefaults.standard.set(signature, forKey: signatureKey)
        } catch {
            UserDefaults.standard.removeObject(forKey: signatureKey)
        }
    }
}

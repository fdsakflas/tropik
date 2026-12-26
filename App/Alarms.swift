import ActivityKit
import AlarmKit
import AppIntents
import SwiftUI

nonisolated struct WakeAlarm: AlarmMetadata {}

/// Przycisk przy dzwoniącym budziku. Otwiera ekran, na którym serię wyłącza przytrzymanie.
struct WstajeIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Wyłącz serię budzików"
    static let isDiscoverable = false
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        Przerwanie.wspolne.pobudka = true
        return .result()
    }
}

/// Alarmy w iPhonie. Systemowe przesunięcie wycisza jeden dzwonek i nie da się go usunąć, dlatego reszta serii to osobne alarmy.
@MainActor
enum Alarms {
    private static let zapis = "alarmy"
    private static let days: [Locale.Weekday] = [.sunday, .monday, .tuesday, .wednesday, .thursday, .friday, .saturday]

    static var state: String {
        switch AlarmManager.shared.authorizationState {
        case .authorized: return "ok"
        case .notDetermined: return "ask"
        default: return "no"
        }
    }
    /// Pyta o zgodę. Zwraca opis błędu, gdy iPhone w ogóle nie pokazał pytania.
    static func ask() async -> String? {
        do { _ = try await AlarmManager.shared.requestAuthorization(); return nil } catch { return "\(error)" }
    }

    private static var wszystkie: [Alarm] { (try? AlarmManager.shared.alarms) ?? [] }
    static var dzwoni: Bool { wszystkie.contains { $0.state == .alerting } }
    static func ucisz() { for a in wszystkie where a.state == .alerting { try? AlarmManager.shared.stop(id: a.id) } }

    /// Woła `zmiana` przy każdej zmianie alarmów, gdy aplikacja jest otwarta.
    static func sledz(_ zmiana: () -> Void) async {
        for await _ in AlarmManager.shared.alarmUpdates { zmiana() }
    }

    /// Dopisuje brakujące alarmy i usuwa zbędne. Pozostałych nie rusza, bo mogą właśnie dzwonić. Fałsz, gdy czegoś nie udało się ustawić.
    static func ustaw(_ plan: [Dzwonek]) async -> Bool {
        let stare = UserDefaults.standard.dictionary(forKey: zapis) as? [String: String] ?? [:]
        let sa = Set(wszystkie.map(\.id))
        var nowe: [String: String] = [:], ok = true
        for d in plan {
            if let t = stare[d.klucz], let id = UUID(uuidString: t), sa.contains(id) { nowe[d.klucz] = t; continue }
            let id = UUID()
            do {
                guard state == "ok" else { throw CancellationError() }
                _ = try await AlarmManager.shared.schedule(id: id, configuration: konfiguracja(d))
                nowe[d.klucz] = id.uuidString
            } catch { ok = false }
        }
        let zostaja = Set(nowe.values)
        for id in sa where !zostaja.contains(id.uuidString) { try? AlarmManager.shared.cancel(id: id) }
        UserDefaults.standard.set(nowe, forKey: zapis)
        return ok
    }

    private static func konfiguracja(_ d: Dzwonek) -> AlarmManager.AlarmConfiguration<WakeAlarm> {
        let alert = AlarmPresentation.Alert(title: "Pobudka",
                                            secondaryButton: AlarmButton(text: "Wstaję", textColor: .black, systemImageName: "sun.max"),
                                            secondaryButtonBehavior: .custom)
        let attributes = AlarmAttributes<WakeAlarm>(presentation: AlarmPresentation(alert: alert), metadata: WakeAlarm(), tintColor: .limonka)
        let schedule: Alarm.Schedule
        if let k = d.data, let dzien = Calendar.current.date(bySettingHour: d.minuta / 60, minute: d.minuta % 60, second: 0, of: Dane.data(k)) {
            schedule = .fixed(dzien)
        } else {
            schedule = .relative(.init(time: .init(hour: d.minuta / 60, minute: d.minuta % 60), repeats: .weekly(d.dni.sorted().map { days[$0] })))
        }
        return .init(schedule: schedule, attributes: attributes, secondaryIntent: WstajeIntent())
    }
}

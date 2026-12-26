import CoreMotion
import Foundation

/// Kroki z czujnika ruchu. Nie wymaga HealthKit; iOS pamięta ostatnie 7 dni.
@MainActor
enum Steps {
    private static let pedometer = CMPedometer()

    static var state: String {
        guard CMPedometer.isStepCountingAvailable() else { return "no" }
        switch CMPedometer.authorizationStatus() {
        case .authorized: return "ok"
        case .notDetermined: return "ask"
        default: return "no"
        }
    }

    /// Słownik "2026-12-25": kroki. Dni bez danych są pominięte.
    static func lastWeek() async -> [String: Int] {
        guard CMPedometer.isStepCountingAvailable() else { return [:] }
        let calendar = Calendar.current
        let now = Date()
        var out: [String: Int] = [:]
        for back in 0..<7 {
            guard let day = calendar.date(byAdding: .day, value: -back, to: calendar.startOfDay(for: now)),
                  let next = calendar.date(byAdding: .day, value: 1, to: day) else { continue }
            if let steps = await count(from: day, to: min(next, now)), steps > 0 { out[key(day)] = steps }
        }
        return out
    }

    private static func count(from: Date, to: Date) async -> Int? {
        await withCheckedContinuation { done in
            pedometer.queryPedometerData(from: from, to: to) { data, _ in
                done.resume(returning: data?.numberOfSteps.intValue)
            }
        }
    }

    private static func key(_ date: Date) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

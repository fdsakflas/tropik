import AppIntents
import Foundation

/// Dane z opaski: skrót czyta je ze Zdrowia i przekazuje tutaj, bo przy darmowym podpisie aplikacja nie ma dostępu do HealthKit.
/// Zapisujemy surowe próbki, a sumowanie i liczenie nocy robi strona (pullBand w index.html).
enum Band {
    static let changed = Notification.Name("opaska-zmiana")
    private static let limit = 10_000
    private static var folder: URL { URL.applicationSupportDirectory.appendingPathComponent("Tropik", isDirectory: true) }
    private static var file: URL { folder.appendingPathComponent("opaska.json") }

    static func read() -> [String: Any]? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    static func write(_ raw: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: raw)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        NotificationCenter.default.post(name: changed, object: nil)
    }

    static func clear() { try? FileManager.default.removeItem(at: file) }

    static func times(_ dates: [Date]?) -> [Double] {
        (dates ?? []).prefix(limit).map { ($0.timeIntervalSince1970 * 1000).rounded() }
    }

    static func texts(_ values: [String]?) -> [String] {
        (values ?? []).prefix(limit).map { String($0.prefix(40)) }
    }
}

/// Działa w tle i nie otwiera aplikacji, dlatego automatyzacja „Progress jest otwierany” nie zapętla się.
struct SaveBandData: AppIntent {
    static let title: LocalizedStringResource = "Zapisz dane z opaski"
    static let description = IntentDescription("Przekazuje do Progress kroki i sen odczytane ze Zdrowia.")
    static let openAppWhenRun = false

    @Parameter(title: "Kroki: wartości") var stepValues: [String]?
    @Parameter(title: "Kroki: daty początkowe") var stepDates: [Date]?
    @Parameter(title: "Sen: daty początkowe") var sleepStarts: [Date]?
    @Parameter(title: "Sen: daty końcowe") var sleepEnds: [Date]?
    @Parameter(title: "Sen: wartości") var sleepKinds: [String]?

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let values = Band.texts(stepValues), dates = Band.times(stepDates)
        let starts = Band.times(sleepStarts), ends = Band.times(sleepEnds)
        try Band.write(["at": (Date().timeIntervalSince1970 * 1000).rounded(),
                        "v": values, "d": dates, "s": starts, "e": ends, "k": Band.texts(sleepKinds)])
        guard values.count == dates.count, starts.count == ends.count else {
            return .result(value: "Pola w skrócie nie pasują do siebie. Sprawdź je z instrukcją w Progress.")
        }
        return .result(value: "Odebrano zapisy ze Zdrowia. Kroki: \(values.count), sen: \(starts.count).")
    }
}

import AppIntents
import Foundation

/// Dane z opaski: skrót czyta je ze Zdrowia i przekazuje tutaj, bo przy darmowym podpisie aplikacja nie ma dostępu do HealthKit.
/// Zapisujemy surowe próbki, a sumowanie i liczenie nocy robi BandMath.
enum Band {
    static let changed = Notification.Name("opaska-zmiana")
    private static let limit = 10_000
    private static var folder: URL { URL.applicationSupportDirectory.appendingPathComponent("Tropik", isDirectory: true) }
    private static var file: URL { folder.appendingPathComponent("opaska.json") }

    static func read() -> [String: Any]? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    private static func write(_ raw: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: raw)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: file, options: .atomic)
        NotificationCenter.default.post(name: changed, object: nil)
    }

    static func clear() { try? FileManager.default.removeItem(at: file) }

    /// Dopisuje jedną część danych, a drugą zostawia.
    static func save(_ part: [String: Any]) throws {
        var all = read() ?? ["v": [String](), "d": [Double](), "s": [Double](), "e": [Double](), "k": [String]()]
        all.merge(part) { $1 }
        all["at"] = (Date().timeIntervalSince1970 * 1000).rounded()
        try write(all)
    }

    static func lines(_ text: String?) -> [String] {
        (text ?? "").split(whereSeparator: \.isNewline).prefix(limit)
            .map { String($0.trimmingCharacters(in: .whitespaces).prefix(60)) }.filter { !$0.isEmpty }
    }

    /// Skróty domyślnie wysyłają samą datę. Bez godzin nie da się policzyć snu.
    static func hasTime(_ texts: [String]) -> Bool { texts.isEmpty || texts.contains { $0.contains(/\d:\d{2}/) } }

    /// Skróty zapisują daty w języku telefonu, na przykład „26 gru 2026 o 08:00”.
    static func times(_ texts: [String]) -> [Double] {
        let styles: [(DateFormatter.Style, DateFormatter.Style)] = [(.medium, .short), (.long, .short), (.short, .short), (.medium, .medium), (.long, .medium)]
        let formats = styles.map { style in
            let f = DateFormatter()
            f.dateStyle = style.0
            f.timeStyle = style.1
            return f
        }
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)
        return texts.compactMap { text in
            let date = (try? Date(text, strategy: .iso8601)) ?? formats.lazy.compactMap { $0.date(from: text) }.first
                ?? detector?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))?.date
            return date.map { ($0.timeIntervalSince1970 * 1000).rounded() }
        }
    }
}

/// Obie czynności działają w tle i nie otwierają aplikacji, dlatego automatyzacja „Gdy otwarto Progress” nie zapętla się.
/// Listy przychodzą jako tekst: jedna próbka w wierszu.
struct SaveBandSteps: AppIntent {
    static let title: LocalizedStringResource = "Zapisz kroki z opaski"
    static let description = IntentDescription("Przekazuje do Progress kroki odczytane ze Zdrowia.")
    static let openAppWhenRun = false

    @Parameter(title: "Wartość", inputConnectionBehavior: .connectToPreviousIntentResult) var values: String?
    @Parameter(title: "Data początkowa") var dates: String?

    static var parameterSummary: some ParameterSummary { Summary("Zapisz kroki \(\.$values) z dat \(\.$dates)") }

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let values = Band.lines(values), texts = Band.lines(dates), dates = Band.times(texts)
        try Band.save(["v": values, "d": dates])
        guard values.count == dates.count else {
            return .result(value: "Nie udało się odczytać kroków. Wartości: \(values.count), daty: \(dates.count) z \(texts.count). \(texts.first ?? "")")
        }
        return .result(value: "Odebrane zapisy kroków: \(values.count).")
    }
}

struct SaveBandSleep: AppIntent {
    static let title: LocalizedStringResource = "Zapisz sen z opaski"
    static let description = IntentDescription("Przekazuje do Progress sen odczytany ze Zdrowia.")
    static let openAppWhenRun = false

    @Parameter(title: "Wartość", inputConnectionBehavior: .connectToPreviousIntentResult) var kinds: String?
    @Parameter(title: "Data początkowa") var starts: String?
    @Parameter(title: "Data końcowa") var ends: String?

    static var parameterSummary: some ParameterSummary { Summary("Zapisz sen \(\.$kinds) od \(\.$starts) do \(\.$ends)") }

    func perform() async throws -> some IntentResult & ReturnsValue<String> {
        let texts = Band.lines(starts), endTexts = Band.lines(ends)
        guard Band.hasTime(texts), Band.hasTime(endTexts) else {
            return .result(value: "Daty snu przyszły bez godzin. W obu polach dat dotknij zmiennej i ustaw „Format czasu” na „Krótki”.")
        }
        let starts = Band.times(texts), ends = Band.times(endTexts)
        try Band.save(["s": starts, "e": ends, "k": Band.lines(kinds)])
        guard starts.count == ends.count, starts.count == texts.count else {
            return .result(value: "Nie udało się odczytać snu. Początki: \(starts.count) z \(texts.count), końce: \(ends.count). \(texts.first ?? "")")
        }
        return .result(value: "Odebrane zapisy snu: \(starts.count).")
    }
}

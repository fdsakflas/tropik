import Foundation

struct Cwiczenie: Decodable, Identifiable, Hashable {
    let id, name, muscles, tip: String, hold: Bool, tempo: [Double], words: [String], weights: Bool, harder: String
}

/// Jedno ćwiczenie w planie: ile serii, zakres powtórzeń lub sekund i przerwa.
struct Pozycja: Decodable, Identifiable, Hashable {
    var id: String, sets, low, high: Int, seconds: Bool, note: String, rest: Int
    var cwiczenie: Cwiczenie { Plan.cwiczenie(id) }
    var ile: String { "\(sets) × \(low)–\(high)\(seconds ? " s" : "")\(note.isEmpty ? "" : " " + note)" }
}

/// Plan treningów i opisy ćwiczeń z pliku cwiczenia.json.
enum Plan {
    struct Pompki: Decodable { let id: String, low, high: Int }
    private struct Plik: Decodable { let exercises: [Cwiczenie], plans: [String: [Pozycja]], push: [String: [Pompki]], levels: [String] }

    private static let plik: Plik = {
        guard let url = Bundle.main.url(forResource: "cwiczenia", withExtension: "json"), let d = try? Data(contentsOf: url),
              let p = try? JSONDecoder().decode(Plik.self, from: d) else { fatalError("Brak cwiczenia.json") }
        return p
    }()
    static let typy = ["A", "B", "C"]
    static var cwiczenia: [Cwiczenie] { plik.exercises }
    static var poziomy: [String] { plik.levels }
    static func pozycje(_ typ: String) -> [Pozycja] { plik.plans[typ] ?? [] }
    static func pompki(_ id: String) -> [Pompki]? { plik.push[id] }
    static func cwiczenie(_ id: String) -> Cwiczenie { plik.exercises.first { $0.id == id } ?? plik.exercises[1] }
    static let drazek: Set = ["podchwyt", "nachwyt", "zwis"]
}

/// Odmiana po liczbie: 1 seria, 2 serie, 5 serii.
func odmiana(_ n: Int, _ a: String, _ b: String, _ c: String) -> String {
    if n == 1 { return a }
    return (2...4).contains(n % 10) && !(12...14).contains(n % 100) ? b : c
}

func czasSnu(_ h: Double) -> String {
    let m = Int((h * 60).rounded())
    return m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min"
}

func godzina(_ minuty: Int) -> String {
    let m = (minuty % 1440 + 1440) % 1440
    return String(format: "%d:%02d", m / 60, m % 60)
}

import Foundation
import Observation

/// Te same dane, które zapisywała poprzednia wersja (dane.json). Pola, których nowe ekrany nie znają, zostają nietknięte.
@Observable @MainActor
final class Dane {
    private(set) var raw: [String: Any]
    /// Zegar aplikacji. Przy zrzutach projektu można go ustawić argumentem -teraz.
    let przesuniecie: TimeInterval

    init() {
        let text = Store.read() ?? "{}"
        raw = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] ?? [:]
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        let set = UserDefaults.standard.string(forKey: "teraz").flatMap { f.date(from: $0) }
        przesuniecie = set.map { $0.timeIntervalSinceNow } ?? 0
    }

    var teraz: Date { Date().addingTimeInterval(przesuniecie) }
    var dzis: String { Self.klucz(teraz) }

    // MARK: zapis

    private func zapisz() {
        if let data = try? JSONSerialization.data(withJSONObject: raw), let text = String(data: data, encoding: .utf8) {
            _ = Store.write(text)
        }
    }

    private func slownik(_ key: String) -> [String: Any] { raw[key] as? [String: Any] ?? [:] }

    private func zmien(_ key: String, _ zmiana: (inout [String: Any]) -> Void) {
        var d = slownik(key)
        zmiana(&d)
        raw[key] = d
        zapisz()
    }

    // MARK: daty

    private static let format: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static func klucz(_ d: Date) -> String { format.string(from: d) }
    static func data(_ k: String) -> Date? { format.date(from: k) }
    func dzien(_ minus: Int) -> Date { Calendar.current.date(byAdding: .day, value: -minus, to: teraz) ?? teraz }
    private func roznica(_ a: String, _ b: String) -> Int {
        guard let x = Self.data(a), let y = Self.data(b) else { return 0 }
        return Calendar.current.dateComponents([.day], from: x, to: y).day ?? 0
    }
    /// Poniedziałek tygodnia, do którego należy dzień.
    private func tydzien(_ k: String) -> String {
        guard let d = Self.data(k) else { return k }
        let w = (Calendar.current.component(.weekday, from: d) + 5) % 7
        return Self.klucz(Calendar.current.date(byAdding: .day, value: -w, to: d) ?? d)
    }

    // MARK: sen i kroki

    var kroki: Int? { liczbaKrokow(dzis) }
    func liczbaKrokow(_ k: String) -> Int? { (slownik("steps")[k] as? NSNumber)?.intValue }
    func sen(_ k: String) -> Double? { ((slownik("sleep")[k] as? [String: Any])?["h"] as? NSNumber)?.doubleValue }
    var senDzis: Double? { sen(dzis) }
    var opaskaKiedy: Date? {
        (slownik("band")["at"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue / 1000) }
    }

    private var start: String { slownik("profile")["start"] as? String ?? dzis }
    var tygodnieOdStartu: Int { max(0, roznica(start, dzis) / 7) }

    /// Średnia z ostatnich dni sprzed tego tygodnia i 1000 kroków więcej, najwyżej 10 000.
    var celKrokow: Int? {
        guard tygodnieOdStartu >= 1 else { return nil }
        let mon = tydzien(dzis), all = slownik("steps").keys.filter { $0 != dzis }.sorted(), old = all.filter { $0 < mon }
        let v = (old.count >= 3 ? old : all).suffix(7).compactMap(liczbaKrokow)
        guard v.count >= 3 else { return nil }
        let avg = Double(v.reduce(0, +)) / Double(v.count)
        return min(10_000, max(3000, Int(((avg + 1000) / 500).rounded()) * 500))
    }

    /// 13–18 lat to 8–10 godzin snu. Dochodzimy do 9 po kwadransie na tydzień.
    var celSnu: Double {
        let v = slownik("sleep").keys.sorted().prefix(7).compactMap(sen)
        let base = v.isEmpty ? 7 : v.reduce(0, +) / Double(v.count)
        return min(9, max(8, ((base + 0.25 * Double(tygodnieOdStartu)) * 4).rounded() / 4))
    }
    var pobudka: Int { Self.minuty(slownik("profile")["wake"] as? String ?? "06:45") }
    var lozko: Int { ((pobudka - Int((celSnu * 60).rounded()) - 15) % 1440 + 1440) % 1440 }
    static func minuty(_ t: String) -> Int {
        let p = t.split(separator: ":").compactMap { Int($0) }
        return p.count == 2 ? p[0] * 60 + p[1] : 0
    }

    // MARK: trening

    private var sesje: [[String: Any]] { raw["sessions"] as? [[String: Any]] ?? [] }
    var dniTreningow: Set<String> { Set(sesje.compactMap { $0["date"] as? String }) }
    var treningiWTygodniu: Int { dniTreningow.filter { tydzien($0) == tydzien(dzis) }.count }
    var nastepnyTrening: String {
        guard let t = sesje.last?["type"] as? String else { return "A" }
        return ["A": "B", "B": "C"][t] ?? "A"
    }
    var dzisTrening: Bool {
        if dniTreningow.contains(dzis) { return true }
        return [2, 4, 6].contains(Calendar.current.component(.weekday, from: teraz)) && treningiWTygodniu < 3
            && !dniTreningow.contains(Self.klucz(dzien(1)))
    }

    // MARK: skupienie

    func skupienie(_ k: String) -> Int { (slownik("focusLog")[k] as? NSNumber)?.intValue ?? 0 }
    var sesja: Sesja? {
        let f = slownik("focus")
        guard let s = f["start"] as? NSNumber, let e = f["end"] as? NSNumber else { return nil }
        return Sesja(start: Date(timeIntervalSince1970: s.doubleValue / 1000), koniec: Date(timeIntervalSince1970: e.doubleValue / 1000),
                     co: f["co"] as? String ?? "Nauka")
    }

    func zacznijSkupienie(_ minuty: Int, co: String) {
        let now = Date().timeIntervalSince1970 * 1000
        raw["focus"] = ["start": now, "end": now + Double(minuty) * 60_000, "min": minuty, "co": co]
        zapisz()
        Task {
            await Reminders.ask()
            await Reminders.timer(["id": "skupienie", "sec": minuty * 60, "title": "Koniec skupienia", "body": "\(minuty) minut zrobione. Zrób sobie przerwę."])
        }
    }

    func zakonczSkupienie() {
        guard let s = sesja else { return }
        let m = max(0, Int(min(Date(), s.koniec).timeIntervalSince(s.start) / 60))
        raw["focus"] = NSNull()
        if m > 0 { zmien("focusLog") { $0[dzis] = skupienie(dzis) + m } } else { zapisz() }
        Task { await Reminders.timer(["id": "skupienie", "sec": 0]) }
    }

    // MARK: plan dnia

    var telefonOdlozony: Bool { ((slownik("phone")[dzis] as? [String: Any])?["n"] as? NSNumber)?.boolValue ?? false }

    func przelacz(_ p: Punkt) {
        switch p.id {
        case "telefon":
            zmien("phone") { var d = $0[dzis] as? [String: Any] ?? [:]; d["n"] = !telefonOdlozony; $0[dzis] = d }
        case "nauka", "wieczor":
            let id = p.id == "nauka" ? "nauka" : "wiecz"
            zmien("hab") {
                var log = $0["log"] as? [String: Any] ?? [:], day = log[dzis] as? [String: Any] ?? [:]
                if day[id] == nil { day[id] = 1 } else { day[id] = nil }
                log[dzis] = day
                $0["log"] = log
            }
        default: break
        }
    }

    private func nawyk(_ id: String) -> Bool {
        ((slownik("hab")["log"] as? [String: Any])?[dzis] as? [String: Any])?[id] != nil
    }

    var plan: [Punkt] {
        let rem = slownik("rem"), tren = Self.minuty((rem["train"] as? [String: Any])?["t"] as? String ?? "17:00")
        let nauka = Self.minuty(slownik("profile")["nauka"] as? String ?? "16:00")
        let bed = lozko < 720 ? lozko + 1440 : lozko
        var l = [Punkt(id: "nauka", tytul: "Nauka bez telefonu", opis: "25 minut, potem przerwa", minuta: nauka, ikona: "book",
                       zrobione: nawyk("nauka") || skupienie(dzis) >= 20)]
        if dzisTrening {
            l.append(Punkt(id: "trening", tytul: "Trening \(nastepnyTrening)", opis: "Około 25 minut w domu", minuta: tren, ikona: "figure.strengthtraining.functional",
                           zrobione: dniTreningow.contains(dzis)))
        }
        l.append(Punkt(id: "wieczor", tytul: "Plecak i ubranie na jutro", opis: "10 minut", minuta: bed - 90, ikona: "backpack", zrobione: nawyk("wiecz")))
        l.append(Punkt(id: "telefon", tytul: "Telefon poza pokojem", opis: "Na ładowarkę do rana", minuta: bed - 60, ikona: "iphone.slash", zrobione: telefonOdlozony))
        l.append(Punkt(id: "sen", tytul: "Sen", opis: "Cel \(celSnu.formatted(.number.precision(.fractionLength(0...2)))) h", minuta: bed, ikona: "moon", zrobione: false))
        return l.sorted { $0.minuta < $1.minuta }
    }

    var minutaTeraz: Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: teraz)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
    var nastepny: Punkt? { plan.first { !$0.zrobione && $0.minuta + 90 > minutaTeraz } }
}

struct Sesja {
    let start: Date, koniec: Date, co: String
}

struct Punkt: Identifiable {
    let id: String, tytul: String, opis: String, minuta: Int, ikona: String, zrobione: Bool
    var godzina: String { String(format: "%d:%02d", minuta / 60 % 24, minuta % 60) }
}

func czasSnu(_ h: Double) -> String {
    let m = Int((h * 60).rounded())
    return m % 60 == 0 ? "\(m / 60) h" : "\(m / 60) h \(m % 60) min"
}

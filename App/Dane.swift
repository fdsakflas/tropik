import Foundation
import Observation

/// Jedyny magazyn danych: słownik z pliku dane.json. Pola, których aplikacja nie zna, zostają nietknięte.
@Observable @MainActor
final class Dane {
    var raw: [String: Any]
    /// Fałsz, gdy plik istnieje, ale nie da się go odczytać. Wtedy niczego nie nadpisujemy.
    private(set) var zapisDziala: Bool
    /// Krótka wiadomość na górze ekranu, na przykład o nowej odznace.
    var wiadomosc: String?
    @ObservationIgnored let przesuniecie: TimeInterval
    /// iPhone nie przyjął wszystkich alarmów.
    private(set) var budzikBlad = false
    @ObservationIgnored private var podpisPlanu = ""
    @ObservationIgnored private var ustawianie: Task<Void, Never>?

    init() {
        #if DEBUG
        if UserDefaults.standard.string(forKey: "czysto") != nil {
            Store.clear()
            UserDefaults.standard.removeObject(forKey: "przygotowanie-pokazane")
        }
        #endif
        let text = Store.read()
        zapisDziala = text != nil || !Store.exists
        raw = text.flatMap { (try? JSONSerialization.jsonObject(with: Data($0.utf8))) as? [String: Any] } ?? [:]
        #if DEBUG
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        przesuniecie = UserDefaults.standard.string(forKey: "teraz").flatMap { f.date(from: $0) }?.timeIntervalSinceNow ?? 0
        #else
        przesuniecie = 0
        #endif
        // Wcześniej budzik miał osobną godzinę. Teraz pobudka jest jedna, więc wygrywa godzina włączonego budzika.
        if var p = raw["profile"] as? [String: Any], let a = raw["alarm"] as? [String: Any], (a["on"] as? NSNumber)?.boolValue == true, let t = a["t"] as? String {
            p["wake"] = t
            raw["profile"] = p
        }
    }

    var teraz: Date { Date().addingTimeInterval(przesuniecie) }
    var dzis: String { Self.klucz(teraz) }

    // MARK: odczyt i zapis

    func slownik(_ k: String) -> [String: Any] { raw[k] as? [String: Any] ?? [:] }
    func lista(_ k: String) -> [[String: Any]] { raw[k] as? [[String: Any]] ?? [] }
    func tak(_ k: String, domyslnie: Bool = false) -> Bool { (raw[k] as? NSNumber)?.boolValue ?? domyslnie }

    func zapisz() {
        for nazwa in nadajOdznaki() { wiadomosc = "Nowa odznaka: \(nazwa)" }
        guard zapisDziala else { return }
        raw["v"] = 2
        zapisDziala = Store.write(tekst)
        odswiezPlan()
    }

    var tekst: String {
        (try? JSONSerialization.data(withJSONObject: raw, options: .sortedKeys)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }

    func ustaw(_ k: String, _ v: Any?) { raw[k] = v ?? NSNull(); zapisz() }

    /// Zmienia jedną część danych, na przykład "steps", i zapisuje.
    func zmien(_ k: String, _ zmiana: (inout [String: Any]) -> Void) {
        var d = slownik(k)
        zmiana(&d)
        raw[k] = d
        zapisz()
    }

    func zmienDzien(_ k: String, _ dzien: String, _ zmiana: (inout [String: Any]) -> Void) {
        zmien(k) {
            var d = $0[dzien] as? [String: Any] ?? [:]
            zmiana(&d)
            $0[dzien] = d.isEmpty ? nil : d
        }
    }

    /// Wczytuje kopię zapasową. Zwraca fałsz, gdy tekst nią nie jest.
    func wczytaj(_ text: String) -> Bool {
        guard let o = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any],
              o["profile"] is [String: Any], o["sessions"] is [[String: Any]] else { return false }
        raw = o
        zapisDziala = true
        zapisz()
        return true
    }

    func usunWszystko() {
        raw = [:]
        zapisDziala = true
        Band.clear()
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
    static func data(_ k: String) -> Date { format.date(from: k) ?? Date() }
    func dzien(_ minus: Int) -> Date { Calendar.current.date(byAdding: .day, value: -minus, to: teraz) ?? teraz }
    /// Klucze ostatnich siedmiu dni, od najstarszego.
    var tydzien7: [String] { (0..<7).reversed().map { Self.klucz(dzien($0)) } }
    static func cofnij(_ k: String, _ dni: Int) -> String {
        klucz(Calendar.current.date(byAdding: .day, value: -dni, to: data(k)) ?? data(k))
    }
    static func roznica(_ a: String, _ b: String) -> Int {
        Calendar.current.dateComponents([.day], from: data(a), to: data(b)).day ?? 0
    }
    /// Niedziela = 0, tak jak w zapisanych danych.
    static func dzienTygodnia(_ k: String) -> Int { Calendar.current.component(.weekday, from: data(k)) - 1 }
    /// Poniedziałek tygodnia, do którego należy dzień.
    static func tydzien(_ k: String) -> String { cofnij(k, (dzienTygodnia(k) + 6) % 7) }
    static func minuty(_ t: String) -> Int {
        let p = t.split(separator: ":").compactMap { Int($0) }
        return p.count == 2 ? p[0] * 60 + p[1] : 0
    }
    static func zapisGodziny(_ m: Int) -> String { String(format: "%02d:%02d", (m + 1440) % 1440 / 60, (m + 1440) % 60) }
    var minutaTeraz: Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: teraz)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    // MARK: profil

    var gotowe: Bool { (slownik("profile")["done"] as? NSNumber)?.boolValue ?? false }
    var imie: String {
        get { slownik("profile")["name"] as? String ?? "" }
        set { zmien("profile") { $0["name"] = newValue } }
    }
    private var start: String { slownik("profile")["start"] as? String ?? dzis }
    var poczatek: String { start }
    var tygodnieOdStartu: Int { max(0, Self.roznica(start, dzis) / 7) }
    var brakDrazka: Bool { get { tak("noBar", domyslnie: true) } set { ustaw("noBar", newValue) } }
    var brakHantli: Bool { get { tak("noDb", domyslnie: true) } set { ustaw("noDb", newValue) } }
    /// Pobudka ustawia też porę snu i godzinę budzika.
    var pobudka: Int {
        get { Self.minuty(slownik("profile")["wake"] as? String ?? "06:45") }
        set {
            let t = Self.zapisGodziny(newValue)
            var a = budzik
            a["t"] = t
            raw["alarm"] = a
            zmien("profile") { $0["wake"] = t }
        }
    }
    var godzinaNauki: Int {
        get { Self.minuty(slownik("profile")["nauka"] as? String ?? "16:00") }
        set { zmien("profile") { $0["nauka"] = Self.zapisGodziny(newValue) } }
    }

    func zacznijProfil(imie: String, pobudka: Int, poziom: Int, drazek: Bool, hantle: Bool) {
        raw["push"] = poziom
        raw["noBar"] = !drazek
        raw["noDb"] = !hantle
        zmien("profile") {
            $0["name"] = imie
            $0["wake"] = Self.zapisGodziny(pobudka)
            $0["start"] = $0["start"] as? String ?? dzis
            $0["done"] = true
        }
    }

    // MARK: skupienie

    func skupienie(_ k: String) -> Int { (slownik("focusLog")[k] as? NSNumber)?.intValue ?? 0 }
    var sesja: Sesja? { Sesja(slownik("focus")) }

    func zacznijSkupienie(_ minuty: Int, co: String) {
        let now = (Date().timeIntervalSince1970 * 1000).rounded()
        ustaw("focus", ["start": now, "end": now + Double(minuty) * 60_000, "min": minuty, "co": co] as [String: Any])
        Task {
            await Reminders.ask()
            await Reminders.timer(["id": "skupienie", "sec": minuty * 60, "title": "Koniec skupienia", "body": "\(minuty) minut zrobione. Zrób sobie przerwę."])
        }
    }

    func zakonczSkupienie() {
        guard let s = sesja else { return }
        let m = max(0, Int(min(Date(), s.koniec).timeIntervalSince(s.start) / 60)), k = Self.klucz(s.start.addingTimeInterval(przesuniecie))
        raw["focus"] = NSNull()
        if m > 0 { zmien("focusLog") { $0[k] = skupienie(k) + m } } else { zapisz() }
        Task { await Reminders.timer(["id": "skupienie", "sec": 0]) }
    }

    // MARK: przypomnienia

    func przypomnienie(_ k: String) -> [String: Any] {
        let domyslne: [String: [String: Any]] = [
            "water": ["on": false, "t": ["15:30", "17:30", "19:30"]], "train": ["on": false, "t": "17:00", "d": [1, 3, 5]],
            "night": ["on": false], "review": ["on": false, "t": "18:00"], "nauka": ["on": false],
            "passa": ["on": false, "t": "19:00", "text": ""],
        ]
        return (domyslne[k] ?? [:]).merging(slownik("rem")[k] as? [String: Any] ?? [:]) { $1 }
    }
    func zmienPrzypomnienie(_ k: String, _ zmiana: (inout [String: Any]) -> Void) {
        var p = przypomnienie(k)
        zmiana(&p)
        zmien("rem") { $0[k] = p }
    }
    var godzinaPassy: Int { Self.minuty(przypomnienie("passa")["t"] as? String ?? "19:00") }
    func wlaczone(_ k: String) -> Bool { (przypomnienie(k)["on"] as? NSNumber)?.boolValue ?? false }
    var wlasnePrzypomnienia: [[String: Any]] { slownik("rem")["own"] as? [[String: Any]] ?? [] }

    /// Pełna lista powiadomień. iOS dostaje ją w całości i podmienia poprzednią. wd: 1 = niedziela ... 7 = sobota.
    var powiadomienia: [[String: Any]] {
        var o: [[String: Any]] = []
        func dodaj(_ id: String, _ tytul: String, _ tekst: String, _ m: Int, _ wd: Int? = nil) {
            let x = (m + 1440) % 1440
            o.append(["id": id, "title": tytul, "body": tekst, "h": x / 60, "m": x % 60].merging(wd.map { ["wd": $0] } ?? [:]) { $1 })
        }
        if wlaczone("nauka") { dodaj("nauka", "Czas na naukę", "Zacznij od jednego bloku. Telefon ekranem do dołu.", godzinaNauki) }
        if wlaczone("water") {
            for (i, t) in (przypomnienie("water")["t"] as? [String] ?? []).enumerated() { dodaj("woda\(i)", "Szklanka wody", "Napij się i wracaj do swoich spraw.", Self.minuty(t)) }
        }
        if wlaczone("train") {
            for d in dniTreningowe { dodaj("trening\(d)", "Dziś trening", "Rozgrzewka zajmie 5 minut, reszta pójdzie sama.", godzinaTreningu, d + 1) }
        }
        if wlaczone("night") {
            for d in 0..<7 {
                let l = lozko(przed: d), m = (l + 1380) % 1440
                dodaj("telefon\(d)", "Odłóż telefon na noc", "Do łóżka o \(godzina(l)). Podłącz telefon poza pokojem.", m, (m >= 720 ? d + 6 : d) % 7 + 1)
            }
        }
        if wlaczone("passa") { dodaj("passa", "Czas na passę", "5 minut na TikToka. Stuknij, wiadomość jest gotowa.", godzinaPassy) }
        if budzikNaOpasce {
            for z in dzwonki where z.data == nil {
                for d in z.dni.sorted() { dodaj("pobudka\(z.minuta)-\(d)", "Pobudka", "Wyłącz budzik w Progress.", z.minuta, d + 1); o[o.count - 1]["cicho"] = true }
            }
        }
        if wlaczone("review") { dodaj("niedziela", "Niedziela w 5 minut", "Trzy krótkie pytania o Twój tydzień.", Self.minuty(przypomnienie("review")["t"] as? String ?? "18:00"), 1) }
        for x in wlasnePrzypomnienia { dodaj("wlasne-\(x["id"] ?? "")", x["n"] as? String ?? "", "", Self.minuty(x["t"] as? String ?? "18:00")) }
        return Array(o.prefix(60))
    }

    func odswiezPlan(zawsze: Bool = false) {
        guard gotowe else { return }
        let l = powiadomienia, alarmy = dzwonki
        let podpis = "\(l) \(alarmy.map(\.klucz))"
        guard zawsze || podpis != podpisPlanu else { return }
        podpisPlanu = podpis
        // Jedna zmiana naraz, żeby ten sam alarm nie ustawił się dwa razy.
        let poprzednie = ustawianie
        ustawianie = Task {
            await poprzednie?.value
            await Reminders.replace(with: l)
            budzikBlad = await !Alarms.ustaw(alarmy)
        }
    }
}

struct Sesja {
    let start: Date, koniec: Date, co: String

    init?(_ f: [String: Any]) {
        guard let s = f["start"] as? NSNumber, let e = f["end"] as? NSNumber else { return nil }
        start = Date(timeIntervalSince1970: s.doubleValue / 1000)
        koniec = Date(timeIntervalSince1970: e.doubleValue / 1000)
        co = f["co"] as? String ?? "Nauka"
    }
}

import Foundation

/// Trening w toku, zapisywany po każdej serii.
struct Szkic {
    var typ: String, cwiczenie: Int, seria: Int, serie: [String: [Int]], data: String, rozgrzewka: Bool, odpowiedzi: [String: Int]

    init(typ: String, data: String) {
        (self.typ, cwiczenie, seria, serie, self.data, rozgrzewka, odpowiedzi) = (typ, 0, 0, [:], data, false, [:])
    }
    init?(_ d: [String: Any]) {
        guard let t = d["type"] as? String, Plan.typy.contains(t) else { return nil }
        typ = t
        cwiczenie = (d["ex"] as? NSNumber)?.intValue ?? 0
        seria = (d["set"] as? NSNumber)?.intValue ?? 0
        serie = d["sets"] as? [String: [Int]] ?? [:]
        data = d["date"] as? String ?? ""
        rozgrzewka = (d["warm"] as? NSNumber)?.boolValue ?? false
        odpowiedzi = (d["chk"] as? [String: Any] ?? [:]).compactMapValues { ($0 as? NSNumber)?.intValue }
    }
    var slownik: [String: Any] {
        ["type": typ, "ex": cwiczenie, "set": seria, "sets": serie, "date": data, "warm": rozgrzewka, "chk": odpowiedzi]
    }
}

struct Podsumowanie {
    let typ: String, wiersze: [String]
}

extension Dane {
    var sesje: [[String: Any]] { lista("sessions") }
    private func serie(_ s: [String: Any], _ id: String) -> [Int]? {
        ((s["sets"] as? [String: Any])?[id] as? [NSNumber])?.map(\.intValue)
    }
    private var skroty: [String] { dziennik.filter { $0.value["tren"] as? String == "m" }.map(\.key) }
    /// Pełne treningi i wersje na 5 minut.
    var dniTreningow: Set<String> { Set(sesje.compactMap { $0["date"] as? String } + skroty) }
    var treningiWTygodniu: Int { treningi(wTygodniu: Self.tydzien(dzis)) }
    func treningi(wTygodniu t: String) -> Int { dniTreningow.filter { Self.tydzien($0) == t }.count }
    var dniTreningowe: [Int] {
        let d = przypomnienie("train")["d"] as? [Int] ?? []
        return d.isEmpty ? [1, 3, 5] : d
    }
    var godzinaTreningu: Int { Self.minuty(przypomnienie("train")["t"] as? String ?? "17:00") }
    var nastepnyTrening: String {
        guard let t = sesje.last?["type"] as? String, let i = Plan.typy.firstIndex(of: t) else { return "A" }
        return Plan.typy[(i + 1) % 3]
    }
    var trenowalDzis: Bool { sesje.contains { $0["date"] as? String == dzis } }
    var odpoczynek: Bool { sesje.contains { $0["date"] as? String == Self.klucz(dzien(1)) } }
    var treningZablokowany: Bool { trenowalDzis || odpoczynek || treningiWTygodniu >= 3 }
    /// Czy trening należy dziś do planu dnia.
    var dzisTrening: Bool { trenowalDzis || szkic != nil || (dniTreningowe.contains(Self.dzienTygodnia(dzis)) && !treningZablokowany) }
    var nastepnyDzien: String {
        let n = ["w niedzielę", "w poniedziałek", "we wtorek", "w środę", "w czwartek", "w piątek", "w sobotę"]
        for i in 1...7 {
            let w = Self.dzienTygodnia(Self.klucz(dzien(-i)))
            if dniTreningowe.contains(w) { return n[w] }
        }
        return ""
    }

    /// Tygodnie z rzędu, w których były co najmniej 2 treningi. Pauza niczego nie przerywa.
    var seriaTygodni: Int {
        var t = Self.tydzien(dzis), n = treningi(wTygodniu: t) >= 2 ? 1 : 0
        let pauzy = raw["pause"] as? [String] ?? []
        for _ in 0..<60 {
            t = Self.cofnij(t, 7)
            if treningi(wTygodniu: t) >= 2 { n += 1 } else if !pauzy.contains(t) { break }
        }
        return n
    }
    var pauzaWTygodniu: Bool { (raw["pause"] as? [String] ?? []).contains(Self.tydzien(dzis)) }
    /// Jedna pauza na trzy tygodnie.
    var moznaPauze: Bool {
        let t = Self.tydzien(dzis)
        return !(raw["pause"] as? [String] ?? []).contains { abs(Self.roznica($0, t)) < 21 }
    }
    func zrobPauze() { if moznaPauze { ustaw("pause", (raw["pause"] as? [String] ?? []) + [Self.tydzien(dzis)]) } }

    // MARK: plan

    var poziomPompek: Int {
        get { min(3, max(0, (raw["push"] as? NSNumber)?.intValue ?? 1)) }
        set { raw["pushHit"] = 0; ustaw("push", min(3, max(0, newValue))) }
    }
    var lzejszy: Bool { get { raw["light"] as? String == dzis } set { ustaw("light", newValue ? dzis : nil) } }
    private var przerwaDni: Int { (sesje.last?["date"] as? String).map { Self.roznica($0, dzis) } ?? 0 }
    private var najwyzejSerii: Int { tygodnieOdStartu < 2 || tygodnieOdStartu % 8 == 7 || przerwaDni >= 8 ? 2 : 99 }

    func pozycje(_ typ: String) -> [Pozycja] {
        Plan.pozycje(typ).map { e in
            var p = e
            if brakDrazka, Plan.drazek.contains(p.id) { p = Pozycja(id: "wioslo2", sets: 3, low: 10, high: 15, seconds: false, note: "", rest: 75) }
            if p.id == "pike", poziomPompek == 0 { p = Pozycja(id: "boki", sets: 3, low: 12, high: 15, seconds: false, note: "", rest: 60) }
            if let q = Plan.pompki(p.id)?[poziomPompek] { (p.id, p.low, p.high) = (q.id, q.low, q.high) }
            if p.id == "bulgarski", tygodnieOdStartu < 2 { p = Pozycja(id: "przysiad", sets: 2, low: 10, high: 15, seconds: false, note: "", rest: 75) }
            if lzejszy { p.sets = max(1, p.sets - 1) }
            p.sets = min(p.sets, najwyzejSerii)
            return p
        }
    }

    var uwagaDoPlanu: String {
        let w = tygodnieOdStartu, g = przerwaDni
        if g > 14 { return "Przerwa dłuższa niż 2 tygodnie: wracamy do 2 serii i spokojnego tempa." }
        if g >= 8 { return "Po przerwie: dziś 2 serie zamiast pełnych." }
        if w < 2 { return "Tygodnie 1–2: 2 serie. Zostaw w zapasie 3 powtórzenia." }
        if w % 8 == 7 { return "Co ósmy tydzień jest lżejszy: po 2 serie. Mięśnie wtedy nadrabiają odpoczynek." }
        return w >= 8 ? "Czas na trudniejsze wersje. Kończ serię, gdy zostają 2 powtórzenia w zapasie." : "Kończ serię, gdy zostają 2 powtórzenia w zapasie."
    }
    var krotkaNoc: Bool {
        if let s = senDzis, s < 6 { return true }
        return (0..<3).allSatisfy { (sen(Self.klucz(dzien($0))) ?? 9) < 6.5 }
    }

    // MARK: wyniki

    func ostatnio(_ id: String) -> [Int]? { sesje.reversed().lazy.compactMap { self.serie($0, id) }.first { !$0.isEmpty } }
    func rekord(_ ids: [String]) -> Int? { sesje.flatMap { s in ids.flatMap { serie(s, $0) ?? [] } }.max() }
    /// Najlepszy wynik z każdego treningu, w którym było któreś z ćwiczeń.
    func przebieg(_ ids: [String]) -> [(data: String, wynik: Int)] {
        sesje.compactMap { s in
            guard let d = s["date"] as? String, let m = ids.flatMap({ serie(s, $0) ?? [] }).max() else { return nil }
            return (d, m)
        }
    }
    func liczbaSerii(_ s: [String: Any]) -> Int { (s["sets"] as? [String: [Any]] ?? [:]).values.reduce(0) { $0 + $1.count } }
    /// Ostatnio każda seria doszła do górnego celu.
    func czasNaTrudniejsze(_ p: Pozycja) -> Bool { ostatnio(p.id).map { $0.count >= p.sets && $0.allSatisfy { $0 >= p.high } } ?? false }

    // MARK: trening w toku

    var szkic: Szkic? { Szkic(slownik("draft")) }
    func zapiszSzkic(_ s: Szkic?) { ustaw("draft", s?.slownik) }

    func zacznijTrening() {
        guard szkic == nil, !treningZablokowany else { return }
        zapiszSzkic(Szkic(typ: nastepnyTrening, data: dzis))
    }

    /// Wynik podpowiadany na start serii: poprzedni albo środek zakresu.
    func podpowiedz(_ p: Pozycja, seria: Int) -> Int {
        if let l = ostatnio(p.id) { return l[min(seria, l.count - 1)] }
        return p.seconds ? p.low : Int((Double(p.low + p.high) / 2).rounded())
    }

    /// Zapisuje trening i zwraca, co wyszło. Bez żadnej serii nic nie zapisuje.
    func zakonczTrening() -> Podsumowanie? {
        guard let s = szkic else { return nil }
        let zrobione = s.serie.filter { !$0.value.isEmpty }
        guard !zrobione.isEmpty else { zapiszSzkic(nil); return nil }
        var w: [String] = []
        for p in pozycje(s.typ) {
            guard let max = zrobione[p.id]?.max() else { continue }
            let j = p.cwiczenie.hold ? " s" : ""
            if let r = rekord([p.id]) {
                if max > r { w.append("Rekord: \(p.cwiczenie.name) \(max)\(j), poprzednio \(r)\(j)") }
            } else { w.append("\(p.cwiczenie.name): pierwszy wynik \(max)\(j)") }
        }
        if w.isEmpty { w = ["Bez nowych rekordów. Liczy się regularność."] }
        if let q = pozycje(s.typ).first(where: { $0.id.hasPrefix("pompki") && zrobione[$0.id] != nil }), let l = zrobione[q.id] {
            let trafione = l.count >= 2 && l.allSatisfy { $0 >= q.high } ? ((raw["pushHit"] as? NSNumber)?.intValue ?? 0) + 1 : 0
            raw["pushHit"] = trafione
            if trafione >= 2, poziomPompek < 3 {
                raw["push"] = poziomPompek + 1
                raw["pushHit"] = 0
                w.insert("Nowy poziom: pompki \(Plan.poziomy[poziomPompek])", at: 0)
            }
        }
        raw["sessions"] = sesje + [["date": s.data.isEmpty ? dzis : s.data, "type": s.typ, "sets": zrobione, "light": lzejszy, "chk": s.odpowiedzi] as [String: Any]]
        if lzejszy { raw["light"] = NSNull() }
        raw["draft"] = NSNull()
        for n in nadajOdznaki() { w.insert("Nowa odznaka: \(n)", at: 0) }
        zapisz()
        Task { await Reminders.timer(["id": "przerwa", "sec": 0]) }
        return Podsumowanie(typ: s.typ, wiersze: w)
    }

    // MARK: testy co 4 tygodnie

    var testy: [[String: Any]] { lista("tests") }
    var kluczTestu: String? {
        let w = tygodnieOdStartu, k = "t\(4 * (w / 4))"
        return w % 4 == 0 && !testy.contains { $0["k"] as? String == k } ? k : nil
    }
    static func nazwaTestu(_ k: String) -> String { k == "t0" ? "Test na start" : "Test, tydzień \(k.dropFirst())" }
    func zapiszTest(_ wyniki: [String: Int]) {
        guard let k = kluczTestu, !wyniki.isEmpty else { return }
        ustaw("tests", testy + [["k": k, "date": dzis].merging(wyniki) { $1 }])
    }
    private func test(_ k: String) -> Int { testy.compactMap { ($0[k] as? NSNumber)?.intValue }.max() ?? 0 }

    // MARK: odznaki za umiejętności i regularność

    struct Odznaka: Identifiable { let id, nazwa: String, wynik, cel: Int, drazek: Bool }

    var odznaki: [Odznaka] {
        func r(_ ids: String...) -> Int { rekord(ids) ?? 0 }
        let pelne = sesje.map { (serie($0, "pompki") ?? []).filter { $0 >= 15 }.count }.max() ?? 0
        let noce = slownik("phone").values.filter { (($0 as? [String: Any])?["n"] as? NSNumber)?.boolValue ?? false }.count
        let kroki = slownik("steps").values.filter { ($0 as? NSNumber)?.intValue ?? 0 >= 8000 }.count
        let nauka = slownik("focusLog").values.reduce(0) { $0 + (($1 as? NSNumber)?.intValue ?? 0) } / 60
        let male = dziennik.values.filter { $0.values.contains { $0 as? String == "m" } }.count
        let l: [(String, String, Int, Int, Bool)] = [
            ("sk300", "5 godzin skupienia", nauka, 5, false), ("noc10", "10 nocy bez telefonu", noce, 10, false),
            ("kro10", "10 dni po 8000 kroków", kroki, 10, false), ("min1", "Mała wersja zamiast odpuszczania", male, 1, false),
            ("rev4", "4 niedzielne podsumowania", slownik("rev").count, 4, false), ("t1", "Pierwszy trening", sesje.count, 1, false),
            ("p20", "20 pompek w serii", max(r("pompki"), test("pompki")), 20, false), ("p315", "3 serie po 15 pompek", pelne, 3, false),
            ("pk10", "10 pompek z biodrami w górze", r("pike"), 10, false), ("kr12", "12 pompek z nogami na krześle", r("pompki_wyzej"), 12, false),
            ("pod1", "Pierwsze podciągnięcie", test("podc"), 1, true), ("zw30", "30 sekund zwisu", max(r("zwis"), test("zwis")), 30, true),
            ("pl45", "45 sekund planku", max(r("plank"), test("front")), 45, false),
            ("t12", "12 treningów", sesje.count, 12, false), ("t30", "30 treningów", sesje.count, 30, false),
        ]
        return l.map { Odznaka(id: $0.0, nazwa: $0.1, wynik: $0.2, cel: $0.3, drazek: $0.4) }
    }
    func maOdznake(_ id: String) -> Bool { slownik("badges")[id] != nil }

    /// Dopisuje nowo zdobyte odznaki i zwraca ich nazwy.
    func nadajOdznaki() -> [String] {
        let nowe = odznaki.filter { !maOdznake($0.id) && $0.wynik >= $0.cel }
        guard !nowe.isEmpty else { return [] }
        var b = slownik("badges")
        for o in nowe { b[o.id] = dzis }
        raw["badges"] = b
        return nowe.map(\.nazwa)
    }
}

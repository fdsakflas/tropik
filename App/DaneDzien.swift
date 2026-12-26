import Foundation

struct Nawyk: Identifiable {
    let id, nazwa, opis, mala, ikona: String
}

struct Punkt: Identifiable {
    let id: String, tytul: String, opis: String, minuta: Int, ikona: String, zrobione: Bool
    var godz: String { godzina(minuta) }
}

enum StanNawyku { case zrobiony, maly, wolne, pusty }

/// Sen, kroki, nawyki, plan dnia i niedzielne podsumowanie.
extension Dane {
    // MARK: kroki i sen

    func liczbaKrokow(_ k: String) -> Int? { (slownik("steps")[k] as? NSNumber)?.intValue }
    var kroki: Int? { liczbaKrokow(dzis) }
    func sen(_ k: String) -> Double? { ((slownik("sleep")[k] as? [String: Any])?["h"] as? NSNumber)?.doubleValue }
    var senDzis: Double? { sen(dzis) }
    var senZOpaski: Bool { ((slownik("sleep")[dzis] as? [String: Any])?["band"] as? NSNumber)?.boolValue ?? false }

    /// Średnia z ostatnich dni sprzed tego tygodnia i 1000 kroków więcej, najwyżej 10 000.
    var celKrokow: Int? {
        guard tygodnieOdStartu >= 1 else { return nil }
        let mon = Self.tydzien(dzis), all = slownik("steps").keys.filter { $0 != dzis }.sorted(), old = all.filter { $0 < mon }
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

    func wpiszSen(lozko: Int, pobudka: Int) {
        var m = pobudka - lozko
        if m <= 0 { m += 1440 }
        zmien("sleep") { $0[dzis] = ["bed": Self.zapisGodziny(lozko), "wake": Self.zapisGodziny(pobudka), "h": (Double(m) / 6).rounded() / 10] as [String: Any] }
    }
    func wpiszKroki(_ n: Int?, _ k: String) { zmien("steps") { $0[k] = n } }

    /// Kroki z czujnika iPhone'a. Nigdy nie zmniejszają zapisanej liczby.
    func pobierzKroki() async {
        guard krokiTelefonu else { return }
        zapiszKroki(z: "stepsPhone", await Steps.lastWeek())
    }
    var krokiTelefonu: Bool { get { tak("phoneSteps", domyslnie: true) } set { ustaw("phoneSteps", newValue) } }

    /// Dzisiejszy wynik jednego urządzenia: "stepsPhone" albo "stepsBand".
    func kroki(z zrodlo: String) -> Int? { (slownik(zrodlo)[dzis] as? NSNumber)?.intValue }

    /// Każde urządzenie ma osobny wynik. Do celu liczy się większy, bo liczą te same kroki.
    func zapiszKroki(z zrodlo: String, _ nowe: [String: Int]) {
        var jedno = slownik(zrodlo), razem = slownik("steps"), zmiana = false
        for (k, n) in nowe {
            if n > (jedno[k] as? NSNumber)?.intValue ?? -1 { jedno[k] = n; zmiana = true }
            if n > liczbaKrokow(k) ?? -1 { razem[k] = n; zmiana = true }
        }
        guard zmiana else { return }
        raw[zrodlo] = jedno
        ustaw("steps", razem)
    }

    // MARK: opaska

    struct Opaska { let kiedy: Date, blad, kroki, sen: Bool }
    var opaska: Opaska? {
        let b = slownik("band")
        guard let at = b["at"] as? NSNumber else { return nil }
        func f(_ k: String) -> Bool { (b[k] as? NSNumber)?.boolValue ?? false }
        return Opaska(kiedy: Date(timeIntervalSince1970: at.doubleValue / 1000), blad: f("bad"), kroki: f("steps"), sen: f("sleep"))
    }
    var opaskaDziala: Bool { opaska.map { !$0.blad && ($0.kroki || $0.sen) } ?? false }
    var stanOpaski: String {
        guard let o = opaska else { return "Jeszcze niepołączona" }
        if o.blad { return "Skrót wymaga poprawki" }
        if !o.kroki, !o.sen { return "Skrót działa, ale Zdrowie nie ma danych" }
        return "Ostatnie dane: \(o.kiedy.formatted(.relative(presentation: .named)))"
    }

    /// Dane przysłane przez skrót. iPhone i opaska liczą te same kroki, więc zostaje większa liczba. Sen wpisany ręcznie zostaje.
    func pobierzOpaske() {
        guard let x = Band.read(), let at = x["at"] as? NSNumber, at != slownik("band")["at"] as? NSNumber,
              let v = x["v"] as? [String], let d = x["d"] as? [Double], let s = x["s"] as? [Double], let e = x["e"] as? [Double], let k = x["k"] as? [String] else { return }
        let nowe = BandMath.steps(values: v, dates: d, now: teraz), noce = BandMath.sleep(starts: s, ends: e, kinds: k, now: teraz)
        var sleep = slownik("sleep")
        zapiszKroki(z: "stepsBand", nowe)
        for (dzien, noc) in noce {
            let stary = sleep[dzien] as? [String: Any]
            if stary == nil || stary?["band"] != nil { sleep[dzien] = ["bed": noc.bed, "wake": noc.wake, "h": noc.hours, "band": 1] as [String: Any] }
        }
        raw["sleep"] = sleep
        ustaw("band", ["at": at, "bad": v.count != d.count || s.count != e.count, "steps": !nowe.isEmpty, "sleep": !noce.isEmpty] as [String: Any])
    }

    // MARK: nawyki

    static let nawyki = [
        Nawyk(id: "tren", nazwa: "Trening", opis: "3 razy w tygodniu", mala: "1 seria pompek i 1 seria przysiadów", ikona: "figure.strengthtraining.functional"),
        Nawyk(id: "tel", nazwa: "Telefon na noc poza pokojem", opis: "Godzinę przed snem na ładowarkę", mala: "Telefon wyciszony, daleko od łóżka", ikona: "iphone.slash"),
        Nawyk(id: "kroki", nazwa: "Kroki", opis: "", mala: "10 minut spaceru", ikona: "figure.walk"),
        Nawyk(id: "snia", nazwa: "Śniadanie z białkiem", opis: "Jajka, twaróg, jogurt albo wędlina", mala: "Jogurt albo kanapka z jajkiem", ikona: "fork.knife"),
        Nawyk(id: "nauka", nazwa: "Nauka bez telefonu", opis: "Jeden blok, telefon w innym pokoju", mala: "10 minut jednego przedmiotu", ikona: "book"),
        Nawyk(id: "wiecz", nazwa: "Wieczorna rutyna", opis: "Prysznic, zęby, plecak i ubranie na jutro", mala: "Umyte zęby i spakowany plecak", ikona: "backpack"),
        Nawyk(id: "moj", nazwa: "Coś własnego", opis: "Czytanie, rysowanie, instrument, co lubisz", mala: "5 minut", ikona: "star"),
    ]
    /// Zaznaczone nawyki według dnia: 1 = zrobione, "m" = wersja na 5 minut.
    var dziennik: [String: [String: Any]] { slownik("hab")["log"] as? [String: [String: Any]] ?? [:] }
    private var dodane: [String: Any] { slownik("hab")["add"] as? [String: Any] ?? [:] }
    func nawykOd(_ id: String) -> String? { ["tren", "tel", "kroki"].contains(id) ? poczatek : dodane[id] as? String }
    var mojeNawyki: [Nawyk] { Self.nawyki.filter { nawykOd($0.id) != nil } }
    var wolneNawyki: [Nawyk] { Self.nawyki.filter { nawykOd($0.id) == nil } }
    /// Trzy na start, potem kolejny co dwa tygodnie.
    var moznaDodacNawyk: Bool { !wolneNawyki.isEmpty && mojeNawyki.count < min(Self.nawyki.count, 3 + tygodnieOdStartu / 2) }
    func nazwa(_ n: Nawyk) -> String {
        let w = slownik("hab")["own"] as? String ?? ""
        return n.id == "moj" && !w.isEmpty ? w : n.nazwa
    }
    func dodajNawyk(_ id: String, wlasny: String = "") {
        guard moznaDodacNawyk else { return }
        zmien("hab") {
            var a = $0["add"] as? [String: Any] ?? [:]
            a[id] = dzis
            $0["add"] = a
            if id == "moj" { $0["own"] = wlasny }
        }
    }

    func telefonOdlozony(_ k: String) -> Bool { ((slownik("phone")[k] as? [String: Any])?["n"] as? NSNumber)?.boolValue ?? false }
    func jedzenie(_ pole: String, _ k: String? = nil) -> Bool { ((slownik("food")[k ?? dzis] as? [String: Any])?[pole] as? NSNumber)?.boolValue ?? false }
    func przelaczJedzenie(_ pole: String) {
        let v = jedzenie(pole) ? 0 : 1
        zmienDzien("food", dzis) { $0[pole] = v }
    }
    var woda: Int { get { (slownik("water")[dzis] as? NSNumber)?.intValue ?? 0 } set { zmien("water") { $0[dzis] = min(20, max(0, newValue)) } } }

    func stan(_ id: String, _ k: String) -> StanNawyku {
        let l = dziennik[k]?[id]
        let ok: Bool = switch id {
        case "tren": sesje.contains { $0["date"] as? String == k }
        case "tel": telefonOdlozony(k)
        case "kroki": liczbaKrokow(k).map { $0 >= celKrokow ?? 1 } ?? false
        case "snia": jedzenie("b", k)
        case "nauka": skupienie(k) >= 20 || (l as? NSNumber)?.intValue == 1
        default: (l as? NSNumber)?.intValue == 1
        }
        if ok { return .zrobiony }
        if l as? String == "m" { return .maly }
        return id == "tren" && (k != dzis || treningZablokowany) ? .wolne : .pusty
    }

    private func wpis(_ id: String, _ v: Any?) {
        zmien("hab") {
            var log = $0["log"] as? [String: Any] ?? [:], d = log[dzis] as? [String: Any] ?? [:]
            d[id] = v
            log[dzis] = d.isEmpty ? nil : d
            $0["log"] = log
        }
    }

    /// Zaznacza lub cofa nawyk. Trening i kroki liczą się same.
    func przelacz(_ id: String) {
        let zrobiony = stan(id, dzis) == .zrobiony
        switch id {
        case "tren", "kroki": return
        case "tel":
            zmienDzien("phone", dzis) { $0["n"] = zrobiony ? 0 : 1 }
            wpis(id, nil)
        case "snia":
            zmienDzien("food", dzis) { $0["b"] = zrobiony ? 0 : 1 }
            wpis(id, nil)
        case "nauka" where skupienie(dzis) >= 20: return
        default: wpis(id, zrobiony ? nil : 1)
        }
    }
    func zaliczPasse() { if stan("passa", dzis) != .zrobiony { wpis("passa", 1) } }
    func przelaczMala(_ id: String) { wpis(id, stan(id, dzis) == .maly ? nil : "m") }
    /// Nawyki, w których dziś można jeszcze zrobić małą wersję.
    var maleWersje: [Nawyk] {
        mojeNawyki.filter { let s = stan($0.id, dzis); return s == .pusty || s == .maly }
    }
    func opisNawyku(_ n: Nawyk) -> String {
        let s = stan(n.id, dzis)
        if s == .maly { return "Wersja na 5 minut zaliczona" }
        if s == .pusty, n.id != "tren", nawykOd(n.id) ?? dzis < dzis, stan(n.id, Self.cofnij(dzis, 1)) == .pusty {
            return "Wczoraj wypadło. Dziś wystarczy: \(n.mala.prefix(1).lowercased() + n.mala.dropFirst())."
        }
        switch n.id {
        case "tren": return "\(treningiWTygodniu) z 3 w tym tygodniu"
        case "kroki": return (kroki?.formatted() ?? "Jeszcze brak") + (celKrokow.map { " z \($0.formatted())" } ?? ", na razie tylko mierzysz")
        default: return n.opis
        }
    }

    struct Wlasny: Identifiable { let id, nazwa: String }
    var wlasneNawyki: [Wlasny] {
        lista("own").compactMap { d in (d["id"] as? String).flatMap { i in (d["n"] as? String).map { Wlasny(id: i, nazwa: $0) } } }
    }
    private var wlasneDzis: [String] { slownik("ownLog")[dzis] as? [String] ?? [] }
    func wlasnyZrobiony(_ id: String) -> Bool { wlasneDzis.contains(id) }
    func przelaczWlasny(_ id: String) {
        let l = wlasneDzis
        zmien("ownLog") { $0[dzis] = l.contains(id) ? l.filter { $0 != id } : l + [id] }
    }
    func dodajWlasny(_ n: String) { ustaw("own", lista("own") + [["id": "o" + UUID().uuidString.prefix(8), "n": n]]) }
    func usunWlasny(_ id: String) { ustaw("own", lista("own").filter { $0["id"] as? String != id }) }

    // MARK: plan dnia

    var plan: [Punkt] {
        let bed = lozko < 720 ? lozko + 1440 : lozko
        var l: [Punkt] = []
        // Sobota zostaje wolna od nauki.
        if Self.dzienTygodnia(dzis) != 6 {
            l.append(Punkt(id: "nauka", tytul: "Nauka bez telefonu", opis: "25 minut, potem przerwa", minuta: godzinaNauki, ikona: "book", zrobione: stan("nauka", dzis) != .pusty))
        }
        if dzisTrening {
            l.append(Punkt(id: "tren", tytul: "Trening \(trenowalDzis ? sesje.last?["type"] as? String ?? "" : szkic?.typ ?? nastepnyTrening)", opis: "Około 25 minut w domu", minuta: godzinaTreningu, ikona: "figure.strengthtraining.functional", zrobione: trenowalDzis))
        }
        if wlaczone("passa") {
            l.append(Punkt(id: "passa", tytul: "Czas na passę", opis: "5 minut na TikToka", minuta: godzinaPassy, ikona: "flame", zrobione: stan("passa", dzis) == .zrobiony))
        }
        l.append(Punkt(id: "wiecz", tytul: "Plecak i ubranie na jutro", opis: "10 minut", minuta: bed - 90, ikona: "backpack", zrobione: stan("wiecz", dzis) != .pusty))
        l.append(Punkt(id: "tel", tytul: "Telefon poza pokojem", opis: "Na ładowarkę do rana", minuta: bed - 60, ikona: "iphone.slash", zrobione: stan("tel", dzis) != .pusty))
        l.append(Punkt(id: "sen", tytul: "Sen", opis: "Cel \(czasSnu(celSnu))", minuta: bed, ikona: "moon", zrobione: false))
        return l.sorted { $0.minuta < $1.minuta }
    }
    /// Najbliższa rzecz do zrobienia. Nauka i trening czekają dłużej, bo można je nadrobić wieczorem.
    var nastepny: Punkt? {
        let m = minutaTeraz, wieczor = (lozko < 720 ? lozko + 1440 : lozko) - 90
        return plan.first { p in
            guard !p.zrobione, p.id != "sen", p.id != "passa" else { return false }
            return p.id == "nauka" || p.id == "tren" ? m < wieczor : p.minuta + 90 > m
        }
    }

    // MARK: niedziela w 5 minut

    /// Tydzień do podsumowania: w niedzielę bieżący, w poniedziałek i wtorek poprzedni.
    var tydzienDoPodsumowania: String? {
        let w = Self.dzienTygodnia(dzis), t = Self.tydzien(dzis), k = w == 0 ? t : w <= 2 ? Self.cofnij(t, 7) : nil
        return k.flatMap { slownik("rev")[$0] == nil && Self.roznica(poczatek, Self.cofnij($0, -6)) >= 3 ? $0 : nil }
    }
    func podsumuj(_ k: String, _ a: String, _ b: String, _ c: String) { zmien("rev") { $0[k] = ["a": a, "b": b, "c": c, "date": dzis] } }
    var zmianaNaTenTydzien: String? {
        let c = (slownik("rev")[Self.cofnij(Self.tydzien(dzis), 7)] as? [String: Any])?["c"] as? String
        return c?.isEmpty == false ? c : nil
    }
    struct Tydzien { let treningi, noce, skupienie: Int, kroki: Int?, sen: Double? }
    func statystyki(_ k: String) -> Tydzien {
        let d = (0..<7).map { Self.cofnij(k, -$0) }, s = d.compactMap(sen), n = d.compactMap(liczbaKrokow)
        return Tydzien(treningi: treningi(wTygodniu: k), noce: d.filter(telefonOdlozony).count, skupienie: d.map(skupienie).reduce(0, +),
                       kroki: n.isEmpty ? nil : n.reduce(0, +) / n.count, sen: s.isEmpty ? nil : s.reduce(0, +) / Double(s.count))
    }

    var tekstDlaRodzica: String {
        let s = seriaTygodni, t = statystyki(Self.tydzien(dzis)), p = rekord(["pompki", "pompki_wyzej", "pompki_wolne", "pompki_trudne"])
        var o = ["Progress. Ten tydzień:", "Skupienie: \(t.skupienie) min", "Treningi: \(t.treningi) z 3"]
        if let k = t.kroki { o.append("Kroki, średnio: \(k.formatted())") }
        if let h = t.sen { o.append("Sen, średnio: \(czasSnu((h * 4).rounded() / 4))") }
        if s > 0 { o.append("Seria: \(s) \(odmiana(s, "tydzień", "tygodnie", "tygodni"))") }
        if let p { o.append("Rekord pompek: \(p)") }
        return o.joined(separator: "\n")
    }
}

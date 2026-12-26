import Foundation

/// Jeden alarm w iPhonie: co tydzień w wybrane dni (0 = niedziela) albo raz w danym dniu.
struct Dzwonek: Hashable {
    let minuta: Int
    var dni: Set<Int> = []
    var data: String?

    var klucz: String { "\(minuta) " + (data ?? dni.sorted().map(String.init).joined()) }
}

/// Budzik z osobną godziną na każdy dzień i serią dzwonków.
extension Dane {
    var budzik: [String: Any] { ["on": false, "t": "06:45", "d": [1, 2, 3, 4, 5], "n": 3, "gap": 3].merging(slownik("alarm")) { $1 } }
    var budzikWlaczony: Bool { (budzik["on"] as? NSNumber)?.boolValue ?? false }
    var budzikDni: [Int] { budzik["d"] as? [Int] ?? [] }
    var ileDzwonkow: Int {
        get { min(5, max(1, (budzik["n"] as? NSNumber)?.intValue ?? 3)) }
        set { zmien("alarm") { $0["n"] = newValue } }
    }
    var odstepDzwonkow: Int {
        get { min(15, max(1, (budzik["gap"] as? NSNumber)?.intValue ?? 3)) }
        set { zmien("alarm") { $0["gap"] = newValue } }
    }
    var budzikNaOpasce: Bool {
        get { (budzik["band"] as? NSNumber)?.boolValue ?? true }
        set { zmien("alarm") { $0["band"] = newValue } }
    }

    /// Godzina wstawania w danym dniu tygodnia. Dzień bez własnej godziny bierze zwykłą pobudkę.
    func pobudka(dnia d: Int) -> Int { (budzik["times"] as? [String: String])?[String(d)].map(Self.minuty) ?? pobudka }
    func ustawPobudke(_ minuta: Int, dnia d: Int) {
        zmien("alarm") {
            var t = $0["times"] as? [String: String] ?? [:]
            t[String(d)] = Self.zapisGodziny(minuta)
            $0["times"] = t
        }
    }
    func przelaczDzienBudzika(_ d: Int, _ on: Bool) {
        let dni = budzikDni.filter { $0 != d } + (on ? [d] : [])
        zmien("alarm") { $0["d"] = dni.sorted() }
    }

    /// Minuty wszystkich dzwonków serii. Po północy są większe niż 1440.
    func seria(dnia d: Int) -> [Int] { (0..<ileDzwonkow).map { pobudka(dnia: d) + $0 * odstepDzwonkow } }
    private var dzisDzien: Int { Self.dzienTygodnia(dzis) }
    private var budzikOdwolany: Bool { budzik["off"] as? String == dzis }

    /// Alarmy, które mają być ustawione w iPhonie. Po wyłączeniu serii jej dalsze dzwonki przechodzą na przyszły tydzień.
    var dzwonki: [Dzwonek] {
        guard budzikWlaczony else { return [] }
        var tygodniowe: [Int: Set<Int>] = [:], raz: [Dzwonek] = []
        for d in budzikDni {
            for m in seria(dnia: d) {
                if d == dzisDzien, budzikOdwolany, m > minutaTeraz {
                    raz.append(Dzwonek(minuta: m % 1440, data: Self.cofnij(dzis, -7 - m / 1440)))
                } else {
                    tygodniowe[m % 1440, default: []].insert((d + m / 1440) % 7)
                }
            }
        }
        return tygodniowe.map { Dzwonek(minuta: $0.key, dni: $0.value) }.sorted { $0.minuta < $1.minuta } + raz
    }

    /// Seria już się zaczęła i jeszcze zadzwoni.
    var budzikCzeka: Bool {
        guard budzikWlaczony, budzikDni.contains(dzisDzien), !budzikOdwolany else { return false }
        let s = seria(dnia: dzisDzien)
        return (s.first ?? 0) <= minutaTeraz && minutaTeraz < s.last ?? 0
    }
    var koniecSerii: String { godzina(seria(dnia: dzisDzien).last ?? 0) }

    func wylaczPobudke() {
        Alarms.ucisz()
        zmien("alarm") { $0["off"] = dzis }
    }

    var najblizszyBudzik: String? {
        guard budzikWlaczony else { return nil }
        let nazwy = ["niedziela", "poniedziałek", "wtorek", "środa", "czwartek", "piątek", "sobota"]
        for i in 0...7 {
            let d = (dzisDzien + i) % 7, m = pobudka(dnia: d)
            guard budzikDni.contains(d), i > 0 || m > minutaTeraz else { continue }
            return (i == 0 ? "dziś" : i == 1 ? "jutro" : nazwy[d]) + ", " + godzina(m)
        }
        return nil
    }

    // MARK: pora snu

    /// Do łóżka przed pobudką w danym dniu.
    func lozko(przed d: Int) -> Int {
        let wstaje = budzikWlaczony && budzikDni.contains(d) ? pobudka(dnia: d) : pobudka
        return (wstaje - Int((celSnu * 60).rounded()) - 15 + 2880) % 1440
    }
    /// Najbliższa pora snu. Do czwartej rano chodzi jeszcze o tę samą noc.
    var lozko: Int { lozko(przed: minutaTeraz < 240 ? dzisDzien : (dzisDzien + 1) % 7) }
}

import XCTest
@testable import Tropik

/// Dane w formacie poprzedniej wersji aplikacji (ze strony w środku).
@MainActor
final class DaneTesty: XCTestCase {
    private var plik: URL { URL.applicationSupportDirectory.appendingPathComponent("Tropik/dane.json") }

    private func stare() -> [String: Any] {
        func k(_ n: Int) -> String { Dane.klucz(Calendar.current.date(byAdding: .day, value: -n, to: Date())!) }
        return [
            "v": 2, "profile": ["name": "Test", "wake": "06:30", "start": k(20), "done": true],
            "sessions": [["date": k(9), "type": "A", "sets": ["pompki": [12, 11], "wioslo2": [10, 10]], "light": false],
                         ["date": k(5), "type": "B", "sets": ["pike": [8, 8]], "light": false]],
            "steps": [k(3): 5000, k(2): 6000, k(1): 7000], "sleep": [k(1): ["bed": "22:30", "wake": "06:30", "h": 8]],
            "phone": [k(1): ["n": 1]], "badges": ["t1": k(9)], "push": 1, "noBar": true, "noDb": true, "nieznane": ["x": 1],
            "alarm": ["on": true, "t": "07:10", "d": [1, 2, 3]],
        ]
    }

    private func dane(_ d: [String: Any]) throws -> Dane {
        try FileManager.default.createDirectory(at: plik.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: d).write(to: plik)
        return Dane()
    }

    func testStareDaneZostaja() throws {
        let d = try dane(stare())
        XCTAssertTrue(d.gotowe)
        XCTAssertEqual(d.imie, "Test")
        XCTAssertEqual(d.pobudka, 7 * 60 + 10)
        XCTAssertEqual(d.sesje.count, 2)
        XCTAssertEqual(d.nastepnyTrening, "C")
        XCTAssertEqual(d.rekord(["pompki"]), 12)
        d.woda = 3
        let po = Dane()
        XCTAssertEqual(po.woda, 3)
        XCTAssertEqual(po.sesje.count, 2)
        XCTAssertEqual((po.slownik("nieznane")["x"] as? NSNumber)?.intValue, 1)
        XCTAssertTrue(po.maOdznake("t1"))
        XCTAssertEqual(po.liczbaKrokow(Dane.klucz(po.dzien(1))), 7000)
    }

    func testUszkodzonyPlikNieJestNadpisywany() throws {
        try? FileManager.default.removeItem(at: plik.deletingLastPathComponent().appendingPathComponent("dane-kopia.json"))
        try FileManager.default.createDirectory(at: plik.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{\"zepsute".utf8).write(to: plik)
        let d = Dane()
        d.woda = 5
        XCTAssertFalse(d.zapisDziala)
        XCTAssertEqual(try String(contentsOf: plik, encoding: .utf8), "{\"zepsute")
    }

    func testTreningOdPoczatkuDoKonca() throws {
        var s = stare()
        s["sessions"] = []
        let d = try dane(s)
        XCTAssertFalse(d.treningZablokowany)
        d.zacznijTrening()
        var szkic = try XCTUnwrap(d.szkic)
        XCTAssertEqual(szkic.typ, "A")
        for p in d.pozycje("A") { szkic.serie[p.id] = Array(repeating: p.high, count: p.sets) }
        d.zapiszSzkic(szkic)
        XCTAssertNotNil(d.zakonczTrening())
        XCTAssertNil(d.szkic)
        XCTAssertTrue(d.trenowalDzis)
        XCTAssertTrue(d.treningZablokowany)
        XCTAssertEqual(Dane().sesje.count, 1)
    }

    func testSkupienieZapisujeMinuty() throws {
        var s = stare()
        let t = Date().timeIntervalSince1970 * 1000
        s["focus"] = ["start": t - 30 * 60_000, "end": t - 5 * 60_000, "co": "Nauka"]
        let d = try dane(s)
        XCTAssertFalse(Przerwanie.trwaNauka)
        let dzien = Dane.klucz(try XCTUnwrap(d.sesja).start)
        d.zakonczSkupienie()
        XCTAssertNil(d.sesja)
        XCTAssertEqual(d.skupienie(dzien), 25)
    }

    func testKazdeCwiczenieZPlanuIstnieje() throws {
        let d = try dane(stare()), znane = Set(Plan.cwiczenia.map(\.id))
        for bar in [true, false] {
            d.brakDrazka = bar
            for poziom in 0...3 {
                d.poziomPompek = poziom
                for t in Plan.typy {
                    XCTAssertFalse(d.pozycje(t).isEmpty)
                    for p in d.pozycje(t) {
                        XCTAssertTrue(znane.contains(p.id), p.id)
                        XCTAssertNotNil(UIImage(named: "th_" + p.id), p.id)
                    }
                }
            }
        }
    }

    func testKrokiZDwochUrzadzen() throws {
        let d = try dane(stare())
        d.zapiszKroki(z: "stepsPhone", [d.dzis: 4210])
        d.zapiszKroki(z: "stepsBand", [d.dzis: 60])
        XCTAssertEqual(d.kroki, 4210)
        XCTAssertEqual(d.kroki(z: "stepsPhone"), 4210)
        XCTAssertEqual(d.kroki(z: "stepsBand"), 60)
        d.zapiszKroki(z: "stepsBand", [d.dzis: 5000])
        XCTAssertEqual(Dane().kroki, 5000)
    }

    /// Dzisiejszy dzień tygodnia z pobudką za chwilę lub przed chwilą.
    private func zBudzikiem(za minuty: Int) throws -> Dane {
        let d = try dane(stare()), m = d.minutaTeraz + minuty
        try XCTSkipIf(m < 0 || m > 1400, "Zbyt blisko północy")
        d.zmien("alarm") { $0 = ["on": true, "d": Array(0..<7), "n": 3, "gap": 5] }
        for x in 0..<7 { d.ustawPobudke(600, dnia: x) }
        d.ustawPobudke(m, dnia: Dane.dzienTygodnia(d.dzis))
        return d
    }

    func testBudzikMaInneGodzinyIDzwonki() throws {
        let d = try dane(stare())
        d.zmien("alarm") { $0 = ["on": true, "d": [1, 2, 3]] }
        for (x, m) in [(1, 390), (2, 430), (3, 430)] { d.ustawPobudke(m, dnia: x) }
        XCTAssertEqual(d.seria(dnia: 1), [390, 393, 396])
        XCTAssertEqual(Set(d.dzwonki), [Dzwonek(minuta: 390, dni: [1]), Dzwonek(minuta: 393, dni: [1]), Dzwonek(minuta: 396, dni: [1]),
                                        Dzwonek(minuta: 430, dni: [2, 3]), Dzwonek(minuta: 433, dni: [2, 3]), Dzwonek(minuta: 436, dni: [2, 3])])
        XCTAssertEqual(d.lozko(przed: 2) - d.lozko(przed: 1), 40)
        d.ustawPobudke(1439, dnia: 1)
        XCTAssertTrue(d.dzwonki.contains(Dzwonek(minuta: 2, dni: [2])))
    }

    func testPrzytrzymanieOdwolujeTylkoDzisiejszaSerie() throws {
        let d = try zBudzikiem(za: -2), dow = Dane.dzienTygodnia(d.dzis), s = d.seria(dnia: dow)
        XCTAssertTrue(d.budzikCzeka)
        d.wylaczPobudke()
        XCTAssertFalse(d.budzikCzeka)
        XCTAssertTrue(d.dzwonki.contains(Dzwonek(minuta: s[0], dni: [dow])))
        for m in s.dropFirst() {
            XCTAssertFalse(d.dzwonki.contains { $0.minuta == m && $0.dni.contains(dow) })
            XCTAssertTrue(d.dzwonki.contains(Dzwonek(minuta: m, data: Dane.cofnij(d.dzis, -7))))
        }
        XCTAssertTrue(d.dzwonki.contains { $0.minuta == 600 && $0.dni.count == 6 })
    }

    func testBudzikPrzedCzasemNieCzeka() throws {
        XCTAssertFalse(try zBudzikiem(za: 10).budzikCzeka)
        XCTAssertFalse(try zBudzikiem(za: -30).budzikCzeka)
    }

    func testPowiadomieniaMieszczaSieWLimicie() throws {
        let d = try zBudzikiem(za: 10)
        d.ileDzwonkow = 5
        for k in ["nauka", "water", "train", "night", "review", "passa"] { d.zmienPrzypomnienie(k) { $0["on"] = true } }
        XCTAssertLessThanOrEqual(d.powiadomienia.count, 60)
        XCTAssertTrue(d.powiadomienia.contains { $0["id"] as? String == "passa" })
        XCTAssertEqual(Set(d.powiadomienia.compactMap { $0["id"] as? String }).count, d.powiadomienia.count)
    }

    func testKopia() throws {
        let d = try dane(stare()), kopia = d.tekst
        XCTAssertFalse(d.wczytaj("cokolwiek"))
        d.usunWszystko()
        XCTAssertFalse(d.gotowe)
        XCTAssertTrue(d.wczytaj(kopia))
        XCTAssertEqual(d.sesje.count, 2)
    }
}

final class OpaskaTesty: XCTestCase {
    private func ms(_ g: Int, _ m: Int, dzien: Int = 0) -> Double {
        let d = Calendar.current.date(byAdding: .day, value: -dzien, to: Date())!
        return Calendar.current.date(bySettingHour: g, minute: m, second: 0, of: d)!.timeIntervalSince1970 * 1000
    }

    func testLiczby() {
        XCTAssertEqual(BandMath.number("1 234"), 1234)
        XCTAssertEqual(BandMath.number("1234,0"), 1234)
        XCTAssertEqual(BandMath.number("1,234"), 1234)
        XCTAssertEqual(BandMath.number("56 count"), 56)
        XCTAssertNil(BandMath.number("brak"))
    }

    func testKroki() {
        let s = BandMath.steps(values: ["100", "250"], dates: [ms(8, 0), ms(9, 0)], now: Date())
        XCTAssertEqual(s[Dane2.dzis], 350)
        XCTAssertTrue(BandMath.steps(values: ["1"], dates: [], now: Date()).isEmpty)
    }

    func testSenBezCzuwania() {
        let n = BandMath.sleep(starts: [ms(23, 0, dzien: 1), ms(3, 0), ms(3, 20)], ends: [ms(3, 0), ms(3, 20), ms(6, 20)],
                               kinds: ["Głęboki", "Przebudzenie", "REM"], now: Date())[Dane2.dzis]
        XCTAssertEqual(n?.bed, "23:00")
        XCTAssertEqual(n?.wake, "06:20")
        XCTAssertEqual(n?.hours ?? 0, 7, accuracy: 0.01)
    }

    func testDatyBezGodzin() {
        XCTAssertFalse(Band.hasTime(["15 wrz 2026", "16 wrz 2026"]))
        XCTAssertTrue(Band.hasTime(["15 wrz 2026 o 22:40"]))
        XCTAssertTrue(Band.hasTime([]))
    }

    func testDatyPoPolsku() {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        let t = f.string(from: Date(timeIntervalSince1970: 1_798_300_800))
        XCTAssertEqual(Band.times([t]), [1_798_300_800_000])
    }
}

private enum Dane2 {
    static var dzis: String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
}

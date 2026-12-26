import XCTest

/// Przechodzi przez aplikację tak, jak zrobi to nowa osoba, i zapisuje zrzuty.
@MainActor
final class Przejscie: XCTestCase {
    private let app = XCUIApplication()
    private let folder = URL(fileURLWithPath: "/tmp/progress-ekrany")

    override func setUp() async throws {
        continueAfterFailure = false
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        app.launchArguments = ["-AppleLanguages", "(pl)", "-AppleLocale", "pl_PL", "-czysto", "1", "-teraz", "2026-12-28T15:50"]
        app.launch()
    }

    /// Po błędzie zostaje obraz i opis ekranu, na którym test stanął.
    override func tearDown() async throws {
        guard let r = testRun, r.failureCount + r.unexpectedExceptionCount > 0 else { return }
        zrzut("BLAD")
        try? app.debugDescription.write(to: folder.appendingPathComponent("BLAD.txt"), atomically: true, encoding: .utf8)
    }

    /// Otwiera link tak, jak robi to skrót. iOS może najpierw zapytać o zgodę.
    private func link() {
        XCUIDevice.shared.system.open(URL(string: "tropik://pauza?app=tiktok")!)
        let b = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons.element(boundBy: 1)
        if b.waitForExistence(timeout: 2) { b.tap() }
    }

    private func zrzut(_ n: String) {
        Thread.sleep(forTimeInterval: 0.7)
        try? app.screenshot().pngRepresentation.write(to: folder.appendingPathComponent("u-\(n).png"))
    }

    private func dotknij(_ n: String, w plik: StaticString = #filePath, _ linia: UInt = #line) {
        let b = app.buttons[n].firstMatch
        XCTAssertTrue(b.waitForExistence(timeout: 8), "Brak przycisku \(n)", file: plik, line: linia)
        b.tap()
    }

    /// Zgoda pokazuje się poza aplikacją, a kolejność przycisków bywa różna.
    private func pozwol() {
        let l = NSPredicate(format: "label IN %@", ["Pozwól", "Pozwalaj", "Zezwól", "Zezwalaj", "Allow", "OK"])
        let b = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons.matching(l).firstMatch
        if b.waitForExistence(timeout: 6) { b.tap() } else { zrzut("zgoda") }
    }

    private func jest(_ t: String, _ linia: UInt = #line) {
        XCTAssertTrue(app.staticTexts[t].firstMatch.waitForExistence(timeout: 8), "Brak tekstu \(t)", line: linia)
    }

    private func start() {
        dotknij("Zaczynamy")
        jest("Przygotuj Progress")
        dotknij("Gotowe")
        jest("Nauka bez telefonu")
    }

    func testSkupienieITikTok() {
        start()
        dotknij("Zacznij 25 minut")
        pozwol()
        XCTAssertTrue(app.buttons["Skończ wcześniej"].waitForExistence(timeout: 8))
        dotknij("Zwiń")
        dotknij("Profil")
        jest("Połączenia")
        link()
        jest("Teraz nauka")
        zrzut("tiktok-nad-profilem")
        dotknij("Wracam")
        dotknij("Skończ wcześniej")
        jest("Nauka bez telefonu")
        link()
        jest("Na pewno TikTok?")
        zrzut("pauza")
        dotknij("Jednak nie")
    }

    func testCalyTrening() {
        start()
        app.tabBars.buttons["Trening"].tap()
        dotknij("Zacznij trening")
        let bol = app.segmentedControls.firstMatch
        XCTAssertTrue(bol.waitForExistence(timeout: 8))
        bol.buttons["Nie"].tap()
        zrzut("rozgrzewka")
        dotknij("Rozgrzewka zrobiona")
        dotknij("Więcej")
        zrzut("menu")
        app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
        var serie = 0
        while serie < 20, app.buttons["Seria zrobiona"].waitForExistence(timeout: 5) {
            app.buttons["Seria zrobiona"].tap()
            serie += 1
            if app.buttons["Dalej"].waitForExistence(timeout: 2) {
                if serie == 1 { zrzut("przerwa") }
                app.buttons["Dalej"].tap()
            }
        }
        XCTAssertEqual(serie, 10)
        jest("Trening A zrobiony")
        zrzut("podsumowanie")
        dotknij("Gotowe")
        jest("Trening zaliczony")
        app.tabBars.buttons["Postępy"].tap()
        app.swipeUp()
        zrzut("postepy-dol")
        app.swipeUp(); app.swipeUp()
        dotknij("Treningi, testy i niedziele")
        jest("Ostatnie treningi")
        zrzut("historia")
    }

    func testBudzikIPassa() {
        app.terminate()
        app.launchArguments += ["-pobudka", "1", "-bezZgody", "1"]
        app.launch()
        dotknij("Zaczynamy")
        let guzik = app.buttons["Wyłącz budzik"].firstMatch
        XCTAssertTrue(guzik.waitForExistence(timeout: 8))
        guzik.press(forDuration: 2)
        XCTAssertTrue(guzik.exists)
        zrzut("pobudka")
        guzik.press(forDuration: 6)
        XCTAssertTrue(guzik.waitForNonExistence(timeout: 10), "Ekran budzika nie zamknął się po przytrzymaniu")
        app.tabBars.buttons["Dziś"].tap()
        dotknij("Profil")
        let w = app.buttons["Czas na passę"].firstMatch
        for _ in 0..<5 where !w.exists || !w.isHittable { app.swipeUp(velocity: .slow) }
        w.tap()
        XCTAssertTrue(app.buttons["Otwórz TikToka na 5 minut"].waitForExistence(timeout: 8))
        zrzut("passa")
        app.navigationBars.buttons.firstMatch.tap()
        dotknij("Gotowe")
        app.tabBars.buttons["Sen"].tap()
        app.switches["Budzik"].firstMatch.switches.firstMatch.tap()
        pozwol()
        pozwol()
        let g = app.buttons.containing(.staticText, identifier: "Godziny i dzwonki").firstMatch
        XCTAssertTrue(g.waitForExistence(timeout: 8))
        Thread.sleep(forTimeInterval: 2)
        zrzut("sen-budzik")
        if #unavailable(iOS 27) {
            XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'nie przyjął'")).firstMatch.exists)
        }
        g.tap()
        jest("Godziny")
        zrzut("budzik")
        app.swipeUp()
        zrzut("budzik-dol")
    }

    func testPozostaleEkrany() {
        start()
        app.swipeUp()
        zrzut("dzis-dol")
        app.swipeUp()
        dotknij("Wszystkie nawyki")
        jest("Jedzenie i woda")
        zrzut("nawyki")
        app.tabBars.buttons["Sen"].tap()
        app.swipeUp()
        zrzut("sen-dol")
        dotknij("Więcej")
        dotknij("Wpisz sen ręcznie")
        jest("Ostatnia noc")
        zrzut("sen-wpis")
        dotknij("Zapisz")
        jest("Wpisane ręcznie")
        app.tabBars.buttons["Dziś"].tap()
        app.navigationBars.buttons.firstMatch.tap()
        app.swipeDown(); app.swipeDown()
        dotknij("Profil")
        jest("Połączenia")
        app.swipeUp()
        zrzut("profil-dol")
        app.swipeDown()
        for (wiersz, tytul) in [("Mi Band", "1. Mi Fitness"), ("TikTok w czasie nauki", "Dla rodzica"), ("Powiadomienia na opasce", "Wybierz Powiadomienia i połączenia, potem Powiadomienia aplikacji.")] {
            let w = app.buttons.containing(.staticText, identifier: wiersz).firstMatch
            for _ in 0..<4 where !w.exists || !w.isHittable { app.swipeUp(velocity: .slow) }
            w.tap()
            jest(tytul)
            zrzut("pomoc-\(wiersz.prefix(6))")
            app.navigationBars.buttons.firstMatch.tap()
        }
    }
}

import SwiftUI

/// Pierwsze uruchomienie: kilka pytań, bez konta.
struct PierwszeView: View {
    @Environment(Dane.self) private var dane
    @State private var imie = ""
    @State private var pobudka = 6 * 60 + 45
    @State private var poziom = 1
    @State private var drazek = false
    @State private var hantle = false
    @State private var kopia = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Ksywka") { TextField("Wpisz", text: $imie).multilineTextAlignment(.trailing) }
                    WyborGodziny("Pobudka do szkoły", $pobudka)
                }
                Section {
                    Picker("Pompki z prostym ciałem", selection: $poziom) { Text("0–7").tag(0); Text("8–25").tag(1); Text("Ponad 25").tag(2) }
                    Toggle("Mam w domu drążek", isOn: $drazek)
                    Toggle("Mam lekkie hantle", isOn: $hantle)
                } header: { Text("Trening") } footer: { Text("Bez sprzętu wystarczą butelki z wodą, plecak i krzesło.") }
                Section { NavigationLink("Mam kopię z innego telefonu") { KopiaView() } }
            }
            .grafit()
            .navigationTitle("Progress")
            .podtytul("Nauka, sen i trening w jednym planie dnia")
            .safeAreaBar(edge: .bottom) {
                GlownyPrzycisk("Zaczynamy") {
                    dane.zacznijProfil(imie: String(imie.trimmingCharacters(in: .whitespaces).prefix(20)), pobudka: pobudka, poziom: poziom, drazek: drazek, hantle: hantle)
                }
                .padding(.horizontal, 20).padding(.bottom, 10)
            }
        }
    }
}

/// Jednorazowe połączenia. Wracają też w Profilu.
struct PrzygotowanieView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Przerwanie.kluczUzycia) private var tiktok: Date?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    krok("Połącz opaskę", "Kroki i sen przyjdą ze Zdrowia same.", "heart.fill", dane.opaskaDziala) { OpaskaView() }
                    krok("Zatrzymaj TikToka w czasie nauki", "Jeden skrót w aplikacji Skróty.", "hand.raised.fill", tiktok != nil) { TikTokView() }
                    krok("Powiadomienia na opasce", "Włącz Progress w Mi Fitness.", "applewatch.radiowaves.left.and.right", false) { PowiadomieniaOpaskiView() }
                } footer: { Text("Możesz to zrobić teraz albo później w Profilu.") }
            }
            .navigationTitle("Przygotuj Progress").navigationBarTitleDisplayMode(.large)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Gotowe", systemImage: "checkmark") { dismiss() } } }
        }
    }

    private func krok(_ t: String, _ o: String, _ i: String, _ ok: Bool, @ViewBuilder cel: @escaping () -> some View) -> some View {
        NavigationLink { cel() } label: {
            HStack(spacing: 14) {
                Image(systemName: i).font(.title3).foregroundStyle(.limonka).frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t)
                    Text(o).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if ok { Image(systemName: "checkmark").foregroundStyle(.limonka).accessibilityLabel("Gotowe") }
            }
            .padding(.vertical, 6)
        }
    }
}

private struct Kroki: View {
    let lista: [String]
    init(_ lista: [String]) { self.lista = lista }

    var body: some View {
        ForEach(Array(lista.enumerated()), id: \.offset) { i, t in
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("\(i + 1)").font(.headline).foregroundStyle(.limonka).frame(width: 20)
                Text(t)
            }
        }
    }
}

private struct OtworzSkroty: View {
    @Environment(\.openURL) private var openURL
    var body: some View {
        GlownyPrzycisk("Otwórz Skróty") { if let u = URL(string: "shortcuts://") { openURL(u) } }.padding(.horizontal, 20).padding(.bottom, 10)
    }
}

struct TikTokView: View {
    @AppStorage(Przerwanie.kluczUzycia) private var uzyte: Date?

    var body: some View {
        List {
            Section {
                Kroki(["W Skrótach utwórz nowy skrót.", "Dotknij pola Szukaj, wybierz „Automatyzacja”, a potem „Aplikacja”.", "W „Gdy otwarto aplikację” wybierz TikTok. Możesz dodać też YouTube i Instagram.",
                       "Dodaj czynność „Zatrzymaj w czasie nauki” z Progress.", "Zacznij skupienie i otwórz TikToka. Powinien wrócić Progress."])
            } footer: { Text("Poza nauką skrót nic nie robi.") }
            Section("Stan") { Text(uzyte.map { "Skrót zadziałał \($0.formatted(.relative(presentation: .named)))." } ?? "Skrót jeszcze się nie uruchomił.") }
            Section("Dla rodzica") {
                Text("To przypomnienie, nie blokada: skrót można wyłączyć. Prawdziwą blokadę na wybrane godziny ustawisz na swoim telefonie w Ustawienia, Rodzina, imię dziecka, Harmonogram czasu przed ekranem.")
            }
        }
        .arkusz("TikTok w czasie nauki")
        .safeAreaBar(edge: .bottom) { OtworzSkroty() }
    }
}

struct PowiadomieniaOpaskiView: View {
    var body: some View {
        List {
            Section {
                Kroki(["W Mi Fitness otwórz stronę opaski.", "Wybierz Powiadomienia i połączenia, potem Powiadomienia aplikacji.", "Włącz powiadomienia niestandardowe i zaznacz Progress."])
            } footer: { Text("Opaska zawibruje na koniec nauki, na koniec przerwy i przy przypomnieniach. Mi Fitness musi działać w tle.") }
        }
        .arkusz("Powiadomienia na opasce")
    }
}

struct OpaskaView: View {
    @Environment(Dane.self) private var dane

    var body: some View {
        List {
            Section("Stan") { Text(dane.stanOpaski) }
            Section("1. Mi Fitness") {
                Kroki(["Otwórz Profil, potem Dane innych firm i Zdrowie.", "Włącz kroki i sen.", "Zsynchronizuj opaskę i sprawdź w Zdrowiu, czy są kroki z Mi Fitness."])
            }
            Section("2. Kroki") {
                Kroki(["W Skrótach utwórz nowy skrót. Czynności znajdziesz w polu Szukaj na dole.", "Dodaj „Znajdź próbki aplikacji Zdrowie” (nie „Pobierz szczegóły próbki”) i pozwól na dostęp do kroków.", "Dodaj filtr. Zmień „Wartość” na „Źródło” i wybierz Mi Fitness.",
                       "Dodaj „Zapisz kroki z opaski”. Pierwsze pole wypełni się samo.", "Dotknij pola „Data początkowa”, nad klawiaturą wybierz „Próbki aplikacji Zdrowie”, a w panelu zaznacz „Data początkowa”.", "W tym samym panelu zmień „Format czasu” z „Brak” na „Krótki”."])
            }
            Section("3. Sen") {
                Kroki(["Dopiero pod „Zapisz kroki z opaski” dodaj drugi raz „Znajdź próbki aplikacji Zdrowie”. Jeśli widzisz „Filtruj”, usuń tę czynność i dodaj ją niżej.", "Zmień typ na Sen i pozwól na dostęp.", "Dodaj filtr: Źródło to Mi Fitness.",
                       "Dodaj „Zapisz sen z opaski”. Pola dat wypełnij tak samo: raz „Data początkowa”, raz „Data końcowa”.", "W obu polach ustaw „Format czasu” na „Krótki”. Bez godzin sen się nie policzy.", "Stuknij odtwarzanie na dole. Skrót pokaże, ile zapisów odebrał."])
            }
            Section {
                Kroki(["W tym samym skrócie dotknij pola Szukaj, potem „Automatyzacja” i „Aplikacja”.", "W „Gdy otwarto aplikację” wybierz Progress."])
            } header: { Text("4. Uruchamianie samo") } footer: { Text("Otwieraj Mi Fitness raz dziennie, bo wtedy opaska oddaje dane.") }
            Section {
                Toggle("Kroki także z iPhone'a", isOn: Binding { dane.krokiTelefonu } set: { v in dane.krokiTelefonu = v; Task { await dane.pobierzKroki() } })
            } footer: { Text("Na ekranie Dziś zobaczysz oba wyniki. Nie dodają się, do celu liczy się większy.") }
        }
        .arkusz("Mi Band")
        .safeAreaBar(edge: .bottom) { OtworzSkroty() }
    }
}

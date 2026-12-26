import SwiftUI

struct SenView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.openURL) private var openURL
    @State private var wpis = false
    @State private var brakZgody = false
    @State private var bladZgody: String?

    var body: some View {
        @Bindable var dane = dane
        NavigationStack {
            List {
                Section { noc.padding(.vertical, 6) }
                Section("Dziś wieczorem") {
                    LabeledContent("Telefon poza pokojem", value: godzina(dane.lozko - 60))
                    LabeledContent("Do łóżka", value: godzina(dane.lozko))
                }
                Section {
                    if !dane.budzikWlaczony { WyborGodziny("Pobudka", $dane.pobudka) }
                    Toggle("Budzik", isOn: Binding { dane.budzikWlaczony } set: { v in Task { await budzik(v) } })
                    if dane.budzikWlaczony {
                        NavigationLink { BudzikView() } label: { LabeledContent("Godziny i dzwonki", value: dane.najblizszyBudzik ?? "wybierz dni") }
                    }
                } header: { Text("Rano") } footer: {
                    Text(dane.budzikBlad ? "iPhone nie przyjął wszystkich alarmów. Sprawdź w Ustawieniach, czy Progress może ustawiać alarmy, i zostaw budzik w Zegarze." : dane.budzikWlaczony ? "Zadzwoni też przy wyciszonym telefonie. Na początku zostaw drugi budzik w Zegarze, dopóki nie sprawdzisz, że ten działa." : "Od pobudki liczy się pora snu.")
                }
            }
            .grafit()
            .navigationTitle("Sen")
            .podtytul("Cel \(czasSnu(dane.celSnu))")
            .toolbar {
                ToolbarItem { Menu("Więcej", systemImage: "ellipsis") { Button("Wpisz sen ręcznie", systemImage: "pencil") { wpis = true } } }
            }
            .sheet(isPresented: $wpis) { WpisSnuView().environment(dane) }
            .alert(bladZgody == nil ? "Alarmy są wyłączone" : "iPhone nie pozwolił na alarmy", isPresented: $brakZgody) {
                Button("Otwórz Ustawienia") { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }
                Button("Anuluj", role: .cancel) {}
            } message: { Text(bladZgody ?? "Pozwól Progress ustawiać alarmy, a potem włącz budzik jeszcze raz.") }
        }
    }

    private var noc: some View {
        let d = dane.dni(dane.sen)
        return VStack(alignment: .leading, spacing: 4) {
            if let s = dane.senDzis {
                Text(czasSnu(s)).font(.system(size: 48, weight: .bold)).monospacedDigit()
                Label(dane.senZOpaski ? "Mi Band, przez Zdrowie" : "Wpisane ręcznie", systemImage: dane.senZOpaski ? "heart.fill" : "pencil").font(.subheadline).foregroundStyle(.secondary)
            } else {
                Text("Czekam na opaskę").font(.title.bold())
                Text(dane.opaskaDziala ? "Otwórz Mi Fitness, żeby oddała ostatnią noc." : "Połącz Mi Band, a sen pojawi się sam.").foregroundStyle(.secondary)
                if !dane.opaskaDziala { NavigationLink("Połącz Mi Band") { OpaskaView() }.foregroundStyle(.limonka).padding(.top, 6) }
            }
            if d.contains(where: { $0.wartosc > 0 }) { Wykres(nazwa: "Sen", d: d, cel: dane.celSnu) { "\(Int($0)) h" } }
        }
    }

    private func budzik(_ on: Bool) async {
        if on {
            bladZgody = await Alarms.ask()
            // Symulator iOS 27 nie pokazuje pytania o alarmy.
            guard Alarms.state == "ok" || Glowny.argument("bezZgody") != nil else { brakZgody = true; return }
            await Reminders.ask()
        }
        var a = dane.budzik
        a["on"] = on
        a["t"] = Dane.zapisGodziny(dane.pobudka)
        dane.ustaw("alarm", a)
    }
}

struct WpisSnuView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    @State private var lozko = 22 * 60 + 30
    @State private var pobudka = 6 * 60 + 45

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    WyborGodziny("Poszedłem spać", $lozko)
                    WyborGodziny("Wstałem", $pobudka)
                } footer: { Text("Tylko gdy opaska nie zapisała nocy.") }
            }
            .arkusz("Ostatnia noc")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zamknij", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Zapisz", systemImage: "checkmark") { dane.wpiszSen(lozko: lozko, pobudka: pobudka); dismiss() } }
            }
            .onAppear { (lozko, pobudka) = (dane.lozko, dane.pobudka(dnia: Dane.dzienTygodnia(dane.dzis))) }
        }
        .presentationDetents([.medium])
    }
}

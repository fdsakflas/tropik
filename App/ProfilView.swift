import SwiftUI

struct ProfilView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var brakZgody = false
    @State private var nowe = false

    var body: some View {
        @Bindable var dane = dane
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Ksywka") { TextField("Wpisz", text: $dane.imie).multilineTextAlignment(.trailing) }
                    WyborGodziny("Pobudka", $dane.pobudka)
                    WyborGodziny("Nauka", $dane.godzinaNauki)
                }
                Section("Trening") {
                    WyborGodziny("Godzina", Binding { dane.godzinaTreningu } set: { v in dane.zmienPrzypomnienie("train") { $0["t"] = Dane.zapisGodziny(v) } })
                    WyborDni(dni: Binding { dane.dniTreningowe } set: { v in dane.zmienPrzypomnienie("train") { $0["d"] = v } })
                    Picker("Pompki", selection: $dane.poziomPompek) { ForEach(Array(Plan.poziomy.enumerated()), id: \.offset) { Text($0.element).tag($0.offset) } }
                    Toggle("Mam drążek", isOn: Binding { !dane.brakDrazka } set: { dane.brakDrazka = !$0 })
                    Toggle("Mam hantle", isOn: Binding { !dane.brakHantli } set: { dane.brakHantli = !$0 })
                }
                Section("Połączenia") {
                    NavigationLink { OpaskaView() } label: { polaczenie("Mi Band", dane.stanOpaski, "heart.fill") }
                    NavigationLink { TikTokView() } label: { polaczenie("TikTok w czasie nauki", "Skrót, który wraca do Progress", "hand.raised.fill") }
                    NavigationLink { PowiadomieniaOpaskiView() } label: { polaczenie("Powiadomienia na opasce", "Ustawienie w Mi Fitness", "applewatch.radiowaves.left.and.right") }
                }
                Section {
                    przypomnienie("Nauka", "nauka")
                    przypomnienie("Trening", "train")
                    przypomnienie("Odłóż telefon, \(godzina(dane.lozko - 60))", "night")
                    NavigationLink("Czas na passę") { PassaView() }
                    przypomnienie("Woda, 3 razy dziennie", "water")
                    przypomnienie("Podsumowanie w niedzielę", "review")
                    ForEach(dane.wlasnePrzypomnienia.compactMap { $0["id"] as? String }, id: \.self) { id in
                        let x = dane.wlasnePrzypomnienia.first { $0["id"] as? String == id } ?? [:]
                        LabeledContent(x["n"] as? String ?? "", value: x["t"] as? String ?? "")
                            .swipeActions { Button("Usuń", systemImage: "trash", role: .destructive) { usun(id) } }
                    }
                    if dane.wlasnePrzypomnienia.count < 6 { Button("Dodaj własne", systemImage: "plus") { nowe = true } }
                } header: { Text("Przypomnienia") }
                Section {
                    ShareLink("Podsumowanie dla rodzica", item: dane.tekstDlaRodzica)
                    NavigationLink("Kiedy przerwać trening") { BezpieczenstwoView() }
                    NavigationLink("Kopia zapasowa i dane") { KopiaView() }
                } footer: { Text("Progress nie jest wyrobem medycznym. Plan warto pokazać trenerowi albo pediatrze. Postać 3D: Human Base Meshes, Blender Studio (CC0).") }
            }
            .arkusz("Profil")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Gotowe", systemImage: "checkmark") { dismiss() } } }
            .sheet(isPresented: $nowe) { NowePrzypomnienieView().environment(dane) }
            .alert("Powiadomienia są wyłączone", isPresented: $brakZgody) {
                Button("Otwórz Ustawienia") { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }
                Button("Anuluj", role: .cancel) {}
            }
        }
    }

    private func polaczenie(_ t: String, _ o: String, _ i: String) -> some View {
        Label { Text(t); Text(o).font(.subheadline).foregroundStyle(.secondary) } icon: { Image(systemName: i).foregroundStyle(.limonka) }
    }

    private func przypomnienie(_ t: String, _ k: String) -> some View {
        Toggle(t, isOn: Binding { dane.wlaczone(k) } set: { v in
            Task {
                if v {
                    await Reminders.ask()
                    guard await Reminders.state() == "ok" else { brakZgody = true; return }
                }
                dane.zmienPrzypomnienie(k) { $0["on"] = v }
            }
        })
    }

    private func usun(_ id: String) { dane.zmien("rem") { $0["own"] = dane.wlasnePrzypomnienia.filter { $0["id"] as? String != id } } }
}

struct NowePrzypomnienieView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    @State private var tekst = ""
    @State private var minuty = 18 * 60

    var body: some View {
        NavigationStack {
            Form {
                TextField("O czym?", text: $tekst)
                WyborGodziny("Codziennie o", $minuty)
            }
            .arkusz("Nowe przypomnienie")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zamknij", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Dodaj", systemImage: "checkmark") { dodaj() }.disabled(tekst.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
        }
        .presentationDetents([.medium])
    }

    private func dodaj() {
        Task {
            await Reminders.ask()
            let l = dane.wlasnePrzypomnienia + [["id": UUID().uuidString, "n": String(tekst.prefix(40)), "t": Dane.zapisGodziny(minuty)]]
            dane.zmien("rem") { $0["own"] = l }
            dismiss()
        }
    }
}

struct BezpieczenstwoView: View {
    var body: some View {
        List {
            Text("Ostry ból, ból stawu albo ból, który narasta z treningu na trening.")
            Text("Zawroty głowy, omdlewanie, ból w klatce, duszność, drętwienie.")
            Text("Przerwij i powiedz rodzicowi. Gdy objawy wracają, idźcie do lekarza.")
            Text("Pierwsze treningi zrób z rodzicem. Drążek i krzesło sprawdź przed każdym treningiem.")
        }
        .arkusz("Kiedy przerwać trening")
    }
}

struct KopiaView: View {
    @Environment(Dane.self) private var dane
    @State private var wklejone = ""
    @State private var stan = ""
    @State private var usuwanie = false

    var body: some View {
        Form {
            Section {
                ShareLink("Zapisz lub wyślij kopię", item: dane.tekst, preview: SharePreview("Kopia Progress"))
            } footer: { Text("Dane są tylko w tym telefonie. Usunięcie aplikacji je kasuje. Kopię najlepiej trzymać w Notatkach.") }
            Section("Wczytaj kopię") {
                TextField("Wklej tekst kopii", text: $wklejone, axis: .vertical).lineLimit(1...4).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button("Wczytaj") { stan = dane.wczytaj(wklejone) ? "Wczytane." : "To nie wygląda na kopię zapasową."; if stan == "Wczytane." { wklejone = "" } }.disabled(wklejone.isEmpty)
                if !stan.isEmpty { Text(stan).foregroundStyle(.secondary) }
            }
            Section { Button("Usuń wszystkie dane", role: .destructive) { usuwanie = true } }
        }
        .arkusz("Kopia i dane")
        .confirmationDialog("Usunąć wszystkie dane?", isPresented: $usuwanie, titleVisibility: .visible) {
            Button("Usuń dane", role: .destructive) { dane.usunWszystko() }
        } message: { Text("Znikną treningi, nawyki i ustawienia z tego telefonu. Tego nie da się cofnąć.") }
    }
}

import SwiftUI

struct TreningView: View {
    @Environment(Dane.self) private var dane
    let otworz: () -> Void
    @State private var podglad: Cwiczenie?

    var body: some View {
        @Bindable var dane = dane
        let typ = dane.szkic?.typ ?? dane.nastepnyTrening
        NavigationStack {
            List {
                if dane.szkic == nil, dane.treningZablokowany {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(dane.trenowalDzis ? "Trening zaliczony" : dane.treningiWTygodniu >= 3 ? "Komplet w tym tygodniu" : "Dziś odpoczynek").font(.title2.bold())
                            Text(dane.odpoczynek && !dane.trenowalDzis && dane.treningiWTygodniu < 3 ? "Mięśnie rosną w przerwie." : "Następny \(dane.nastepnyDzien).").foregroundStyle(.secondary)
                        }
                    }
                    .listRowBackground(Color.clear)
                } else if dane.szkic == nil, dane.krotkaNoc || dane.lzejszy {
                    Section { Toggle(isOn: $dane.lzejszy) { Text("Lżejszy trening"); Text("Po krótkiej nocy o jedną serię mniej").font(.subheadline).foregroundStyle(.secondary) } }.listRowBackground(Color.clear)
                }
                Section {
                    ForEach(dane.pozycje(typ)) { p in
                        Button { podglad = p.cwiczenie } label: {
                            HStack(spacing: 14) {
                                Image("th_" + p.id).resizable().scaledToFit().frame(width: 64, height: 64)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.cwiczenie.name)
                                    Text(p.ile).font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                } header: { Text("Trening \(typ), około 25 minut") } footer: { Text(dane.uwagaDoPlanu).padding(.vertical, 8) }
                .listRowBackground(Color.clear)
                if dane.moznaPauze, dane.treningiWTygodniu < 2 {
                    Section { Button("Zrób pauzę w tym tygodniu", systemImage: "pause") { dane.zrobPauze() } } footer: { Text("Wyjazd albo choroba nie przerywają serii.") }.listRowBackground(Color.clear)
                }
            }
            .listStyle(.plain).grafit()
            .navigationTitle("Trening")
            .podtytul("\(dane.treningiWTygodniu) z 3 w tym tygodniu" + (dane.pauzaWTygodniu ? ", pauza" : ""))
            .navigationDestination(item: $podglad) { PodgladView(c: $0) }
            .onAppear { if podglad == nil, let id = Glowny.argument("podglad") { podglad = Plan.cwiczenie(id) } }
            .safeAreaBar(edge: .bottom) {
                if dane.szkic != nil || !dane.treningZablokowany {
                    GlownyPrzycisk(dane.szkic == nil ? "Zacznij trening" : "Wróć do treningu", akcja: otworz).padding(.horizontal, 20).padding(.bottom, 10)
                }
            }
        }
    }
}

let tloPostaci = LinearGradient(colors: [Color(white: 0.2), .tlo], startPoint: .top, endPoint: .center)

/// Postać z podpisem fazy ruchu.
struct Pokaz: View {
    @Environment(Dane.self) private var dane
    let c: Cwiczenie, widok: Int
    @State private var slowo = ""

    var body: some View {
        VStack(spacing: 4) {
            PostacView(cwiczenie: c, butelki: dane.brakHantli, widok: widok, slowo: $slowo)
            Text(slowo.isEmpty ? " " : slowo).font(.headline).foregroundStyle(.limonka).accessibilityHidden(true)
        }
    }
}

struct OpisCwiczenia: View {
    @Environment(Dane.self) private var dane
    let c: Cwiczenie, trudniej: Bool

    private var zamiennik: String {
        ["wioslo", "triceps"].contains(c.id) ? " Zamiast hantla weź dużą butelkę z wodą." : " Zamiast hantli weź butelki z wodą."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(c.name).font(.title.bold()).fixedSize(horizontal: false, vertical: true)
            Text((trudniej ? c.harder : c.tip) + (c.weights && dane.brakHantli ? zamiennik : ""))
                .foregroundStyle(trudniej ? .primary : .secondary).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Podgląd techniki poza treningiem.
struct PodgladView: View {
    let c: Cwiczenie
    @State private var widok = 0

    var body: some View {
        VStack(spacing: 12) {
            Pokaz(c: c, widok: widok)
            OpisCwiczenia(c: c, trudniej: false)
            Label(c.muscles, systemImage: "figure.arms.open").foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .background(tloPostaci.ignoresSafeArea())
        .toolbar { ToolbarItem { Button("Obróć postać", systemImage: "rotate.3d") { widok += 1 } } }
        .toolbarVisibility(.hidden, for: .tabBar)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Trening krok po kroku: rozgrzewka, serie, przerwy i podsumowanie.
struct TreningWTokuView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    @State private var koniec: Podsumowanie?
    @State private var stop = false

    var body: some View {
        NavigationStack {
            Group {
                if let koniec {
                    podsumowanie(koniec)
                } else if stop {
                    VStack(alignment: .leading, spacing: 10) {
                        Spacer()
                        Text("Dziś bez treningu").font(.largeTitle.bold())
                        Text("Mocny ból to sygnał do przerwy. Powiedz rodzicowi. Jeśli boli staw albo ból wraca, zgłoście się do lekarza.").font(.title3).foregroundStyle(.secondary)
                        Spacer()
                        GlownyPrzycisk("Rozumiem") { dismiss() }
                    }
                    .padding(20)
                } else if let s = dane.szkic {
                    if s.rozgrzewka { SeriaView(koniec: zakoncz) } else { RozgrzewkaView { stop = true } }
                }
            }
            .background(Color.tlo)
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func zakoncz() {
        if let p = dane.zakonczTrening() { withAnimation { koniec = p } } else { dismiss() }
    }

    private func podsumowanie(_ p: Podsumowanie) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer()
            Image(systemName: "checkmark.circle.fill").font(.system(size: 60)).foregroundStyle(.limonka)
            Text("Trening \(p.typ) zrobiony").font(.largeTitle.bold())
            ForEach(p.wiersze, id: \.self) { Text($0).font(.title3).foregroundStyle(.secondary) }
            Spacer()
            GlownyPrzycisk("Gotowe") { dismiss() }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct RozgrzewkaView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    let bol: () -> Void
    @State private var energia = 3
    @State private var zakwasy = 1
    @State private var ostry = 0

    var body: some View {
        List {
            Section("5 minut na rozruch") {
                ForEach(["10 krążeń ramion w przód i w tył", "10 przysiadów bez ciężaru", "5 spokojnych pompek", "20 sekund pajacyków lub marszu", "10 wymachów nóg na stronę"], id: \.self) { Text($0) }
            }
            Section("Czy masz ostry ból albo ból stawu?") {
                Picker("Ból", selection: $ostry) { Text("Nie").tag(1); Text("Trochę").tag(2); Text("Mocny").tag(3) }.pickerStyle(.segmented).labelsHidden()
            }
            Section("Ile masz energii?") {
                Picker("Energia", selection: $energia) { Text("Mało").tag(1); Text("Średnio").tag(3); Text("Dużo").tag(5) }.pickerStyle(.segmented).labelsHidden()
            }
            Section("Zmęczone mięśnie po ostatnim treningu?") {
                Picker("Mięśnie", selection: $zakwasy) { Text("Nie").tag(1); Text("Trochę").tag(3); Text("Mocno").tag(5) }.pickerStyle(.segmented).labelsHidden()
            }
        }
        .grafit()
        .navigationTitle("Rozgrzewka")
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zamknij", systemImage: "xmark") { dismiss() } } }
        .safeAreaBar(edge: .bottom) {
            GlownyPrzycisk(ostry == 0 ? "Odpowiedz o bólu" : "Rozgrzewka zrobiona") { dalej() }.disabled(ostry == 0).padding(.horizontal, 20).padding(.bottom, 10)
        }
    }

    private func dalej() {
        if ostry == 3 { dane.zapiszSzkic(nil); bol(); return }
        if ostry == 2 || (energia <= 2 && zakwasy >= 4) { dane.lzejszy = true }
        guard var s = dane.szkic else { return }
        s.rozgrzewka = true
        s.odpowiedzi = ["e": energia, "s": zakwasy, "pain": ostry]
        dane.zapiszSzkic(s)
    }
}

struct SeriaView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    let koniec: () -> Void
    @State private var ile = 0
    @State private var widok = 0
    @State private var stoper: Date?
    @State private var przerwa: ClosedRange<Date>?
    @State private var boli = false
    @State private var serie = 0

    private var lista: [Pozycja] { dane.pozycje(dane.szkic?.typ ?? "A") }
    private var ktore: Int { min(dane.szkic?.cwiczenie ?? 0, lista.count - 1) }
    private var p: Pozycja { lista[ktore] }
    private var seria: Int { min(dane.szkic?.seria ?? 0, p.sets - 1) }

    var body: some View {
        VStack(spacing: 0) {
            Pokaz(c: p.cwiczenie, widok: widok)
            OpisCwiczenia(c: p.cwiczenie, trudniej: dane.czasNaTrudniejsze(p)).padding(.top, 10)
            if let r = przerwa { odpoczynek(r) } else { wynik }
        }
        .padding(.horizontal, 20).padding(.bottom, 12)
        .background(tloPostaci.ignoresSafeArea())
        .navigationTitle("\(ktore + 1) z \(lista.count)").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Zwiń trening", systemImage: "chevron.down") { dismiss() } }
            ToolbarItem { Button("Obróć postać", systemImage: "rotate.3d") { widok += 1 } }
            ToolbarItem { menu }
        }
        .animation(.snappy, value: przerwa)
        .sensoryFeedback(.success, trigger: serie)
        .sensoryFeedback(.selection, trigger: ile)
        .onAppear { ile = dane.podpowiedz(p, seria: seria) }
        .onChange(of: p) { _, n in ile = dane.podpowiedz(n, seria: seria) }
        .confirmationDialog("Przerwij to ćwiczenie", isPresented: $boli, titleVisibility: .visible) {
            Button("Zakończ trening") { koniec() }
            Button("Pomiń to ćwiczenie") { nastepne() }
            Button("Nic mi nie jest", role: .cancel) {}
        } message: { Text("Zmęczone mięśnie są w porządku. Ostry ból, ból stawu, zawroty głowy albo duszność nie są. Powiedz o tym rodzicowi teraz.") }
    }

    private var wynik: some View {
        VStack(spacing: 14) {
            HStack {
                Button { ile = max(0, ile - krok) } label: { Label("Mniej", systemImage: "minus").frame(width: 30, height: 30) }
                Spacer()
                VStack(spacing: 0) {
                    if let stoper {
                        TimelineView(.periodic(from: stoper, by: 0.5)) { t in liczba(max(0, Int(t.date.timeIntervalSince(stoper)))) }
                    } else { liczba(ile) }
                    Text("seria \(seria + 1) z \(p.sets), cel \(p.low)–\(p.high)\(p.seconds ? " s" : "")").foregroundStyle(.secondary)
                    if !p.note.isEmpty { Text(p.note).font(.subheadline).foregroundStyle(.secondary) }
                }
                Spacer()
                Button { ile += krok } label: { Label("Więcej", systemImage: "plus").frame(width: 30, height: 30) }
            }
            .labelStyle(.iconOnly).font(.title2).buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.large)
            .disabled(stoper != nil)
            HStack(spacing: 10) {
                if p.seconds {
                    SzklanyPrzycisk(stoper == nil ? "Stoper" : "Stop") {
                        if let s = stoper { ile = max(0, Int(Date().timeIntervalSince(s))); stoper = nil } else { stoper = Date() }
                    }
                }
                GlownyPrzycisk("Seria zrobiona") { zapisz() }
            }
            HStack {
                Text(dane.ostatnio(p.id).map { "Ostatnio: " + $0.map(String.init).joined(separator: ", ") } ?? "Pierwszy raz").foregroundStyle(.secondary)
                Spacer()
                Button("Coś boli") { stoper = nil; boli = true }
            }
            .font(.subheadline)
        }
        .padding(.top, 14)
    }

    private var krok: Int { p.seconds ? 5 : 1 }
    private func liczba(_ n: Int) -> some View {
        Text("\(n)").font(.system(size: 76, weight: .semibold)).monospacedDigit().contentTransition(.numericText(value: Double(n))).animation(.snappy, value: n)
    }

    private func odpoczynek(_ r: ClosedRange<Date>) -> some View {
        TimelineView(.periodic(from: r.lowerBound, by: 0.25)) { t in
            let n = max(0, r.upperBound.timeIntervalSince(t.date))
            VStack(spacing: 12) {
                Text("Przerwa").font(.headline).foregroundStyle(.secondary)
                Text(Duration.seconds(n.rounded(.up)).formatted(.time(pattern: .minuteSecond))).font(.system(size: 84, weight: .semibold)).monospacedDigit()
                ProgressView(value: min(1, n / max(1, r.upperBound.timeIntervalSince(r.lowerBound))))
                Text(seria > 0 ? "Następna: seria \(seria + 1) z \(p.sets)" : "Następne: \(p.cwiczenie.name)").foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    SzklanyPrzycisk("+15 s") { ustawPrzerwe(r.lowerBound...r.upperBound.addingTimeInterval(15)) }
                    GlownyPrzycisk("Dalej") { ustawPrzerwe(nil) }
                }
            }
            .onChange(of: n == 0) { _, k in if k { przerwa = nil; serie += 1 } }
        }
        .padding(.top, 14)
    }

    private func ustawPrzerwe(_ r: ClosedRange<Date>?) {
        przerwa = r
        let sek = r.map { max(1, Int($0.upperBound.timeIntervalSinceNow.rounded())) } ?? 0
        Task { await Reminders.timer(["id": "przerwa", "sec": sek, "title": "Koniec przerwy", "body": "Czas na następną serię."]) }
    }

    private func zapisz() {
        guard var s = dane.szkic else { return }
        let teraz = p
        if let t = stoper { ile = max(0, Int(Date().timeIntervalSince(t))); stoper = nil }
        s.serie[teraz.id, default: []].append(ile)
        s.seria = seria + 1
        serie += 1
        if s.seria >= teraz.sets { s.cwiczenie = ktore + 1; s.seria = 0 }
        let ostatnia = s.cwiczenie >= lista.count
        if ostatnia { s.cwiczenie = lista.count - 1 }
        dane.zapiszSzkic(s)
        if ostatnia { koniec(); return }
        ile = dane.podpowiedz(p, seria: seria)
        ustawPrzerwe(Date()...Date().addingTimeInterval(Double(teraz.rest)))
    }

    private func nastepne() {
        guard var s = dane.szkic else { return }
        if ktore + 1 >= lista.count { koniec(); return }
        s.cwiczenie = ktore + 1
        s.seria = 0
        dane.zapiszSzkic(s)
    }

    private var menu: some View {
        Menu("Więcej", systemImage: "ellipsis") {
            let id = Plan.pozycje(dane.szkic?.typ ?? "A")[ktore].id
            if Plan.pompki(id) != nil {
                if dane.poziomPompek < 3 { Button("Za łatwe, daj trudniejszą wersję", systemImage: "arrow.up") { dane.poziomPompek += 1 } }
                if dane.poziomPompek > 0 { Button("Za trudne, daj łatwiejszą wersję", systemImage: "arrow.down") { dane.poziomPompek -= 1 } }
            }
            if Plan.drazek.contains(id) { Button(dane.brakDrazka ? "Mam drążek" : "Nie mam drążka", systemImage: "arrow.left.arrow.right") { dane.brakDrazka.toggle() } }
            Button("Pomiń to ćwiczenie", systemImage: "forward") { nastepne() }
            Button("Zakończ trening", systemImage: "stop") { koniec() }
        }
    }
}

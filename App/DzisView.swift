import SwiftUI

struct DzisView: View {
    @Environment(Dane.self) private var dane
    let zacznij: (Int, String) -> Void, trening: () -> Void
    @State private var arkusz: Arkusz?
    @State private var kroki = false

    enum Arkusz: String, Identifiable {
        case profil, male, niedziela, test, nawyk
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            List {
                Section { teraz.listRowInsets(.init(top: 4, leading: 16, bottom: 20, trailing: 16)) }
                    .listRowBackground(Color.clear).listRowSeparator(.hidden)
                if !sprawy.isEmpty || dane.zmianaNaTenTydzien != nil { Section { drobne }.listRowBackground(Color.clear) }
                Section { opaska } header: {
                    HStack {
                        Text("Kroki i sen")
                        Spacer()
                        if let o = dane.opaska { Text("Mi Band \(o.kiedy.formatted(.relative(presentation: .named)))").fontWeight(.regular) }
                    }
                }
                .listRowBackground(Color.clear)
                Section("Plan dnia") { ForEach(dane.plan) { wiersz($0) } }.listRowBackground(Color.clear)
                Section("Nawyki") {
                    ForEach(dane.mojeNawyki.filter { !["tren", "tel", "nauka", "wiecz"].contains($0.id) }) { WierszNawyku(n: $0) { kroki = true } }
                    WierszWody()
                    if !dane.maleWersje.isEmpty { Button("Mam gorszy dzień", systemImage: "leaf") { arkusz = .male } }
                    NavigationLink("Wszystkie nawyki") { NawykiView() }
                }
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain).grafit()
            .navigationTitle("Dziś")
            .podtytul(dane.teraz.formatted(.dateTime.weekday(.wide).day().month(.wide)))
            .toolbar { ToolbarItem { Button("Profil", systemImage: "person") { arkusz = .profil } } }
            .refreshable { dane.pobierzOpaske(); await dane.pobierzKroki() }
            .sheet(item: $arkusz) { a in
                Group {
                    switch a {
                    case .profil: ProfilView()
                    case .male: MaleWersjeView()
                    case .niedziela: NiedzielaView()
                    case .test: TestView()
                    case .nawyk: NowyNawykView()
                    }
                }
                .environment(dane)
            }
            .wpiszKroki($kroki)
            .onAppear { if let a = Glowny.argument("arkusz") { arkusz = Arkusz(rawValue: a) } }
        }
    }

    /// Jedna rzecz naraz: to, co jest teraz do zrobienia.
    @ViewBuilder private var teraz: some View {
        if let p = dane.nastepny {
            VStack(alignment: .leading, spacing: 6) {
                Text(p.minuta <= dane.minutaTeraz ? "Teraz" : "O \(p.godz)").font(.headline).foregroundStyle(.limonka)
                Text(p.tytul).font(.system(size: 40, weight: .bold)).fixedSize(horizontal: false, vertical: true).minimumScaleFactor(0.8)
                Text(p.opis).font(.title3).foregroundStyle(.secondary)
                GlownyPrzycisk(akcja(p)) { zrob(p) }.padding(.top, 18).disabled(p.id == "nauka" && dane.sesja != nil)
            }
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("Na dziś wszystko").font(.system(size: 40, weight: .bold))
                Text("Do łóżka o \(godzina(dane.lozko))").font(.title3).foregroundStyle(.secondary)
            }
        }
    }

    private func akcja(_ p: Punkt) -> String {
        switch p.id {
        case "nauka": "Zacznij 25 minut"
        case "tren": dane.szkic == nil ? "Zacznij trening" : "Wróć do treningu"
        default: "Zrobione"
        }
    }

    private func zrob(_ p: Punkt) {
        switch p.id {
        case "nauka": zacznij(25, "Nauka")
        case "tren": trening()
        default: withAnimation { dane.przelacz(p.id) }
        }
    }

    // MARK: sprawy raz na jakiś czas

    /// Najwyżej jedna naraz, żeby ekran nie robił się listą zadań.
    private var sprawy: [(Arkusz, String, String, String)] {
        var l: [(Arkusz, String, String, String)] = []
        if dane.tydzienDoPodsumowania != nil { l.append((.niedziela, "Niedziela w 5 minut", "Podsumuj swój tydzień", "calendar")) }
        if let t = dane.kluczTestu { l.append((.test, Dane.nazwaTestu(t), "Sprawdź, ile Ci wychodzi", "stopwatch")) }
        if dane.moznaDodacNawyk { l.append((.nawyk, "Wybierz następny nawyk", "Jeśli obecne jeszcze nie idą, poczekaj", "plus")) }
        return Array(l.prefix(1))
    }

    @ViewBuilder private var drobne: some View {
        if let z = dane.zmianaNaTenTydzien {
            VStack(alignment: .leading, spacing: 2) {
                Text("Twoja zmiana na ten tydzień").font(.subheadline).foregroundStyle(.secondary)
                Text(z).font(.headline)
            }
        }
        ForEach(sprawy, id: \.0) { s in
            Button { arkusz = s.0 } label: {
                HStack(spacing: 14) {
                    Image(systemName: s.3).foregroundStyle(.limonka).frame(width: 26)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.1)
                        Text(s.2).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: opaska i plan

    private var opaska: some View {
        HStack(alignment: .top, spacing: 0) {
            pomiar("Kroki", dane.kroki.map { $0.formatted() } ?? "–", (dane.celKrokow.map { "z \($0.formatted())" } ?? "dzisiaj") + zrodla,
                   Double(dane.kroki ?? 0) / Double(dane.celKrokow ?? 10_000))
            pomiar("Sen", dane.senDzis.map(czasSnu) ?? "–", "cel \(czasSnu(dane.celSnu))", (dane.senDzis ?? 0) / dane.celSnu)
        }
        .padding(.vertical, 6)
    }

    /// Dwa wyniki, gdy kroki liczy i telefon, i opaska.
    private var zrodla: String {
        [("iPhone", "stepsPhone"), ("Mi Band", "stepsBand")].compactMap { n, k in dane.kroki(z: k).map { "\n\(n) \($0.formatted())" } }.joined()
    }

    private func pomiar(_ nazwa: String, _ wartosc: String, _ cel: String, _ czesc: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(nazwa).font(.subheadline).foregroundStyle(.secondary)
            Text(wartosc).font(.title2.weight(.semibold)).monospacedDigit()
            ProgressView(value: min(1, max(0, czesc))).padding(.vertical, 4)
            Text(cel).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, 20)
        .accessibilityElement(children: .combine)
    }

    private func wiersz(_ p: Punkt) -> some View {
        HStack(spacing: 14) {
            Text(p.godz).font(.callout).monospacedDigit().foregroundStyle(.secondary).frame(width: 50, alignment: .leading)
            Image(systemName: p.ikona).foregroundStyle(p.zrobione ? .secondary : Color.limonka).frame(width: 26)
            Text(p.tytul).foregroundStyle(p.zrobione ? .secondary : .primary)
            Spacer(minLength: 0)
            if p.id != "sen" { Ptaszek(on: p.zrobione, nazwa: p.tytul) { p.id == "tren" ? trening() : p.id == "passa" ? (Przerwanie.wspolne.passa = true) : dane.przelacz(p.id) } }
        }
        .padding(.vertical, 2)
    }
}

/// Kółko do zaznaczania.
struct Ptaszek: View {
    let on: Bool, nazwa: String, akcja: () -> Void

    var body: some View {
        Button { withAnimation(.snappy) { akcja() } } label: {
            Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title2)
                .foregroundStyle(on ? Color.limonka : .gray).contentTransition(.symbolEffect(.replace)).frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nazwa).accessibilityValue(on ? "zrobione" : "do zrobienia")
        .sensoryFeedback(.success, trigger: on) { !$0 && $1 }
    }
}

struct WierszNawyku: View {
    @Environment(Dane.self) private var dane
    let n: Nawyk, kroki: () -> Void

    var body: some View {
        let s = dane.stan(n.id, dane.dzis)
        HStack(spacing: 14) {
            Image(systemName: n.ikona).foregroundStyle(.limonka).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(dane.nazwa(n))
                Text(dane.opisNawyku(n)).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Ptaszek(on: s == .zrobiony || s == .maly, nazwa: dane.nazwa(n)) { n.id == "kroki" ? kroki() : dane.przelacz(n.id) }
        }
    }
}

struct WierszWody: View {
    @Environment(Dane.self) private var dane

    var body: some View {
        @Bindable var dane = dane
        HStack(spacing: 14) {
            Image(systemName: "drop").foregroundStyle(.limonka).frame(width: 26)
            Stepper(value: $dane.woda, in: 0...20) {
                Text("Woda")
                Text("\(dane.woda) \(odmiana(dane.woda, "szklanka", "szklanki", "szklanek"))").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .sensoryFeedback(.selection, trigger: dane.woda)
    }
}

import SwiftUI

struct DzisView: View {
    @Environment(Dane.self) private var dane
    @Binding var ekran: Ekran
    let zacznij: (Int, String) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section { teraz.listRowInsets(.init(top: 4, leading: 20, bottom: 20, trailing: 20)) }
                    .listRowBackground(Color.clear).listRowSeparator(.hidden)
                Section { opaska } header: {
                    HStack {
                        Text("Mi Band")
                        Spacer()
                        if let d = dane.opaskaKiedy { Text(d, format: .dateTime.hour().minute()).fontWeight(.regular) }
                    }
                }
                .listRowBackground(Color.clear)
                Section("Plan dnia") { ForEach(dane.plan) { wiersz($0) } }
                    .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.tlo)
            .navigationTitle("Dziś")
            .navigationSubtitle(dane.teraz.formatted(.dateTime.weekday(.wide).day().month(.wide)))
            .toolbar { ToolbarItem { Button("Profil", systemImage: "person") {} } }
        }
    }

    /// Jedna rzecz naraz: to, co jest teraz do zrobienia.
    @ViewBuilder private var teraz: some View {
        if let p = dane.nastepny {
            VStack(alignment: .leading, spacing: 6) {
                Text(p.minuta <= dane.minutaTeraz ? "Teraz" : "O \(p.godzina)").font(.headline).foregroundStyle(.limonka)
                Text(p.tytul).font(.system(size: 40, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                Text(p.opis).font(.title3).foregroundStyle(.secondary)
                Button { zrob(p) } label: { Text(akcja(p)).font(.headline).frame(maxWidth: .infinity, minHeight: 36).foregroundStyle(.black) }
                    .buttonStyle(.glassProminent).padding(.top, 18)
            }
        } else {
            Text("Na dziś wszystko").font(.system(size: 40, weight: .bold))
        }
    }

    private func akcja(_ p: Punkt) -> String {
        switch p.id {
        case "nauka": "Zacznij 25 minut"
        case "trening": "Przejdź do treningu"
        case "sen": "Dobranoc"
        default: "Zrobione"
        }
    }

    private func zrob(_ p: Punkt) {
        switch p.id {
        case "nauka": zacznij(25, "Nauka")
        case "trening": ekran = .trening
        default: withAnimation { dane.przelacz(p) }
        }
    }

    private var opaska: some View {
        HStack(spacing: 0) {
            pomiar("Kroki", dane.kroki.map { $0.formatted() } ?? "–", dane.celKrokow.map { "z \($0.formatted())" } ?? "dzisiaj",
                   Double(dane.kroki ?? 0) / Double(dane.celKrokow ?? 10_000))
            pomiar("Sen", dane.senDzis.map(czasSnu) ?? "–", "cel \(czasSnu(dane.celSnu))", (dane.senDzis ?? 0) / dane.celSnu)
        }
        .padding(.vertical, 6)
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
            Text(p.godzina).font(.callout).monospacedDigit().foregroundStyle(.secondary).frame(width: 50, alignment: .leading)
            Image(systemName: p.ikona).foregroundStyle(p.zrobione ? .secondary : Color.limonka).frame(width: 26)
            Text(p.tytul).foregroundStyle(p.zrobione ? .secondary : .primary)
            Spacer(minLength: 0)
            if p.zrobione { Image(systemName: "checkmark").foregroundStyle(.limonka).accessibilityLabel("Zrobione") }
        }
        .padding(.vertical, 6)
        .swipeActions { Button(p.zrobione ? "Cofnij" : "Zrobione", systemImage: p.zrobione ? "arrow.uturn.backward" : "checkmark") { dane.przelacz(p) }.tint(.limonka) }
        .sensoryFeedback(.success, trigger: p.zrobione)
    }
}

import SwiftUI

struct SenView: View {
    @Environment(Dane.self) private var dane
    @AppStorage("budzik") private var budzik = true
    @State private var godzina = Date()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(dane.senDzis.map(czasSnu) ?? "Brak danych").font(.system(size: 48, weight: .bold)).monospacedDigit()
                        Label("Mi Band, przez Zdrowie", systemImage: "heart.fill").font(.subheadline).foregroundStyle(.secondary)
                        Wykres(nazwa: "Sen", d: dane.dni(dane.sen), cel: dane.celSnu) { "\(Int($0)) h" }
                    }
                    .padding(.vertical, 6)
                }
                Section("Dziś wieczorem") {
                    LabeledContent("Telefon poza pokojem", value: tekst(dane.lozko - 60))
                    LabeledContent("Do łóżka", value: tekst(dane.lozko))
                }
                Section {
                    Toggle("Budzik", isOn: $budzik)
                    if budzik {
                        DatePicker("Pobudka", selection: $godzina, displayedComponents: .hourAndMinute)
                        LabeledContent("Dni", value: "pon.–pt.")
                    }
                } header: { Text("Rano") } footer: { Text("Zadzwoni też przy wyciszonym telefonie.") }
            }
            .scrollContentBackground(.hidden)
            .background(Color.tlo)
            .navigationTitle("Sen")
            .navigationSubtitle("Cel \(czasSnu(dane.celSnu))")
            .toolbar {
                ToolbarItem { Menu("Więcej", systemImage: "ellipsis") { Button("Wpisz sen ręcznie", systemImage: "pencil") {} } }
            }
            .onAppear {
                godzina = Calendar.current.date(bySettingHour: dane.pobudka / 60, minute: dane.pobudka % 60, second: 0, of: dane.teraz) ?? dane.teraz
            }
        }
    }

    private func tekst(_ m: Int) -> String { String(format: "%d:%02d", (m + 1440) % 1440 / 60, (m + 1440) % 60) }
}

/// Jednorazowe przygotowanie. Każdy krok otwiera to, co trzeba, a gotowy sam się odhacza.
struct StartView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                krok("Połącz opaskę", "Kroki i sen przyjdą ze Zdrowia same.", "heart.fill", true)
                krok("Włącz budzik", "Pobudka o 6:45 od poniedziałku do piątku.", "alarm.fill", true)
                krok("Zatrzymaj TikToka w czasie nauki", "Jeden skrót w aplikacji Skróty.", "hand.raised.fill", false)
                krok("Powiadomienia na opasce", "Włącz Progress w Mi Fitness.", "applewatch.radiowaves.left.and.right", false)
            }
            .navigationTitle("Przygotuj Progress")
            .navigationBarTitleDisplayMode(.large)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Gotowe", systemImage: "checkmark") { dismiss() } } }
        }
    }

    private func krok(_ t: String, _ o: String, _ i: String, _ ok: Bool) -> some View {
        Button {} label: {
            HStack(spacing: 14) {
                Image(systemName: i).font(.title3).foregroundStyle(.limonka).frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t).foregroundStyle(.white)
                    Text(o).font(.subheadline).foregroundStyle(.gray)
                }
                Spacer(minLength: 0)
                Image(systemName: ok ? "checkmark" : "chevron.right").foregroundStyle(ok ? Color.limonka : .gray).font(.footnote.weight(.semibold))
            }
            .padding(.vertical, 6)
        }
    }
}

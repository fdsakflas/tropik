import SwiftUI

/// Godziny na każdy dzień i seria dzwonków.
struct BudzikView: View {
    @Environment(Dane.self) private var dane
    private static let dni = [(1, "Poniedziałek"), (2, "Wtorek"), (3, "Środa"), (4, "Czwartek"), (5, "Piątek"), (6, "Sobota"), (0, "Niedziela")]

    var body: some View {
        @Bindable var dane = dane
        List {
            Section("Godziny") {
                ForEach(Self.dni, id: \.0) { d, nazwa in
                    let on = dane.budzikDni.contains(d)
                    HStack(spacing: 14) {
                        WyborGodziny(nazwa, Binding { dane.pobudka(dnia: d) } set: { dane.ustawPobudke($0, dnia: d) }).disabled(!on).opacity(on ? 1 : 0.5)
                        Toggle(nazwa, isOn: Binding { on } set: { dane.przelaczDzienBudzika(d, $0) }).labelsHidden()
                    }
                }
            }
            Section {
                Stepper("Dzwonki: \(dane.ileDzwonkow)", value: $dane.ileDzwonkow, in: 1...5)
                if dane.ileDzwonkow > 1 { Stepper("Co \(dane.odstepDzwonkow) min", value: $dane.odstepDzwonkow, in: 1...15) }
                if let d = dane.budzikDni.min(by: { ($0 + 6) % 7 < ($1 + 6) % 7 }) {
                    LabeledContent(Self.dni.first { $0.0 == d }?.1 ?? "", value: dane.seria(dnia: d).map(godzina).joined(separator: ", "))
                }
            } header: { Text("Seria") } footer: {
                Text("Przesunięcie na ekranie blokady wycisza tylko jeden dzwonek. Całą serię wyłącza przytrzymanie przycisku w Progress przez 5 sekund.")
            }
            Section {
                Toggle("Wibracja na Mi Band", isOn: $dane.budzikNaOpasce)
            } footer: { Text("Razem z dzwonkiem przychodzi ciche powiadomienie. Opaska zawibruje, jeśli powiadomienia Progress są włączone w Mi Fitness i telefon ich nie wycisza.") }
        }
        .grafit()
        .navigationTitle("Budzik").navigationBarTitleDisplayMode(.inline)
    }
}

/// Ekran po budziku. Seria milknie dopiero po pięciu sekundach trzymania.
struct PobudkaView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    @State private var postep = 0.0
    @State private var trzyma = false
    @State private var wylaczone = false

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Button { dismiss() } label: { Label("Zamknij", systemImage: "xmark").labelStyle(.iconOnly).font(.title3).frame(width: 30, height: 30) }
                    .buttonStyle(.glass).buttonBorderShape(.circle)
                Spacer()
            }
            Spacer()
            Text(wylaczone ? "Dzień dobry" : "Pobudka").font(.system(size: 52, weight: .bold))
            Text(wylaczone ? "Budzik wyłączony na dziś." : dane.budzikCzeka ? "Budzik dzwoni do \(dane.koniecSerii)." : "Wyłącz budzik.").font(.title3).foregroundStyle(.secondary)
            Spacer()
            przycisk
            Text(wylaczone ? " " : trzyma ? "Trzymaj dalej" : "Przytrzymaj 5 sekund").font(.headline).foregroundStyle(.secondary).padding(.top, 10)
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(Color.tlo)
        .sensoryFeedback(.success, trigger: wylaczone)
        .sensoryFeedback(.impact, trigger: trzyma)
    }

    private var przycisk: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.12), lineWidth: 12)
            Circle().trim(from: 0, to: postep).stroke(Color.limonka, style: .init(lineWidth: 12, lineCap: .round)).rotationEffect(.degrees(-90))
            Circle().fill(Color.limonka).padding(20).scaleEffect(trzyma ? 0.94 : 1)
            Image(systemName: wylaczone ? "checkmark" : "sun.max.fill").font(.system(size: 60, weight: .semibold)).foregroundStyle(.black)
        }
        .frame(width: 210, height: 210)
        .contentShape(.circle)
        .onLongPressGesture(minimumDuration: 5, maximumDistance: 80) { wylacz() } onPressingChanged: { p in
            guard !wylaczone else { return }
            trzyma = p
            withAnimation(p ? .linear(duration: 5) : .snappy) { postep = p ? 1 : 0 }
        }
        .accessibilityElement().accessibilityLabel("Wyłącz budzik").accessibilityAddTraits(.isButton)
        .accessibilityAction { wylacz() }
        .disabled(wylaczone)
    }

    private func wylacz() {
        guard !wylaczone else { return }
        (wylaczone, trzyma, postep) = (true, false, 1)
        dane.wylaczPobudke()
        Task { try? await Task.sleep(for: .seconds(1.5)); dismiss() }
    }
}

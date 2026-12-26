import SwiftUI

extension Color {
    static let limonka = Color(red: 0.776, green: 0.949, blue: 0.235)
    static let tlo = Color(red: 0.047, green: 0.051, blue: 0.059)
}

enum Ekran: String { case dzis, skupienie, sen, trening, postepy }

@main
struct ProgressApp: App {
    @State private var dane = Dane()

    var body: some Scene {
        WindowGroup { Glowny().environment(dane).tint(.limonka).preferredColorScheme(.dark) }
    }
}

struct Glowny: View {
    @Environment(Dane.self) private var dane
    @State private var ekran = Ekran(rawValue: UserDefaults.standard.string(forKey: "ekran") ?? "") ?? .dzis
    @State private var sesjaOtwarta = UserDefaults.standard.bool(forKey: "sesja")
    @State private var start = UserDefaults.standard.bool(forKey: "start")

    var body: some View {
        TabView(selection: $ekran) {
            Tab("Dziś", systemImage: "sun.max", value: Ekran.dzis) { DzisView(ekran: $ekran, zacznij: zacznij) }
            Tab("Skupienie", systemImage: "timer", value: Ekran.skupienie) { SkupienieView(zacznij: zacznij) }
            Tab("Sen", systemImage: "bed.double", value: Ekran.sen) { SenView() }
            Tab("Trening", systemImage: "dumbbell", value: Ekran.trening) { TreningView() }
            Tab("Postępy", systemImage: "chart.bar", value: Ekran.postepy) { PostepyView() }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory(isEnabled: dane.sesja != nil) {
            if let s = dane.sesja { PasekSesji(sesja: s) { sesjaOtwarta = true } }
        }
        .fullScreenCover(isPresented: $sesjaOtwarta) { SesjaView() }
        .sheet(isPresented: $start) { StartView() }
    }

    private func zacznij(_ minuty: Int, _ co: String) {
        dane.zacznijSkupienie(minuty, co: co)
        sesjaOtwarta = true
    }
}

/// Trwające skupienie nad paskiem kart, tak jak odtwarzacz w Muzyce.
struct PasekSesji: View {
    let sesja: Sesja, otworz: () -> Void

    var body: some View {
        Button(action: otworz) {
            HStack {
                Image(systemName: "timer").foregroundStyle(.limonka)
                Text(sesja.co)
                Spacer()
                Text(timerInterval: sesja.start...sesja.koniec, countsDown: true)
                    .monospacedDigit().multilineTextAlignment(.trailing).foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 18)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

extension ShapeStyle where Self == Color {
    static var limonka: Color { Color.limonka }
}

extension View {
    /// Czytelny podtytuł pod dużym tytułem ekranu.
    func podtytul(_ t: String) -> some View {
        toolbar { ToolbarItem(placement: .largeSubtitle) { Text(t).font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading) } }
    }
}

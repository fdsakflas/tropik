import SwiftUI

struct Cwiczenie: Identifiable, Hashable {
    let id: String, nazwa: String, ile: String, serie: Int, cel: Int, opis: String
}

struct TreningView: View {
    @Environment(Dane.self) private var dane
    @State private var droga: [Cwiczenie] = UserDefaults.standard.bool(forKey: "cwiczenie") ? [Self.plan[0]] : []
    // Projekt pokazuje trening A. W pełnej wersji lista liczy się z planu i poziomu.
    static let plan = [
        Cwiczenie(id: "pompki", nazwa: "Pompki", ile: "3 × 8–15", serie: 3, cel: 12, opis: "Ciało proste od głowy do pięt. Łokcie skosem do tyłu."),
        Cwiczenie(id: "wioslo2", nazwa: "Wiosłowanie plecakiem", ile: "3 × 10–15", serie: 3, cel: 12, opis: "Pochyl się prawie do poziomu, plecy proste."),
        Cwiczenie(id: "boki", nazwa: "Unoszenie ramion bokiem", ile: "3 × 12–15", serie: 3, cel: 12, opis: "Unoś do wysokości barków, bez bujania."),
        Cwiczenie(id: "bulgarski", nazwa: "Wykroki bułgarskie", ile: "2 × 8–12 na nogę", serie: 2, cel: 10, opis: "Ciężar na przedniej stopie."),
        Cwiczenie(id: "nogi", nazwa: "Unoszenie nóg leżąc", ile: "2 × 8–15", serie: 2, cel: 12, opis: "Dół pleców cały czas przy podłodze."),
    ]

    var body: some View {
        NavigationStack(path: $droga) {
            List {
                Section {
                    ForEach(Self.plan) { c in
                        NavigationLink(value: c) {
                            HStack(spacing: 14) {
                                Image("th_" + c.id).resizable().scaledToFit().frame(width: 64, height: 64)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.nazwa)
                                    Text(c.ile).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } header: { Text("Trening \(dane.nastepnyTrening), około 25 minut") }
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .background(Color.tlo)
            .navigationTitle("Trening")
            .podtytul("\(dane.treningiWTygodniu) z 3 w tym tygodniu")
            .navigationDestination(for: Cwiczenie.self) { CwiczenieView(c: $0) }
            .safeAreaInset(edge: .bottom) {
                Button { droga = [Self.plan[0]] } label: { Text("Zacznij trening").font(.headline).frame(maxWidth: .infinity, minHeight: 36).foregroundStyle(.black) }
                    .buttonStyle(.glassProminent).padding(.horizontal, 20).padding(.bottom, 10)
            }
        }
    }
}

struct CwiczenieView: View {
    let c: Cwiczenie
    @State private var ile = 12
    @State private var seria = 1

    var body: some View {
        VStack(spacing: 0) {
            Image("hero-pompki").resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, 8)
            VStack(alignment: .leading, spacing: 6) {
                Text(c.nazwa).font(.largeTitle.bold())
                Text(c.opis).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack {
                Button { ile = max(0, ile - 1) } label: { Label("Mniej", systemImage: "minus").frame(width: 30, height: 30) }
                Spacer()
                VStack(spacing: 0) {
                    Text("\(ile)").font(.system(size: 84, weight: .semibold)).monospacedDigit().contentTransition(.numericText(value: Double(ile)))
                    Text("seria \(seria) z \(c.serie)").foregroundStyle(.secondary)
                }
                Spacer()
                Button { ile += 1 } label: { Label("Więcej", systemImage: "plus").frame(width: 30, height: 30) }
            }
            .labelStyle(.iconOnly).font(.title2).buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.large)
            .padding(.vertical, 18)
            Button { withAnimation { seria = min(c.serie, seria + 1) } } label: {
                Text("Seria zrobiona").font(.headline).frame(maxWidth: .infinity, minHeight: 36).foregroundStyle(.black)
            }
            .buttonStyle(.glassProminent)
        }
        .padding(20)
        .background(LinearGradient(colors: [Color(white: 0.2), .tlo], startPoint: .top, endPoint: .center).ignoresSafeArea())
        .animation(.snappy, value: ile)
        .sensoryFeedback(.selection, trigger: ile)
        .sensoryFeedback(.success, trigger: seria)
        .toolbar { ToolbarItem { Button("Obróć postać", systemImage: "rotate.3d") {} } }
        .toolbarVisibility(.hidden, for: .tabBar)
        .navigationBarTitleDisplayMode(.inline)
    }
}

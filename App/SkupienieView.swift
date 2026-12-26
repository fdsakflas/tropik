import SwiftUI

struct SkupienieView: View {
    @Environment(Dane.self) private var dane
    let zacznij: (Int, String) -> Void
    @AppStorage("skupienieMinuty") private var minuty = 25
    @AppStorage("skupienieCo") private var co = "Nauka"
    @AppStorage(Przerwanie.kluczUzycia) private var uzyte: Date?
    @State private var instrukcja = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Na czym", selection: $co) { ForEach(["Nauka", "Czytanie", "Projekt"], id: \.self) { Text($0) } }
                    .pickerStyle(.segmented).padding(.horizontal, 20).padding(.top, 8)
                Spacer(minLength: 12)
                Pokretlo(minuty: $minuty).frame(maxWidth: 310).padding(.horizontal, 34)
                Spacer(minLength: 12)
                if uzyte == nil {
                    Button("Zatrzymaj TikToka w czasie nauki", systemImage: "hand.raised") { instrukcja = true }.font(.callout)
                } else {
                    Label("TikTok na pauzie", systemImage: "hand.raised.fill").font(.callout)
                }
                GlownyPrzycisk("Zacznij") { zacznij(minuty, co) }.disabled(dane.sesja != nil).padding(20)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.tlo)
            .navigationTitle("Skupienie")
            .podtytul("Dziś \(dane.skupienie(dane.dzis)) min")
            .sheet(isPresented: $instrukcja) { NavigationStack { TikTokView() } }
        }
    }
}

/// Czas ustawia się palcem po tarczy, co 5 minut, z wyczuwalnym skokiem.
struct Pokretlo: View {
    @Binding var minuty: Int
    private let zakres = 5...60

    var body: some View {
        GeometryReader { g in
            let bok = min(g.size.width, g.size.height), r = bok / 2 - 16, kat = Double(minuty) / 60 * 2 * .pi - .pi / 2
            ZStack {
                ForEach(0..<60, id: \.self) { i in
                    Capsule().fill(i < minuty ? Color.limonka : .white.opacity(i % 5 == 0 ? 0.35 : 0.15))
                        .frame(width: 3, height: i % 5 == 0 ? 22 : 14)
                        .offset(y: -r).rotationEffect(.degrees(Double(i) * 6))
                }
                VStack(spacing: 0) {
                    Text("\(minuty)").font(.system(size: 92, weight: .semibold)).monospacedDigit().contentTransition(.numericText(value: Double(minuty)))
                    Text("minut").font(.title3).foregroundStyle(.secondary)
                }
                Circle().fill(.clear).frame(width: 40, height: 40).glassEffect(.regular.tint(.limonka).interactive(), in: .circle)
                    .offset(x: cos(kat) * r, y: sin(kat) * r)
            }
            .frame(width: g.size.width, height: g.size.height)
            .contentShape(.circle)
            .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                let dx = v.location.x - g.size.width / 2, dy = v.location.y - g.size.height / 2
                guard hypot(dx, dy) > 40 else { return }
                var a = atan2(dy, dx) + .pi / 2
                if a < 0 { a += 2 * .pi }
                var n = Int((a / (2 * .pi) * 12).rounded()) * 5
                if n == 0 { n = minuty > 30 ? 60 : 5 }
                // Palec nie przeskakuje między 60 a 5 minut.
                if n != minuty, abs(n - minuty) <= 30 { withAnimation(.snappy(duration: 0.15)) { minuty = n } }
            })
        }
        .aspectRatio(1, contentMode: .fit)
        .sensoryFeedback(.selection, trigger: minuty)
        .accessibilityElement()
        .accessibilityLabel("Czas skupienia")
        .accessibilityValue("\(minuty) minut")
        .accessibilityAdjustableAction { minuty = min(zakres.upperBound, max(zakres.lowerBound, minuty + ($0 == .increment ? 5 : -5))) }
    }
}

/// Pokazuje się, gdy w trakcie nauki ktoś otworzy TikToka (automatyzacja w Skrótach).
struct PrzerwanieView: View {
    let sesja: Sesja, przesuniecie: TimeInterval, wracam: () -> Void, koniec: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Spacer()
            Text("Teraz \(sesja.co.lowercased())").font(.system(size: 52, weight: .bold))
            Text("Reszta poczeka. Koniec o \(sesja.koniec.addingTimeInterval(przesuniecie).formatted(date: .omitted, time: .shortened)).").font(.title3).foregroundStyle(.secondary)
            Spacer()
            GlownyPrzycisk("Wracam", akcja: wracam)
            SzklanyPrzycisk("Zakończ skupienie", akcja: koniec)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.tlo)
    }
}

struct SesjaView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    @State private var przerwanie = Przerwanie.wspolne

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let s = dane.sesja {
                TimelineView(.periodic(from: s.start, by: 1)) { t in
                    let zostalo = max(0, s.koniec.timeIntervalSince(t.date).rounded(.up))
                    if przerwanie.nauka, zostalo > 0 {
                        PrzerwanieView(sesja: s, przesuniecie: dane.przesuniecie) { przerwanie.nauka = false } koniec: { zakoncz() }
                    } else {
                        zegar(s, zostalo)
                    }
                }
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onDisappear { przerwanie.nauka = false }
        .onAppear { if Glowny.argument("przerwanie") != nil { przerwanie.nauka = true } }
    }

    private func zegar(_ s: Sesja, _ zostalo: TimeInterval) -> some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: { Label("Zwiń", systemImage: "chevron.down").labelStyle(.iconOnly).font(.title3).frame(width: 30, height: 30) }
                    .buttonStyle(.glass).buttonBorderShape(.circle)
                Spacer()
            }
            Spacer()
            Text(zostalo > 0 ? s.co : "Zrobione").font(.title3).foregroundStyle(.secondary)
            Text(Duration.seconds(zostalo).formatted(.time(pattern: .minuteSecond)))
                .font(.system(size: 104, weight: .semibold)).monospacedDigit().minimumScaleFactor(0.6).lineLimit(1)
                .contentTransition(.numericText(countsDown: true))
            ProgressView(value: 1 - zostalo / max(1, s.koniec.timeIntervalSince(s.start))).frame(width: 220).padding(.top, 10)
            Spacer()
            if zostalo > 0 { SzklanyPrzycisk("Skończ wcześniej") { zakoncz() } } else { GlownyPrzycisk("Gotowe") { zakoncz() } }
        }
        .padding(20)
        .sensoryFeedback(.success, trigger: zostalo == 0)
    }

    private func zakoncz() {
        dismiss()
        dane.zakonczSkupienie()
    }
}

/// Dwadzieścia sekund przed TikTokiem poza nauką, dla starszego skrótu.
struct PauzaView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let aplikacja: Pause.App
    @State private var koniec = Date().addingTimeInterval(20)

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { t in
            let n = max(0, Int(koniec.timeIntervalSince(t.date).rounded(.up)))
            VStack(spacing: 14) {
                Text("Na pewno \(aplikacja.nazwa)?").font(.title.bold())
                Text("Weź kilka spokojnych oddechów.").foregroundStyle(.secondary)
                Text("\(n)").font(.system(size: 84, weight: .semibold)).monospacedDigit()
                GlownyPrzycisk("Jednak nie") { dismiss() }
                SzklanyPrzycisk("Otwórz \(aplikacja.nazwa)") { Pause.allow(minutes: 10); openURL(aplikacja.url); dismiss() }.disabled(n > 0)
            }
            .padding(24)
        }
        .presentationDetents([.medium])
    }
}

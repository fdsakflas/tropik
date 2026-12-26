import SwiftUI

struct SkupienieView: View {
    @Environment(Dane.self) private var dane
    let zacznij: (Int, String) -> Void
    @AppStorage("skupienieMinuty") private var minuty = 25
    @AppStorage("skupienieCo") private var co = "Nauka"

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Na czym", selection: $co) { ForEach(["Nauka", "Czytanie", "Projekt"], id: \.self) { Text($0) } }
                    .pickerStyle(.segmented).padding(.horizontal, 20).padding(.top, 8)
                Spacer(minLength: 12)
                Pokretlo(minuty: $minuty).frame(maxWidth: 310).padding(.horizontal, 34)
                Spacer(minLength: 12)
                VStack(spacing: 4) {
                    Label("TikTok, YouTube i Instagram na pauzie", systemImage: "hand.raised.fill")
                    Text("Na koniec opaska zawibruje.").foregroundStyle(.secondary)
                }
                .font(.callout).padding(.horizontal, 20)
                Button { zacznij(minuty, co) } label: { Text("Zacznij").font(.headline).frame(maxWidth: .infinity, minHeight: 36).foregroundStyle(.black) }
                    .buttonStyle(.glassProminent).disabled(dane.sesja != nil).padding(20)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.tlo)
            .navigationTitle("Skupienie")
            .podtytul("Dziś \(dane.skupienie(dane.dzis)) min")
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
    @Environment(Dane.self) private var dane
    let aplikacja: String, wracam: () -> Void, koniec: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Spacer()
            Text("Teraz \(dane.sesja?.co.lowercased() ?? "nauka")").font(.system(size: 52, weight: .bold))
            if let s = dane.sesja {
                Text("\(aplikacja) poczeka. Koniec o \(s.koniec.addingTimeInterval(dane.przesuniecie).formatted(date: .omitted, time: .shortened)).").font(.title3).foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: wracam) { Text("Wracam").font(.headline).frame(maxWidth: .infinity, minHeight: 36).foregroundStyle(.black) }
                .buttonStyle(.glassProminent)
            Button(action: koniec) { Text("Zakończ skupienie").font(.headline).frame(maxWidth: .infinity, minHeight: 36) }
                .buttonStyle(.glass)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.tlo)
    }
}

struct SesjaView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    @State private var przerwanie = UserDefaults.standard.bool(forKey: "przerwanie")

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if przerwanie {
                PrzerwanieView(aplikacja: "TikTok") { przerwanie = false } koniec: { dane.zakonczSkupienie(); dismiss() }
            } else if let s = dane.sesja {
                TimelineView(.periodic(from: s.start, by: 1)) { t in
                    let calosc = s.koniec.timeIntervalSince(s.start), zostalo = max(0, s.koniec.timeIntervalSince(t.date))
                    VStack(spacing: 0) {
                        HStack {
                            Button { dismiss() } label: { Label("Zwiń", systemImage: "chevron.down").labelStyle(.iconOnly).font(.title3).frame(width: 30, height: 30) }.buttonStyle(.glass).buttonBorderShape(.circle)
                            Spacer()
                        }
                        Spacer()
                        Text(zostalo > 0 ? s.co : "Zrobione").font(.title3).foregroundStyle(.secondary)
                        Text(Duration.seconds(zostalo).formatted(.time(pattern: .minuteSecond)))
                            .font(.system(size: 104, weight: .semibold)).monospacedDigit().minimumScaleFactor(0.6).lineLimit(1)
                            .contentTransition(.numericText(countsDown: true))
                        ProgressView(value: 1 - zostalo / max(1, calosc)).frame(width: 220).padding(.top, 10)
                        Spacer()
                        Button { dane.zakonczSkupienie(); dismiss() } label: {
                            Text(zostalo > 0 ? "Skończ wcześniej" : "Gotowe").font(.headline).frame(maxWidth: .infinity, minHeight: 36)
                        }
                        .buttonStyle(.glass)
                    }
                    .padding(20)
                    .sensoryFeedback(.success, trigger: zostalo == 0)
                }
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }
}

import Charts
import SwiftUI

extension Color {
    static let limonka = Color(red: 0.776, green: 0.949, blue: 0.235)
    static let tlo = Color(red: 0.047, green: 0.051, blue: 0.059)
}

extension ShapeStyle where Self == Color {
    static var limonka: Color { Color.limonka }
}

extension View {
    /// Czytelny podtytuł pod dużym tytułem ekranu.
    func podtytul(_ t: String) -> some View {
        toolbar {
            ToolbarItem(placement: .largeSubtitle) {
                Text(t).font(.subheadline).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    func grafit() -> some View { scrollContentBackground(.hidden).background(Color.tlo) }

    /// Przycisk zamknięcia dla ekranu, który bywa też podstroną.
    func zamykany() -> some View { modifier(Zamykany()) }

    /// Wygląd formularzy i arkuszy z listą.
    func arkusz(_ tytul: String) -> some View { navigationTitle(tytul).navigationBarTitleDisplayMode(.inline) }
}

private struct Zamykany: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    func body(content: Content) -> some View {
        content.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zamknij", systemImage: "xmark") { dismiss() } } }
    }
}

/// Główny limonkowy przycisk na całą szerokość.
struct GlownyPrzycisk: View {
    let tytul: String, akcja: () -> Void
    init(_ tytul: String, akcja: @escaping () -> Void) { (self.tytul, self.akcja) = (tytul, akcja) }

    var body: some View {
        Button(action: akcja) { Text(tytul).font(.headline).frame(maxWidth: .infinity, minHeight: 36).foregroundStyle(.black) }
            .buttonStyle(.glassProminent)
    }
}

struct SzklanyPrzycisk: View {
    let tytul: String, akcja: () -> Void
    init(_ tytul: String, akcja: @escaping () -> Void) { (self.tytul, self.akcja) = (tytul, akcja) }

    var body: some View {
        Button(action: akcja) { Text(tytul).font(.headline).frame(maxWidth: .infinity, minHeight: 36) }.buttonStyle(.glass)
    }
}

/// Godzina zapisana jako minuty od północy.
struct WyborGodziny: View {
    let tytul: String
    @Binding var minuty: Int
    init(_ tytul: String, _ minuty: Binding<Int>) { self.tytul = tytul; _minuty = minuty }

    var body: some View {
        DatePicker(tytul, selection: Binding {
            Calendar.current.date(bySettingHour: minuty / 60, minute: minuty % 60, second: 0, of: Date()) ?? Date()
        } set: {
            let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
            minuty = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        }, displayedComponents: .hourAndMinute)
    }
}

/// Dni tygodnia do zaznaczenia, 0 = niedziela.
struct WyborDni: View {
    @Binding var dni: [Int]
    private static let nazwy = [(1, "Pn", "poniedziałek"), (2, "Wt", "wtorek"), (3, "Śr", "środa"), (4, "Cz", "czwartek"), (5, "Pt", "piątek"), (6, "So", "sobota"), (0, "Nd", "niedziela")]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Self.nazwy, id: \.0) { d, n, pelna in
                let on = dni.contains(d)
                Button { dni = on ? dni.filter { $0 != d } : (dni + [d]).sorted() } label: {
                    Text(n).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(on ? .black : .white)
                        .background(on ? Color.limonka : Color.white.opacity(0.1), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(pelna).accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: dni)
    }
}

struct Dzien: Identifiable {
    let id: Date, wartosc: Double
}

extension Dane {
    func dni(_ f: (String) -> Double?) -> [Dzien] { tydzien7.map { Dzien(id: Calendar.current.startOfDay(for: Self.data($0)), wartosc: f($0) ?? 0) } }
}

func srednia(_ d: [Dzien]) -> Double {
    let v = d.map(\.wartosc).filter { $0 > 0 }
    return v.isEmpty ? 0 : v.reduce(0, +) / Double(v.count)
}

/// Siedem słupków, dzisiejszy w limonce, i przerywana linia celu.
struct Wykres: View {
    @Environment(Dane.self) private var dane
    let nazwa: String, d: [Dzien], cel: Double?, os: (Double) -> String

    var body: some View {
        Chart {
            ForEach(d) { x in
                BarMark(x: .value("Dzień", x.id, unit: .day), y: .value(nazwa, x.wartosc), width: .ratio(0.55))
                    .foregroundStyle(Calendar.current.isDate(x.id, inSameDayAs: dane.teraz) ? Color.limonka : Color.white.opacity(0.35))
                    .clipShape(.rect(cornerRadius: 5))
            }
            if let cel {
                RuleMark(y: .value("Cel", cel)).lineStyle(.init(lineWidth: 1, dash: [4, 4])).foregroundStyle(Color.gray)
            }
        }
        .chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true) } }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { v in
                AxisGridLine()
                AxisValueLabel { if let y = v.as(Double.self) { Text(os(y)) } }
            }
        }
        .frame(height: 150)
        .padding(.top, 10)
    }
}

import Charts
import SwiftUI

struct PostepyView: View {
    @Environment(Dane.self) private var dane

    var body: some View {
        let f = dane.dni { Double(dane.skupienie($0)) }, k = dane.dni { dane.liczbaKrokow($0).map(Double.init) }
        NavigationStack {
            ScrollView {
                VStack(spacing: 34) {
                    czesc("Skupienie", "\(Int(f.map(\.wartosc).reduce(0, +))) min w ostatnich 7 dniach") {
                        Wykres(nazwa: "Skupienie", d: f, cel: nil) { "\(Int($0)) min" }
                    }
                    czesc("Kroki", "średnio \(Int(srednia(k)).formatted()) dziennie") {
                        Wykres(nazwa: "Kroki", d: k, cel: dane.celKrokow.map(Double.init)) { "\(Int($0 / 1000)) tys." }
                    }
                    czesc("Trening", "\(dane.treningiWTygodniu) z 3 w tym tygodniu") { EmptyView() }
                }
                .padding(20)
            }
            .background(Color.tlo)
            .navigationTitle("Postępy")
            .navigationSubtitle("Ostatnie 7 dni")
        }
    }

    private func czesc(_ nazwa: String, _ opis: String, @ViewBuilder tresc: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(nazwa).font(.title2.bold())
            Text(opis).foregroundStyle(.secondary)
            tresc()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Dzien: Identifiable {
    let id: Date, wartosc: Double
}

extension Dane {
    func dni(_ f: (String) -> Double?) -> [Dzien] {
        (0..<7).reversed().map { i in
            let d = Calendar.current.startOfDay(for: dzien(i))
            return Dzien(id: d, wartosc: f(Self.klucz(d)) ?? 0)
        }
    }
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

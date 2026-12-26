import Charts
import SwiftUI

struct PostepyView: View {
    @Environment(Dane.self) private var dane
    @State private var wynik = "Pompki"

    private static let cwiczenia: [(String, [String], String)] = [
        ("Pompki", ["pompki", "pompki_wyzej", "pompki_wolne", "pompki_trudne"], ""), ("Pompki z łóżka", ["pompki_lozko"], ""), ("Biodra w górze", ["pike"], ""),
        ("Podciąganie", ["podchwyt", "nachwyt"], ""), ("Wiosłowanie", ["wioslo", "wioslo2"], ""), ("Przysiady", ["przysiad"], ""), ("Wykroki", ["bulgarski"], ""),
        ("Unoszenie nóg", ["nogi"], ""), ("Plank", ["plank"], " s"), ("Plank bokiem", ["plank_bok"], " s"), ("Zwis", ["zwis"], " s"),
    ]

    var body: some View {
        let f = dane.dni { Double(dane.skupienie($0)) }, k = dane.dni { dane.liczbaKrokow($0).map(Double.init) }
        NavigationStack {
            ScrollView {
                VStack(spacing: 34) {
                    czesc("Skupienie", "\(Int(f.map(\.wartosc).reduce(0, +))) min w ostatnich 7 dniach") {
                        Wykres(nazwa: "Skupienie", d: f, cel: nil) { "\(Int($0)) min" }
                    }
                    czesc("Kroki", srednia(k) > 0 ? "średnio \(Int(srednia(k)).formatted()) dziennie" : "Jeszcze bez danych") {
                        if srednia(k) > 0 { Wykres(nazwa: "Kroki", d: k, cel: dane.celKrokow.map(Double.init)) { "\(Int($0 / 1000)) tys." } }
                    }
                    treningi
                    odznaki
                    czesc("Historia", "") {
                        NavigationLink { HistoriaView() } label: { LabeledContent("Treningi, testy i niedziele") { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)) }.contentShape(.rect) }
                            .buttonStyle(.plain).padding(.vertical, 8)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 20)
            }
            .background(Color.tlo)
            .navigationTitle("Postępy")
            .podtytul("Ostatnie 7 dni")
        }
    }

    private func czesc(_ nazwa: String, _ opis: String, @ViewBuilder tresc: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(nazwa).font(.title2.bold())
            if !opis.isEmpty { Text(opis).foregroundStyle(.secondary) }
            tresc()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var treningi: some View {
        let s = dane.seriaTygodni, dostepne = Self.cwiczenia.filter { dane.rekord($0.1) != nil }
        return czesc("Trening", "\(dane.treningiWTygodniu) z 3 w tym tygodniu" + (s > 0 ? ", \(s) \(odmiana(s, "tydzień", "tygodnie", "tygodni")) z rzędu" : "")) {
            if let w = dostepne.first(where: { $0.0 == wynik }) ?? dostepne.first {
                let p = dane.przebieg(w.1)
                HStack {
                    Picker("Ćwiczenie", selection: Binding { w.0 } set: { wynik = $0 }) { ForEach(dostepne, id: \.0) { Text($0.0).tag($0.0) } }.labelsHidden()
                    Spacer()
                    Text("Rekord \(dane.rekord(w.1) ?? 0)\(w.2)").foregroundStyle(.secondary)
                }
                .padding(.top, 6)
                Chart(Array(p.suffix(12).enumerated()), id: \.offset) { i, x in
                    LineMark(x: .value("Trening", i), y: .value("Wynik", x.wynik)).foregroundStyle(.limonka)
                    PointMark(x: .value("Trening", i), y: .value("Wynik", x.wynik)).foregroundStyle(.limonka)
                }
                .chartXAxis(.hidden).chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
                .frame(height: 130)
            }
        }
    }

    private var odznaki: some View {
        let l = dane.odznaki.filter { !$0.drazek || !dane.brakDrazka || dane.maOdznake($0.id) }
        return czesc("Odznaki", "\(l.filter { dane.maOdznake($0.id) }.count) z \(l.count)") {
            ForEach(l) { o in
                let ma = dane.maOdznake(o.id)
                HStack(spacing: 14) {
                    Image(systemName: ma ? "checkmark.seal.fill" : "seal").font(.title2).foregroundStyle(ma ? Color.limonka : .gray).frame(width: 30)
                    Text(o.nazwa).foregroundStyle(ma ? .primary : .secondary)
                    Spacer(minLength: 0)
                    if !ma, o.cel > 1 { Text("\(min(o.wynik, o.cel)) z \(o.cel)").font(.subheadline).monospacedDigit().foregroundStyle(.secondary) }
                }
                .padding(.vertical, 6)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct HistoriaView: View {
    @Environment(Dane.self) private var dane

    var body: some View {
        List {
            Section("Ostatnie treningi") {
                if dane.sesje.isEmpty { Text("Jeszcze bez treningów").foregroundStyle(.secondary) }
                ForEach(Array(dane.sesje.suffix(20).reversed().enumerated()), id: \.offset) { _, s in
                    let n = dane.liczbaSerii(s)
                    LabeledContent {
                        Text("\(n) \(odmiana(n, "seria", "serie", "serii"))")
                    } label: {
                        Text("Trening \(s["type"] as? String ?? "")")
                        Text(dzien(s["date"] as? String ?? "")).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            if !dane.testy.isEmpty {
                Section("Testy") {
                    ForEach(Array(dane.testy.enumerated()), id: \.offset) { _, t in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Dane.nazwaTestu(t["k"] as? String ?? ""))
                            Text([("pompki", "pompki", ""), ("front", "plank", " s"), ("zwis", "zwis", " s"), ("podc", "podciągnięcia", "")].compactMap { k, n, j in (t[k] as? NSNumber).map { "\(n) \($0)\(j)" } }.joined(separator: ", "))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            let r = dane.slownik("rev")
            ForEach(r.keys.sorted().reversed().prefix(6), id: \.self) { k in
                let v = r[k] as? [String: Any] ?? [:]
                Section("Tydzień od \(dzien(k))") {
                    ForEach([("a", "Wyszło"), ("b", "Przeszkadzało"), ("c", "Zmiana")], id: \.0) { p, n in
                        if let x = v[p] as? String, !x.isEmpty { VStack(alignment: .leading, spacing: 2) { Text(n).font(.subheadline).foregroundStyle(.secondary); Text(x) } }
                    }
                }
            }
        }
        .grafit()
        .navigationTitle("Historia").navigationBarTitleDisplayMode(.inline)
    }

    private func dzien(_ k: String) -> String { Dane.data(k).formatted(.dateTime.day().month(.wide)) }
}

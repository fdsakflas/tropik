import SwiftUI

/// Wszystkie nawyki z ostatnimi siedmioma dniami.
struct NawykiView: View {
    @Environment(Dane.self) private var dane
    @State private var nowy = ""
    @State private var dodawanie = false
    @State private var wybor = false
    @State private var kroki = false

    var body: some View {
        List {
            Section {
                ForEach(dane.mojeNawyki) { n in
                    VStack(alignment: .leading, spacing: 8) {
                        WierszNawyku(n: n) { kroki = true }
                        kropki(n).padding(.leading, 40)
                    }
                }
                if dane.moznaDodacNawyk { Button("Dodaj następny nawyk", systemImage: "plus") { wybor = true } }
            } footer: { Text("Kropki to ostatnie 7 dni. Nowy nawyk dochodzi co dwa tygodnie. Gorszy dzień niczego nie psuje.") }
            Section("Twoje własne") {
                ForEach(dane.wlasneNawyki) { w in
                    HStack {
                        Text(w.nazwa)
                        Spacer()
                        Ptaszek(on: dane.wlasnyZrobiony(w.id), nazwa: w.nazwa) { dane.przelaczWlasny(w.id) }
                    }
                    .swipeActions { Button("Usuń", systemImage: "trash", role: .destructive) { dane.usunWlasny(w.id) } }
                }
                if dane.wlasneNawyki.count < 8 { Button("Dodaj własny", systemImage: "plus") { dodawanie = true } }
            }
            Section {
                ForEach([("b", "Śniadanie"), ("p", "Coś po treningu"), ("x", "Białko"), ("w", "Warzywa i owoce"), ("h", "Woda zamiast słodkich napojów")], id: \.0) { k, t in
                    HStack {
                        Text(t)
                        Spacer()
                        Ptaszek(on: dane.jedzenie(k), nazwa: t) { dane.przelaczJedzenie(k) }
                    }
                }
                WierszWody()
            } header: { Text("Jedzenie i woda") } footer: { Text("Rośniesz, więc się nie odchudzaj. 3 posiłki, 1–2 przekąski i białko w każdym posiłku. Bez odżywek i liczenia kalorii.") }
        }
        .grafit()
        .navigationTitle("Nawyki").navigationBarTitleDisplayMode(.inline)
        .alert("Nowy nawyk", isPresented: $dodawanie) {
            TextField("Nazwa", text: $nowy)
            Button("Dodaj") { let n = nowy.trimmingCharacters(in: .whitespaces); if !n.isEmpty { dane.dodajWlasny(String(n.prefix(40))) }; nowy = "" }
            Button("Anuluj", role: .cancel) { nowy = "" }
        }
        .sheet(isPresented: $wybor) { NowyNawykView().environment(dane) }
        .wpiszKroki($kroki)
    }

    private func kropki(_ n: Nawyk) -> some View {
        HStack(spacing: 6) {
            ForEach(dane.tydzien7, id: \.self) { k in
                let s = k < (dane.nawykOd(n.id) ?? k) ? StanNawyku.wolne : dane.stan(n.id, k)
                Circle().fill(s == .zrobiony ? Color.limonka : s == .maly ? Color.limonka.opacity(0.45) : .white.opacity(s == .pusty ? 0.22 : 0.08)).frame(width: 8, height: 8)
            }
        }
        .accessibilityHidden(true)
    }
}

struct NowyNawykView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    @State private var wlasny = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(dane.wolneNawyki) { n in
                    if n.id == "moj" {
                        Section("Coś własnego") {
                            TextField("Na przykład rysowanie", text: $wlasny)
                            Button("Dodaj") { dodaj(n.id) }.disabled(wlasny.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    } else {
                        Button { dodaj(n.id) } label: {
                            Label {
                                Text(n.nazwa).foregroundStyle(.white)
                                Text(n.opis).font(.subheadline).foregroundStyle(.gray)
                            } icon: { Image(systemName: n.ikona) }
                        }
                    }
                }
            }
            .arkusz("Następny nawyk")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Zamknij", systemImage: "xmark") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func dodaj(_ id: String) {
        dane.dodajNawyk(id, wlasny: String(wlasny.trimmingCharacters(in: .whitespaces).prefix(40)))
        dismiss()
    }
}

struct MaleWersjeView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(dane.maleWersje) { n in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(n.mala)
                                Text(dane.nazwa(n)).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Ptaszek(on: dane.stan(n.id, dane.dzis) == .maly, nazwa: n.mala) { dane.przelaczMala(n.id) }
                        }
                    }
                } footer: { Text("Gorszy dzień to nie porażka. Zrób małą wersję tego, na co masz siłę. Liczy się tak samo.") }
            }
            .arkusz("Dziś tylko 5 minut")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Gotowe", systemImage: "checkmark") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

struct NiedzielaView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    @State private var klucz = ""
    @State private var a = ""
    @State private var b = ""
    @State private var c = ""

    var body: some View {
        NavigationStack {
            Form {
                if !klucz.isEmpty {
                    let t = dane.statystyki(klucz)
                    Section("Twój tydzień") {
                        LabeledContent("Skupienie", value: "\(t.skupienie) min")
                        LabeledContent("Treningi", value: "\(t.treningi) z 3")
                        LabeledContent("Noce bez telefonu", value: "\(t.noce) z 7")
                        if let k = t.kroki { LabeledContent("Kroki, średnio", value: k.formatted()) }
                        if let h = t.sen { LabeledContent("Sen, średnio", value: czasSnu((h * 4).rounded() / 4)) }
                    }
                }
                Section("Co wyszło?") { TextField("Na przykład: trening w środę", text: $a, axis: .vertical) }
                Section("Co przeszkadzało?") { TextField("Na przykład: późne lekcje", text: $b, axis: .vertical) }
                Section("Jedna zmiana na nowy tydzień") { TextField("Na przykład: trening o 17:00", text: $c, axis: .vertical) }
            }
            .arkusz("Niedziela w 5 minut")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Później", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Zapisz", systemImage: "checkmark") { dane.podsumuj(klucz, a, b, c); dismiss() }.disabled(klucz.isEmpty) }
            }
            .onAppear { klucz = dane.tydzienDoPodsumowania ?? "" }
        }
    }
}

struct TestView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.dismiss) private var dismiss
    @State private var wyniki: [String: Int] = [:]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    pole("Pompki, powtórzenia", "pompki")
                    pole("Plank przodem, sekundy", "front")
                    if !dane.brakDrazka {
                        pole("Zwis, sekundy", "zwis")
                        pole("Pełne podciągnięcia", "podc")
                    }
                } footer: { Text("Zatrzymaj się 2 powtórzenia przed końcem sił. Czego nie robisz, zostaw puste.") }
            }
            .arkusz(dane.kluczTestu.map(Dane.nazwaTestu) ?? "Test")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Zamknij", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Zapisz", systemImage: "checkmark") { dane.zapiszTest(wyniki); dismiss() }.disabled(wyniki.isEmpty) }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func pole(_ t: String, _ k: String) -> some View {
        LabeledContent(t) {
            TextField("0", value: Binding { wyniki[k] } set: { wyniki[k] = $0.map { min(999, max(0, $0)) } }, format: .number).keyboardType(.numberPad).multilineTextAlignment(.trailing)
        }
    }
}

private struct WpisKrokow: ViewModifier {
    @Environment(Dane.self) private var dane
    @Binding var pokaz: Bool
    @State private var n = ""

    func body(content: Content) -> some View {
        content.alert("Kroki dzisiaj", isPresented: $pokaz) {
            TextField("Liczba kroków", text: $n).keyboardType(.numberPad)
            Button("Zapisz") { if let v = Int(n), (0...100_000).contains(v) { dane.wpiszKroki(v, dane.dzis) }; n = "" }
            Button("Anuluj", role: .cancel) { n = "" }
        } message: { Text("Zwykle przychodzą same z opaski.") }
    }
}

extension View {
    func wpiszKroki(_ pokaz: Binding<Bool>) -> some View { modifier(WpisKrokow(pokaz: pokaz)) }
}

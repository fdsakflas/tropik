import SwiftUI

/// Krótkie wejście na TikToka o stałej porze. Wiadomość wkleja i wysyła człowiek.
struct PassaView: View {
    @Environment(Dane.self) private var dane
    @Environment(\.openURL) private var openURL
    @State private var tekst = ""
    @State private var brakZgody = false
    @State private var brakTikToka = false

    var body: some View {
        Form {
            Section {
                TextField("Na przykład: hej, co tam?", text: $tekst, axis: .vertical).lineLimit(2...5)
            } header: { Text("Twoja wiadomość") } footer: { Text("Progress skopiuje ją i otworzy TikToka. Wklejasz i wysyłasz sam.") }
            Section {
                Toggle("Przypominaj codziennie", isOn: Binding { dane.wlaczone("passa") } set: { v in Task { await wlacz(v) } })
                WyborGodziny("Godzina", Binding { dane.godzinaPassy } set: { v in dane.zmienPrzypomnienie("passa") { $0["t"] = Dane.zapisGodziny(v) } })
            } footer: { Text("Po 5 minutach przyjdzie powiadomienie, że czas kończyć.") }
            if dane.sesja != nil { Section { Text("Trwa skupienie. Passa poczeka, aż skończysz.").foregroundStyle(.secondary) } }
        }
        .arkusz("Czas na passę")
        .safeAreaBar(edge: .bottom) {
            GlownyPrzycisk(tekst.isEmpty ? "Otwórz TikToka na 5 minut" : "Skopiuj i otwórz TikToka", akcja: otworz)
                .disabled(dane.sesja != nil).padding(.horizontal, 20).padding(.bottom, 10)
        }
        .onAppear { tekst = dane.przypomnienie("passa")["text"] as? String ?? "" }
        .onDisappear(perform: zapisz)
        .alert("Powiadomienia są wyłączone", isPresented: $brakZgody) {
            Button("Otwórz Ustawienia") { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } }
            Button("Anuluj", role: .cancel) {}
        }
        .alert("Nie udało się otworzyć TikToka", isPresented: $brakTikToka) { Button("OK") {} }
    }

    private func zapisz() {
        guard tekst != dane.przypomnienie("passa")["text"] as? String ?? "" else { return }
        dane.zmienPrzypomnienie("passa") { $0["text"] = tekst }
    }

    private func wlacz(_ v: Bool) async {
        if v {
            await Reminders.ask()
            guard await Reminders.state() == "ok" else { brakZgody = true; return }
        }
        dane.zmienPrzypomnienie("passa") { $0["on"] = v }
    }

    private func otworz() {
        zapisz()
        if !tekst.isEmpty { UIPasteboard.general.string = tekst }
        Pause.allow(minutes: 5)
        openURL(Pause.App.tiktok.url) { ok in
            guard ok else { brakTikToka = true; return }
            dane.zaliczPasse()
            Task { await Reminders.timer(["id": "passa", "sec": 300, "title": "Koniec czasu na passę", "body": "Minęło 5 minut. Zamknij TikToka i wracaj do swoich spraw."]) }
        }
    }
}

import SwiftUI
import UserNotifications

enum Ekran: String { case dzis, skupienie, sen, trening, postepy }

/// Koniec skupienia i przerwy ma się pokazać także wtedy, gdy aplikacja jest otwarta.
final class Powiadomienia: NSObject, UNUserNotificationCenterDelegate {
    static let wspolne = Powiadomienia()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}

@main
struct ProgressApp: App {
    @State private var dane = Dane()

    init() { UNUserNotificationCenter.current().delegate = Powiadomienia.wspolne }

    var body: some Scene {
        WindowGroup {
            Group {
                if dane.gotowe { Glowny() } else { PierwszeView() }
            }
            .environment(dane).tint(.limonka).preferredColorScheme(.dark)
        }
    }
}

struct Glowny: View {
    @Environment(Dane.self) private var dane
    @Environment(\.scenePhase) private var faza
    @AppStorage("przygotowanie-pokazane") private var przygotowane = false
    @State private var ekran = Self.argument("ekran").flatMap(Ekran.init) ?? .dzis
    @State private var sesjaOtwarta = Self.argument("sesja") != nil
    @State private var przygotowanie = false
    @State private var trening = false
    @State private var przerwanie = Przerwanie.wspolne

    /// Argumenty startowe do zrzutów, tylko w wersji testowej.
    static func argument(_ k: String) -> String? {
        #if DEBUG
        UserDefaults.standard.string(forKey: k)
        #else
        nil
        #endif
    }

    var body: some View {
        TabView(selection: $ekran) {
            Tab("Dziś", systemImage: "sun.max", value: Ekran.dzis) { DzisView(zacznij: zacznij, trening: otworzTrening) }
            Tab("Skupienie", systemImage: "timer", value: Ekran.skupienie) { SkupienieView(zacznij: zacznij) }
            Tab("Sen", systemImage: "bed.double", value: Ekran.sen) { SenView() }
            Tab("Trening", systemImage: "dumbbell", value: Ekran.trening) { TreningView(otworz: otworzTrening) }
            Tab("Postępy", systemImage: "chart.bar", value: Ekran.postepy) { PostepyView() }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory(isEnabled: dane.sesja != nil) {
            if let s = dane.sesja { PasekSesji(sesja: s) { sesjaOtwarta = true } }
        }
        .fullScreenCover(isPresented: $sesjaOtwarta) { SesjaView().environment(dane) }
        .fullScreenCover(isPresented: $trening) { TreningWTokuView().environment(dane) }
        .sheet(isPresented: $przygotowanie, onDismiss: { przygotowane = true }) { PrzygotowanieView().environment(dane) }
        .sheet(item: $przerwanie.pauza) { PauzaView(aplikacja: $0) }
        .overlay(alignment: .top) { wiadomosc }
        .onOpenURL { przerwanie.otworz($0) }
        .onChange(of: przerwanie.nauka, initial: true) { _, v in
            guard v, dane.sesja != nil else { return }
            pokazNauke()
        }
        .onChange(of: faza, initial: true) { _, f in if f == .active { wroc() } }
        .onReceive(NotificationCenter.default.publisher(for: Band.changed).receive(on: RunLoop.main)) { _ in dane.pobierzOpaske() }
        .task {
            dane.odswiezPlan(zawsze: true)
            if Self.argument("start") != nil || (!przygotowane && Self.argument("ekran") == nil && !przerwanie.nauka) { przygotowanie = true }
            if Self.argument("trening") != nil { otworzTrening() }
        }
    }

    @ViewBuilder private var wiadomosc: some View {
        if let w = dane.wiadomosc {
            Label(w, systemImage: "rosette").font(.headline).padding(.horizontal, 20).padding(.vertical, 14).glassEffect()
                .transition(.move(edge: .top).combined(with: .opacity))
                .task(id: w) { try? await Task.sleep(for: .seconds(3.5)); withAnimation { dane.wiadomosc = nil } }
                .sensoryFeedback(.success, trigger: w)
        }
    }

    private func wroc() {
        dane.pobierzOpaske()
        // Skupienie, które skończyło się w tle, zapisuje się samo.
        if let s = dane.sesja, s.koniec < Date(), !sesjaOtwarta { dane.zakonczSkupienie() }
        Task { await dane.pobierzKroki() }
    }

    /// Pełny ekran nauki przykrywa wszystko inne, więc najpierw zamyka otwarte arkusze.
    private func pokazNauke() {
        guard !sesjaOtwarta else { return }
        let okno = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        guard let glowny = okno?.rootViewController, glowny.presentedViewController != nil else { sesjaOtwarta = true; return }
        glowny.dismiss(animated: false) { sesjaOtwarta = true }
    }

    private func zacznij(_ minuty: Int, _ co: String) {
        dane.zacznijSkupienie(minuty, co: co)
        sesjaOtwarta = true
    }

    private func otworzTrening() {
        dane.zacznijTrening()
        trening = dane.szkic != nil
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

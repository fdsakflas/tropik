import AppIntents
import Foundation
import Observation

/// Skróty budzą aplikację, gdy ktoś otworzy TikToka. Tu ekrany dowiadują się, że mają się pokazać.
@Observable @MainActor
final class Przerwanie {
    static let wspolne = Przerwanie()
    var nauka = false
    var pauza: Pause.App?
    /// Budzik dzwoni albo zaraz zadzwoni znowu.
    var pobudka = false
    var passa = false

    static let kluczUzycia = "zatrzymanie-kiedy"
    static var trwaNauka: Bool {
        guard let t = Store.read(), let d = (try? JSONSerialization.jsonObject(with: Data(t.utf8))) as? [String: Any],
              let s = Sesja(d["focus"] as? [String: Any] ?? [:]) else { return false }
        return s.koniec > Date()
    }

    /// tropik://pauza?app=tiktok, otwierane przez starszy skrót.
    func otworz(_ url: URL) {
        guard url.scheme == "tropik", url.host == "pauza" else { return }
        if Self.trwaNauka { nauka = true; return }
        let n = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "app" }?.value
        pauza = n.flatMap(Pause.App.init)
    }
}

/// Pauza przed TikTokiem poza nauką. Po odczekaniu wpuszcza na kilka minut, żeby otwarcie TikToka nie wywołało pauzy w kółko.
enum Pause {
    enum App: String, Identifiable {
        case tiktok, youtube
        var id: String { rawValue }
        var nazwa: String { self == .tiktok ? "TikTok" : "YouTube" }
        var url: URL { URL(string: self == .tiktok ? "snssdk1233://" : "youtube://")! }
    }

    private static let key = "wpuszczony-do"
    static func allow(minutes: Int) { UserDefaults.standard.set(Date().addingTimeInterval(Double(minutes) * 60), forKey: key) }
    static var isNeeded: Bool { (UserDefaults.standard.object(forKey: key) as? Date).map { Date() >= $0 } ?? true }
}

/// Jedyna czynność potrzebna w skrócie: w czasie nauki otwiera Progress, a poza nią nic nie robi.
struct ZatrzymajWNauce: AppIntent {
    static let title: LocalizedStringResource = "Zatrzymaj w czasie nauki"
    static let description = IntentDescription("Gdy w Progress trwa skupienie, wraca do Progress. W innym czasie nic nie robi.")
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @MainActor
    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(Date(), forKey: Przerwanie.kluczUzycia)
        guard Przerwanie.trwaNauka else { return .result() }
        try await continueInForeground(alwaysConfirm: false)
        Przerwanie.wspolne.nauka = true
        return .result()
    }
}

struct PauseNeeded: AppIntent {
    static let title: LocalizedStringResource = "Czy zrobić pauzę"
    static let description = IntentDescription("Zwraca Prawdę, jeśli przed otwarciem aplikacji Progress ma pokazać pauzę.")

    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        let nauka = await Przerwanie.trwaNauka
        return .result(value: nauka || Pause.isNeeded)
    }
}

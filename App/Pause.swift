import AppIntents
import Foundation

/// Pauza przed TikTokiem: automatyzacja w Skrótach pyta, czy ją pokazać.
/// Po odczekaniu wpuszcza na kilka minut, żeby otwarcie TikToka nie wywołało pauzy w kółko.
enum Pause {
    enum App: String {
        case tiktok, youtube
        var url: URL { URL(string: self == .tiktok ? "snssdk1233://" : "youtube://")! }
    }

    private static let key = "wpuszczony-do"

    static func allow(minutes: Int) {
        UserDefaults.standard.set(Date().addingTimeInterval(Double(minutes) * 60), forKey: key)
    }

    static var isNeeded: Bool {
        guard let until = UserDefaults.standard.object(forKey: key) as? Date else { return true }
        return Date() >= until
    }
}

struct PauseNeeded: AppIntent {
    static let title: LocalizedStringResource = "Czy zrobić pauzę"
    static let description = IntentDescription("Zwraca Prawdę, jeśli przed otwarciem aplikacji Progress ma pokazać pauzę.")

    func perform() async throws -> some IntentResult & ReturnsValue<Bool> {
        .result(value: Pause.isNeeded)
    }
}

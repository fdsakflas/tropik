import Foundation

/// Wyniki w pliku aplikacji. Raz dziennie zostaje kopia poprzedniego stanu.
enum Store {
    private static var folder: URL { URL.applicationSupportDirectory.appendingPathComponent("Tropik", isDirectory: true) }
    private static var file: URL { folder.appendingPathComponent("dane.json") }
    private static var spare: URL { folder.appendingPathComponent("dane-kopia.json") }

    static func read() -> String? { valid(file) ?? valid(spare) }

    static var exists: Bool { FileManager.default.fileExists(atPath: file.path) }

    #if DEBUG
    /// Pusty start dla testów ekranów.
    static func clear() { try? FileManager.default.removeItem(at: folder) }
    #endif

    static func write(_ json: String) -> Bool {
        guard isValid(json) else { return false }
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            let made = (try? fm.attributesOfItem(atPath: spare.path))?[.modificationDate] as? Date
            if made.map({ !Calendar.current.isDateInToday($0) }) ?? true, let old = valid(file) {
                try Data(old.utf8).write(to: spare, options: .atomic)
            }
            try Data(json.utf8).write(to: file, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private static func valid(_ url: URL) -> String? {
        guard let text = try? String(contentsOf: url, encoding: .utf8), isValid(text) else { return nil }
        return text
    }

    private static func isValid(_ json: String) -> Bool {
        (try? JSONSerialization.jsonObject(with: Data(json.utf8))) is [String: Any]
    }
}

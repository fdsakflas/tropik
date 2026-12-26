import Foundation

@MainActor
enum Status {
    /// Data końca podpisu z profilu, który AltStore dołącza przy instalacji.
    static let expires: Date? = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url),
              let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex) else { return nil }
        let plist = try? PropertyListSerialization.propertyList(from: Data(data[start.lowerBound..<end.upperBound]), format: nil)
        return (plist as? [String: Any])?["ExpirationDate"] as? Date
    }()

    static func current() async -> [String: Any] {
        var out: [String: Any] = ["steps": Steps.state, "notif": await Reminders.state(),
                                  "alarm": Alarms.state, "alarmSet": Alarms.isSet]
        if let expires { out["expires"] = expires.timeIntervalSince1970 * 1000 }
        return out
    }
}

import Foundation

/// Liczenie kroków i nocy z surowych próbek ze Zdrowia.
enum BandMath {
    struct Night: Equatable { let bed, wake: String, hours: Double }

    private static func key(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    private static func back(_ n: Int, _ now: Date) -> String { key(Calendar.current.date(byAdding: .day, value: -n, to: now) ?? now) }
    private static func clock(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    /// „1 234”, „1234,0” i „1,234” to liczby zapisane zależnie od języka telefonu.
    static func number(_ t: String) -> Double? {
        let s = t.filter { !$0.isWhitespace }
        guard let m = s.range(of: #"^\d+(?:[.,]\d+)*"#, options: .regularExpression) else { return nil }
        return Double(s[m].replacingOccurrences(of: #"[.,](?=\d{3}(?:\D|$))"#, with: "", options: .regularExpression).replacingOccurrences(of: ",", with: "."))
    }

    /// Suma próbek w każdym z ostatnich trzech dni.
    static func steps(values: [String], dates: [Double], now: Date) -> [String: Int] {
        guard values.count == dates.count else { return [:] }
        let ok = Set((0..<3).map { back($0, now) })
        var o: [String: Double] = [:]
        for (v, d) in zip(values, dates) {
            let k = key(Date(timeIntervalSince1970: d / 1000))
            if let n = number(v), n > 0, ok.contains(k) { o[k, default: 0] += n }
        }
        return o.filter { $0.value <= 100_000 }.mapValues { Int($0.rounded()) }
    }

    /// Łączy nakładające się odcinki, pomija leżenie i czuwanie i bierze najdłuższą noc kończącą się danego dnia.
    static func sleep(starts: [Double], ends: [Double], kinds: [String], now: Date) -> [String: Night] {
        guard starts.count == ends.count else { return [:] }
        let awake = #"(?i)^[02]$|łóżk|czuw|przebudz|wybudz|obudz|bezsen|in ?bed|awake"#
        let parts = starts.indices.filter {
            let l = ends[$0] - starts[$0], kind = kinds.count == starts.count ? kinds[$0].trimmingCharacters(in: .whitespaces) : ""
            return l > 0 && l <= 16 * 3_600_000 && kind.range(of: awake, options: .regularExpression) == nil
        }.map { (s: starts[$0], e: ends[$0]) }.sorted { $0.s < $1.s }
        var runs: [(s: Double, e: Double, t: Double)] = []
        for p in parts {
            if let c = runs.last, p.s - c.e <= 90 * 60_000 {
                if p.e > c.e { runs[runs.count - 1] = (c.s, p.e, c.t + p.e - max(p.s, c.e)) }
            } else { runs.append((p.s, p.e, p.e - p.s)) }
        }
        let ok = [back(0, now), back(1, now)]
        var o: [String: Night] = [:]
        for r in runs {
            let b = Date(timeIntervalSince1970: r.s / 1000), w = Date(timeIntervalSince1970: r.e / 1000), k = key(w), h = r.t / 3_600_000, cal = Calendar.current
            guard ok.contains(k), (2.5...14).contains(h), cal.component(.hour, from: w) < 16, !(key(b) == k && cal.component(.hour, from: b) >= 9) else { continue }
            if h > o[k]?.hours ?? 0 { o[k] = Night(bed: clock(b), wake: clock(w), hours: (h * 100).rounded() / 100) }
        }
        return o
    }
}

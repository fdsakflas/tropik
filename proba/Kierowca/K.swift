import XCTest
final class K: XCTestCase {
  func testK() throws {
    continueAfterFailure = true
    let fm = FileManager.default
    var app = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    var n = 1; let end = Date().addingTimeInterval(1080)
    while Date() < end {
      guard let s = try? String(contentsOfFile: "/tmp/cmd/\(n).txt", encoding: .utf8) else { usleep(300_000); continue }
      var log = ""
      for line in s.split(separator: "\n").map(String.init) {
        let p = line.split(separator: " ", maxSplits: 1).map(String.init), a = p.count > 1 ? p[1] : ""
        switch p[0] {
        case "end": try? "end".write(toFile: "/tmp/out/\(n).txt", atomically: true, encoding: .utf8); return
        case "launch": app = XCUIApplication(bundleIdentifier: a); app.launch()
        case "activate": app = XCUIApplication(bundleIdentifier: a); app.activate()
        case "app": app = XCUIApplication(bundleIdentifier: a)
        case "url": XCUIDevice.shared.system.open(URL(string: a)!)
        case "home": XCUIDevice.shared.press(.home)
        case "wait": sleep(UInt32(a) ?? 1)
        case "up": app.swipeUp()
        case "down": app.swipeDown()
        case "xy", "hold":
          let q = a.split(separator: " ").compactMap { Double($0) }
          let c = app.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: q[0], dy: q[1]))
          if p[0] == "xy" { c.tap() } else { c.press(forDuration: 1.2) }
        case "type":
          guard app.keyboards.firstMatch.waitForExistence(timeout: 3) else { log += "BRAK klawiatury\n"; continue }
          app.typeText(a.replacingOccurrences(of: "\\n", with: "\n"))
        case "tap":
          let all = app.descendants(matching: .any)
          var e = all.matching(NSPredicate(format: "label == %@", a)).firstMatch
          if !e.waitForExistence(timeout: 3) { e = all.matching(NSPredicate(format: "label CONTAINS[c] %@ OR value CONTAINS[c] %@", a, a)).firstMatch }
          if e.exists { e.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap() } else { log += "BRAK \(a)\n" }
        default: log += "? \(line)\n"
        }
        usleep(500_000)
      }
      func walk(_ e: XCUIElementSnapshot, _ d: Int) {
        let v = (e.value as? String) ?? ""
        if !e.label.isEmpty || !v.isEmpty { log += "\(e.elementType.rawValue) [\(Int(e.frame.midX)),\(Int(e.frame.midY))] \(e.label.prefix(110))\(v.isEmpty ? "" : " = \(v.prefix(90))")\n" }
        e.children.forEach { walk($0, d + 1) }
      }
      if let r = try? app.snapshot() { walk(r, 0) } else { log += "brak drzewa\n" }
      try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "/tmp/out/\(n).png"))
      try? log.write(toFile: "/tmp/out/\(n).txt", atomically: true, encoding: .utf8)
      n += 1
    }
    _ = fm
  }
}

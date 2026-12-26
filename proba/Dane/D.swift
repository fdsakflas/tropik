import SwiftUI
import HealthKit
@main struct D: App {
  @State var t = "start"
  var body: some Scene { WindowGroup { Text(t).task { t = await go() } } }
  func go() async -> String {
    let h = HKHealthStore(), st = HKQuantityType(.stepCount), sl = HKCategoryType(.sleepAnalysis)
    do {
      try await h.requestAuthorization(toShare: [st, sl], read: [st, sl])
      let c = Calendar.current, day = c.startOfDay(for: Date())
      func at(_ d: Int, _ hh: Int, _ m: Int) -> Date { c.date(byAdding: .minute, value: d*1440+hh*60+m, to: day)! }
      var o: [HKSample] = []
      for (d, h0, m, n) in [(-1,8,0,1200.0),(-1,17,0,3400),(0,0,5,1500),(0,0,20,777)] {
        o.append(HKQuantitySample(type: st, quantity: .init(unit: .count(), doubleValue: n), start: at(d,h0,m), end: at(d,h0,m+5))) }
      o.append(HKCategorySample(type: sl, value: HKCategoryValueSleepAnalysis.inBed.rawValue, start: at(-2,22,0), end: at(-1,6,50)))
      o.append(HKCategorySample(type: sl, value: HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue, start: at(-2,22,30), end: at(-1,6,30)))
      try await h.save(o); return "zapisane"
    } catch { return "\(error)" }
  }
}

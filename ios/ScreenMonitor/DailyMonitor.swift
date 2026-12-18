import DeviceActivity
import Foundation

final class DailyMonitor: DeviceActivityMonitor {
  override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
    super.eventDidReachThreshold(event, activity: activity)
    guard let store = UserDefaults(suiteName: "group.dev.glassminute.driftboard"),
          let active = store.string(forKey: "monitor"), activity.rawValue == active,
          let minutes = Int(event.rawValue), (15...1440).contains(minutes), minutes % 15 == 0 else { return }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd"
    let today = formatter.string(from: Date())
    var days = store.dictionary(forKey: active) as? [String:Int] ?? [:]
    days[today] = max(days[today] ?? 0, minutes * 60)
    store.set(Dictionary(uniqueKeysWithValues: days.sorted { $0.key > $1.key }.prefix(91).map { ($0.key,$0.value) }), forKey: active)
  }
}

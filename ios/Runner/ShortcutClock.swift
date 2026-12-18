import Foundation

struct ShortcutClock: Codable {
  var days: [String:Int] = [:]
  var start: Date?
  var active: String?
  var last: Date?
  var lastClosed: Date?

  mutating func record(_ id: String, opened: Bool, now: Date, calendar: Calendar = .current) {
    if let last, now < last { return }
    if !opened && active != id { return }
    if opened && active == id && start.map({ now.timeIntervalSince($0) < 2 }) == true { return }
    defer {
      last = now
      active = opened ? id : nil
      start = opened ? now : nil
    }
    guard let beginning = start, now > beginning, now.timeIntervalSince(beginning) <= 6*3600 else { return }
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.timeZone = calendar.timeZone
    format.dateFormat = "yyyy-MM-dd"
    var cursor = beginning
    while cursor < now, let midnight = calendar.dateInterval(of: .day, for: cursor)?.end, midnight > cursor {
      let end = min(midnight, now)
      let date = format.string(from: cursor)
      days[date] = min(86400, (days[date] ?? 0) + Int(end.timeIntervalSince(cursor)))
      cursor = end
    }
    lastClosed = now
    for key in days.keys.sorted().dropLast(91) { days.removeValue(forKey:key) }
  }
}

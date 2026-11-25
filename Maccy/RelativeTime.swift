import Foundation

nonisolated enum RelativeTime {
  // "now", "5m", "2h", "3d", "2w": short enough for the shortcut column.
  static func compact(from date: Date, now: Date = .now) -> String {
    let seconds = max(0, Int(now.timeIntervalSince(date)))
    switch seconds {
    case ..<60: return "now"
    case ..<3_600: return "\(seconds / 60)m"
    case ..<86_400: return "\(seconds / 3_600)h"
    case ..<604_800: return "\(seconds / 86_400)d"
    default: return "\(seconds / 604_800)w"
    }
  }
}

nonisolated enum ScreenshotName {
  private static let pattern = try? NSRegularExpression(
    pattern: #"^(Screenshot|Screen Recording) (\d{4})-(\d{2})-(\d{2}) at (\d{2})\.(\d{2})\.(\d{2})(?: \(\d+\))?\.\w+$"#
  )

  // "Screenshot 2026-11-25 at 23.16.17.png" -> "Screenshot 23:16:17" today, "Screenshot Nov 24, 09:05" otherwise.
  static func short(_ name: String, now: Date = .now) -> String {
    guard let match = pattern?.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)),
          match.numberOfRanges == 8 else {
      return name
    }

    let parts = (1..<8).compactMap { Range(match.range(at: $0), in: name).map { String(name[$0]) } }
    guard parts.count == 7,
          let date = Calendar.current.date(from: DateComponents(
            year: Int(parts[1]), month: Int(parts[2]), day: Int(parts[3]),
            hour: Int(parts[4]), minute: Int(parts[5]), second: Int(parts[6])
          )) else {
      return name
    }

    if Calendar.current.isDate(date, inSameDayAs: now) {
      return "\(parts[0]) \(parts[4]):\(parts[5]):\(parts[6])"
    }
    return "\(parts[0]) \(dayFormatter.string(from: date)), \(parts[4]):\(parts[5])"
  }

  // Built once: this runs on every row render.
  private static let dayFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "MMM d"
    return formatter
  }()
}

nonisolated enum DayBucket {
  case today
  case yesterday
  case older

  var title: String {
    switch self {
    case .today: "Today"
    case .yesterday: "Yesterday"
    case .older: "Older"
    }
  }

  static func of(_ date: Date, now: Date = .now) -> DayBucket {
    let calendar = Calendar.current
    if calendar.isDate(date, inSameDayAs: now) {
      return .today
    }
    if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
       calendar.isDate(date, inSameDayAs: yesterday) {
      return .yesterday
    }
    return .older
  }
}

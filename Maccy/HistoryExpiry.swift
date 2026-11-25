import Foundation

enum HistoryExpiry {
  static let dayOptions = [0, 1, 7, 30, 90]

  static func expired(_ items: [HistoryItem], now: Date, days: Int) -> [HistoryItem] {
    guard days > 0 else { return [] }

    let cutoff = now.addingTimeInterval(-Double(days) * 86_400)
    return items.filter { $0.pin == nil && $0.lastCopiedAt < cutoff }
  }
}

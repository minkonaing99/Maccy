import AppKit
import Testing
@testable import Maccy

extension SharedStateTests {
  @MainActor
  struct HistoryExpiryTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("Returns unpinned items older than the limit")
    func returnsOldItems() {
      let old = item(daysAgo: 8)
      let fresh = item(daysAgo: 2)
      #expect(HistoryExpiry.expired([old, fresh], now: now, days: 7) == [old])
    }

    @Test("Never returns pinned items")
    func skipsPinned() {
      let pinned = item(daysAgo: 30)
      pinned.pin = "b"
      #expect(HistoryExpiry.expired([pinned], now: now, days: 7).isEmpty)
    }

    @Test("Zero days disables expiry")
    func zeroDisables() {
      #expect(HistoryExpiry.expired([item(daysAgo: 365)], now: now, days: 0).isEmpty)
    }

    private func item(daysAgo: Double) -> HistoryItem {
      let item = HistoryItem()
      item.lastCopiedAt = now.addingTimeInterval(-daysAgo * 86_400)
      return item
    }
  }
}

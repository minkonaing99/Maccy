import Foundation

// The last delete from the popup, kept until the popup closes so Cmd-Z can bring it back.
@MainActor
enum DeletedItems {
  private struct Snapshot {
    let contents: [(type: String, value: Data?)]
    let application: String?
    let firstCopiedAt: Date
    let lastCopiedAt: Date
    let numberOfCopies: Int
    let pin: String?
    let title: String
  }

  private static var last: [Snapshot] = []

  static var canUndo: Bool { !last.isEmpty }

  static func remember(_ items: [HistoryItemDecorator]) {
    // Secrets are deleted for a reason; don't keep a copy to bring back.
    last = items.filter { !($0.item.text.map(SecretDetector.isSecret) ?? false) }.map { decorator in
      let item = decorator.item
      return Snapshot(
        contents: item.contents.map { ($0.type, $0.value) },
        application: item.application,
        firstCopiedAt: item.firstCopiedAt,
        lastCopiedAt: item.lastCopiedAt,
        numberOfCopies: item.numberOfCopies,
        pin: item.pin,
        title: item.title
      )
    }
  }

  static func clear() {
    last = []
  }

  @discardableResult
  static func undo() -> [HistoryItemDecorator] {
    let snapshots = last
    last = []
    return snapshots.map(restore)
  }

  private static func restore(_ snapshot: Snapshot) -> HistoryItemDecorator {
    let item = HistoryItem(contents: snapshot.contents.map { HistoryItemContent(type: $0.type, value: $0.value) })
    Storage.shared.context.insert(item)
    item.application = snapshot.application
    item.firstCopiedAt = snapshot.firstCopiedAt
    item.lastCopiedAt = snapshot.lastCopiedAt
    item.numberOfCopies = snapshot.numberOfCopies
    item.title = snapshot.title
    // The pin key may have gone to another item since; then the item comes back unpinned.
    if let pin = snapshot.pin, History.shared.availablePins.contains(pin) {
      item.pin = pin
    }
    return History.shared.add(item)
  }
}

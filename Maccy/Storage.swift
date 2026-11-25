import AppKit.NSPasteboard
import Foundation
import SQLite3
import SwiftData

@MainActor
class Storage {
  static let shared = Storage()

  var container: ModelContainer
  var context: ModelContext { container.mainContext }
  var size: String {
    guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).allValues.first?.value as? Int64, size > 1 else {
      return ""
    }

    return ByteCountFormatter().string(fromByteCount: size)
  }

  private let url = URL.applicationSupportDirectory.appending(path: "Maccy/Storage.sqlite")

  init() {
    var config = ModelConfiguration(url: url)

    #if DEBUG
    if AppDelegate.isTesting {
      config = ModelConfiguration(isStoredInMemoryOnly: true)
    } else {
      Self.compactIfNeeded(at: url)
    }
    #else
    Self.compactIfNeeded(at: url)
    #endif

    do {
      container = try ModelContainer(for: HistoryItem.self, configurations: config)
    } catch let error {
      fatalError("Cannot load database: \(error.localizedDescription).")
    }
  }

  // Deleted history leaves free pages behind; the file never shrinks on its own.
  @discardableResult
  nonisolated static func compactIfNeeded(at url: URL) -> Bool {
    guard FileManager.default.fileExists(atPath: url.path) else { return false }

    var db: OpaquePointer?
    guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else {
      sqlite3_close(db)
      return false
    }
    defer { sqlite3_close(db) }
    sqlite3_busy_timeout(db, 2_000)

    let pages = pragma(db, "page_count")
    let free = pragma(db, "freelist_count")
    let freeBytes = free * pragma(db, "page_size")
    guard pages > 256, free * 2 > pages, freeBytes > 1_000_000 else { return false }

    guard sqlite3_exec(db, "VACUUM", nil, nil, nil) == SQLITE_OK else {
      NSLog("Maccy: database compaction skipped: %@", String(cString: sqlite3_errmsg(db)))
      return false
    }
    if sqlite3_exec(db, "PRAGMA wal_checkpoint(TRUNCATE)", nil, nil, nil) != SQLITE_OK {
      NSLog("Maccy: WAL checkpoint failed: %@", String(cString: sqlite3_errmsg(db)))
    }
    return true
  }

  nonisolated private static func pragma(_ db: OpaquePointer?, _ name: String) -> Int {
    var statement: OpaquePointer?
    defer { sqlite3_finalize(statement) }
    guard sqlite3_prepare_v2(db, "PRAGMA \(name)", -1, &statement, nil) == SQLITE_OK,
          sqlite3_step(statement) == SQLITE_ROW else {
      return 0
    }
    return Int(sqlite3_column_int64(statement, 0))
  }

  // Items saved before TIFF was dropped keep both formats of the same picture.
  func removeRedundantTIFF() throws -> Int {
    let tiffType = NSPasteboard.PasteboardType.tiff.rawValue
    let pngType = NSPasteboard.PasteboardType.png.rawValue
    let tiffContents = try context.fetch(FetchDescriptor<HistoryItemContent>(
      predicate: #Predicate { $0.type == tiffType }
    ))
    let redundant = tiffContents.filter { content in
      content.item?.contents.contains { $0.type == pngType && $0.value?.isEmpty == false } == true
    }
    guard !redundant.isEmpty else { return 0 }

    for content in redundant {
      content.item?.contents.removeAll { $0 === content }
      context.delete(content)
    }
    context.processPendingChanges()
    try context.save()
    return redundant.count
  }

  // Rows written before external storage keep blobs inline, and re-assigning equal bytes is not a change.
  // Replace each content with a fresh row (same order, one save) so large blobs move out and sizes are recorded.
  // Must run before History loads, while no decorator holds the old rows.
  func externalizeContents() throws -> Int {
    let items = try context.fetch(FetchDescriptor<HistoryItem>())
    var count = 0
    for item in items where !item.contents.isEmpty {
      let old = item.contents
      item.contents = old.map { HistoryItemContent(type: $0.type, value: $0.value.map { Data($0) }) }
      old.forEach(context.delete)
      count += old.count
    }
    guard count > 0 else { return 0 }

    context.processPendingChanges()
    try context.save()
    return count
  }

  // Image-only items kept titles from the removed OCR; clear them so rows show app and time.
  func clearImageTitles() throws -> Int {
    let items = try context.fetch(FetchDescriptor<HistoryItem>())
    let stale = items.filter { !$0.title.isEmpty && $0.hasImageContent && !$0.hasTextContent }
    guard !stale.isEmpty else { return 0 }

    stale.forEach { $0.title = "" }
    try context.save()
    return stale.count
  }

  // Rebuilds text titles after a title setting changes before History is loaded.
  func regenerateTextTitles() throws {
    let items = try context.fetch(FetchDescriptor<HistoryItem>())
    for item in items where item.hasTextContent {
      let title = item.generateTitle()
      if title != item.title {
        item.title = title
      }
    }
    try context.save()
  }

  func cleanupOrphanedContents() throws -> Int {
    let descriptor = FetchDescriptor<HistoryItemContent>(
      predicate: #Predicate { $0.item == nil }
    )
    let count = try context.fetchCount(descriptor)
    guard count > 0 else {
      return 0
    }

    try context.delete(
      model: HistoryItemContent.self,
      where: #Predicate { $0.item == nil }
    )
    context.processPendingChanges()
    try context.save()

    return count
  }

  func removeUnpersistableContents() throws -> Int {
    let contents = try context.fetch(FetchDescriptor<HistoryItemContent>())
    let unwanted = contents.filter {
      !Clipboard.shared.isPersistable(NSPasteboard.PasteboardType($0.type))
    }

    guard !unwanted.isEmpty else {
      return 0
    }

    unwanted.forEach(context.delete)
    context.processPendingChanges()
    try context.save()

    return unwanted.count
  }

  // Titles stored before the sanitization in `HistoryItem.generateTitle()` may
  // contain scalars that hang CoreText on macOS 26. Such an item makes Maccy
  // spin at 100% CPU on every launch without ever drawing its window, so the
  // store has to be healed before the history is first rendered.
  // See https://github.com/p0deje/Maccy/issues/1520.
  func sanitizeTitles() throws -> Int {
    let items = try context.fetch(FetchDescriptor<HistoryItem>())
    var count = 0

    for item in items where item.title.containsScalarsUnsafeForTitleLayout {
      item.title = item.title.removingScalarsUnsafeForTitleLayout()
      count += 1
    }

    guard count > 0 else {
      return 0
    }

    context.processPendingChanges()
    try context.save()

    return count
  }
}

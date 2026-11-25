import Foundation
import SQLite3
import Testing
@testable import Maccy

struct StorageCompactionTests {
  private func makeDatabase(rows: Int, keep: Int) throws -> URL {
    let url = FileManager.default.temporaryDirectory.appending(path: "compact-\(UUID().uuidString).sqlite")
    var db: OpaquePointer?
    try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
    defer { sqlite3_close(db) }
    sqlite3_exec(db, "CREATE TABLE t (v BLOB); BEGIN;", nil, nil, nil)
    for _ in 0..<rows {
      sqlite3_exec(db, "INSERT INTO t VALUES (zeroblob(8192));", nil, nil, nil)
    }
    sqlite3_exec(db, "COMMIT; DELETE FROM t WHERE rowid > \(keep);", nil, nil, nil)
    return url
  }

  private func fileSize(_ url: URL) -> Int {
    ((try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int) ?? 0
  }

  @Test("Mostly empty database is compacted")
  func compacts() throws {
    let url = try makeDatabase(rows: 500, keep: 10)
    let before = fileSize(url)
    #expect(Storage.compactIfNeeded(at: url))
    #expect(fileSize(url) < before / 4)
  }

  @Test("Mostly full database is left alone")
  func leavesFull() throws {
    let url = try makeDatabase(rows: 500, keep: 400)
    #expect(!Storage.compactIfNeeded(at: url))
  }

  @Test("Missing database is a no-op")
  func missing() {
    #expect(!Storage.compactIfNeeded(at: URL(filePath: "/tmp/does-not-exist-\(UUID().uuidString).sqlite")))
  }
}

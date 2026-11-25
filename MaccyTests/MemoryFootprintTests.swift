import AppKit
import SwiftData
import Testing
@testable import Maccy

extension SharedStateTests {
  @MainActor
  struct MemoryFootprintTests {
    @Test("Redundant TIFF next to PNG is removed, TIFF-only items are kept")
    func removesRedundantTiff() throws {
      History.shared.clearAll()
      let tiff = try #require(NSImage(named: "NSInfo")?.tiffRepresentation)
      let both = item([(.png, ImageThumbnailerTests.png(width: 8, height: 8)), (.tiff, tiff)])
      let tiffOnly = item([(.tiff, tiff)])

      #expect(try Storage.shared.removeRedundantTIFF() == 1)
      #expect(both.contents.map(\.type) == [NSPasteboard.PasteboardType.png.rawValue])
      #expect(tiffOnly.contents.map(\.type) == [NSPasteboard.PasteboardType.tiff.rawValue])
    }

    @Test("Content blobs use external storage, so they load only when read")
    func externalStorage() throws {
      let entity = try #require(Schema([HistoryItem.self]).entities.first { $0.name == "HistoryItemContent" })
      let value = try #require(entity.attributes.first { $0.name == "value" })
      #expect(value.options.contains(.externalStorage))
    }

    @Test("Content records its size so dedupe can skip loading blobs")
    func byteCountRecorded() {
      #expect(HistoryItemContent(type: "public.png", value: Data(count: 42)).byteCount == 42)
      #expect(HistoryItemContent(type: "public.png").byteCount == 0)
    }

    @Test("Different sizes never supersede")
    func sizeMismatch() {
      let old = item([(.png, Data(count: 10))])
      let new = item([(.png, Data(count: 11))])
      #expect(!new.supersedes(old))
    }

    @Test("Existing contents are rewritten with sizes")
    func externalizeExisting() throws {
      History.shared.clearAll()
      let stored = item([(.png, Data(count: 300_000))])
      try #require(stored.contents.first).byteCount = 0
      // Other suites leave items in the shared in-memory store.
      #expect(try Storage.shared.externalizeContents() >= 1)
      #expect(stored.contents.map(\.byteCount) == [300_000])
      #expect(stored.contents.first?.value?.count == 300_000)
    }

    @Test("Redundant TIFF is kept when the PNG is empty")
    func keepsTiffWithEmptyPng() throws {
      History.shared.clearAll()
      let tiff = try #require(NSImage(named: "NSInfo")?.tiffRepresentation)
      _ = item([(.png, Data()), (.tiff, tiff)])
      #expect(try Storage.shared.removeRedundantTIFF() == 0)
    }

    @Test("Image checks read content types, not image bytes")
    func hasImageByType() {
      #expect(item([(.png, Data(count: 4))]).hasImageContent)
      #expect(!item([(.png, nil)]).hasImageContent)
      #expect(!item([(.string, Data("x".utf8))]).hasImageContent)
    }

    @Test("Text copied together with an image keeps its text title")
    func textWithImageKeepsTitle() {
      let webCopy = item([(.string, Data("hello web".utf8)), (.png, ImageThumbnailerTests.png(width: 8, height: 8))])
      #expect(webCopy.generateTitle() == "hello web")
    }

    @Test("Images get no OCR title")
    func imagesHaveNoTitle() async throws {
      let image = item([(.png, ImageThumbnailerTests.png(width: 400, height: 200))])
      #expect(image.generateTitle() == "")
      try await Task.sleep(for: .milliseconds(300))
      #expect(image.title == "")
    }


    private func item(_ contents: [(NSPasteboard.PasteboardType, Data?)]) -> HistoryItem {
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = contents.map { HistoryItemContent(type: $0.0.rawValue, value: $0.1) }
      return item
    }
  }
}

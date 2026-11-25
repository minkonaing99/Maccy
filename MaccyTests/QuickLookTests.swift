import AppKit
import Testing
@testable import Maccy

extension SharedStateTests {
  @MainActor
  struct QuickLookTests {
    @Test("Cmd+Y opens Quick Look")
    func shortcut() {
      #expect(KeyChord(.y, [.command]) == .quickLook)
    }

    @Test("Image items are written to a temporary PNG for Quick Look")
    func imageFile() throws {
      let item = HistoryItem(contents: [HistoryItemContent(
        type: NSPasteboard.PasteboardType.png.rawValue,
        value: ImageThumbnailerTests.png(width: 8, height: 8)
      )])
      let url = try #require(QuickLook.previewURL(for: item))
      #expect(url.pathExtension == "png")
      #expect(FileManager.default.fileExists(atPath: url.path))
    }

    @Test("Text items have nothing to preview")
    func textItem() {
      let item = HistoryItem(contents: [HistoryItemContent(
        type: NSPasteboard.PasteboardType.string.rawValue,
        value: Data("hello".utf8)
      )])
      #expect(QuickLook.previewURL(for: item) == nil)
    }
  }
}

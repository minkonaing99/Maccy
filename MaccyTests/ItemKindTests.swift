import AppKit
import Testing
@testable import Maccy

extension SharedStateTests {
  @MainActor
  struct ItemKindTests {
    @Test("Plain text is text")
    func plainText() {
      #expect(ItemKind.of(item([(.string, Data("hello world".utf8))])) == .text)
    }

    @Test("Single web URL is a link")
    func link() {
      #expect(ItemKind.of(item([(.string, Data(" https://maccy.app/docs ".utf8))])) == .link)
    }

    @Test("Text containing a URL is text")
    func textWithURL() {
      #expect(ItemKind.of(item([(.string, Data("see https://maccy.app".utf8))])) == .text)
    }

    @Test("Image is image")
    func image() {
      let tiff = NSImage(named: "StatusBarMenuImage")?.tiffRepresentation
      #expect(ItemKind.of(item([(.tiff, tiff)])) == .image)
    }

    @Test("Image with text is text")
    func imageWithText() {
      let tiff = NSImage(named: "StatusBarMenuImage")?.tiffRepresentation
      #expect(ItemKind.of(item([(.tiff, tiff), (.string, Data("caption".utf8))])) == .text)
    }

    @Test("File URL is file, even with name as text")
    func file() {
      let url = URL(fileURLWithPath: "/tmp/photo.png")
      #expect(ItemKind.of(item([(.fileURL, url.dataRepresentation), (.string, Data("photo.png".utf8))])) == .file)
    }

    private func item(_ contents: [(NSPasteboard.PasteboardType, Data?)]) -> HistoryItem {
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = contents.map { HistoryItemContent(type: $0.0.rawValue, value: $0.1) }
      return item
    }
  }
}

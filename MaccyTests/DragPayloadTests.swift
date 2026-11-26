import AppKit
import Testing
import UniformTypeIdentifiers
@testable import Maccy

extension SharedStateTests {
  @MainActor
  struct DragPayloadTests {
    private func item(_ type: NSPasteboard.PasteboardType, _ value: Data?) -> HistoryItem {
      HistoryItem(contents: [HistoryItemContent(type: type.rawValue, value: value)])
    }

    private func loadURL(_ provider: NSItemProvider) async throws -> URL {
      try await withCheckedThrowingContinuation { continuation in
        _ = provider.loadObject(ofClass: NSURL.self) { object, error in
          if let url = object as? URL {
            continuation.resume(returning: url)
          } else {
            continuation.resume(throwing: error ?? CocoaError(.fileReadUnknown))
          }
        }
      }
    }

    @Test("Text drags as plain text")
    func text() {
      let provider = DragPayload.provider(for: item(.string, Data("hello".utf8)))
      #expect(provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier))
      #expect(!provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier))
    }

    @Test("Link drags as a URL")
    func link() async throws {
      let provider = DragPayload.provider(for: item(.string, Data("https://example.com/x".utf8)))
      #expect(provider.hasItemConformingToTypeIdentifier(UTType.url.identifier))
      #expect(try await loadURL(provider).absoluteString == "https://example.com/x")
    }

    @Test("File drags as its file URL")
    func file() async throws {
      let fileURL = URL(fileURLWithPath: "/tmp/report.pdf")
      let provider = DragPayload.provider(for: item(.fileURL, fileURL.dataRepresentation))
      #expect(provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier))
      #expect(try await loadURL(provider).path == "/tmp/report.pdf")
    }

    @Test("Image drags as a readable PNG file")
    func image() async throws {
      let png = ImageThumbnailerTests.png(width: 8, height: 8)
      let provider = DragPayload.provider(for: item(.png, png))
      #expect(provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier))
      let url = try await loadURL(provider)
      #expect(url.pathExtension == "png")
      #expect(url.deletingLastPathComponent().lastPathComponent == "maccy-drag")
      #expect(try Data(contentsOf: url) == png)
    }
  }
}

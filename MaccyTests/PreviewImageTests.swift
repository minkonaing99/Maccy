import AppKit
import Testing
@testable import Maccy

extension SharedStateTests {
  @MainActor
  struct PreviewImageTests {
    private func imageItem(width: Int, height: Int) -> HistoryItemDecorator {
      HistoryItemDecorator(HistoryItem(contents: [HistoryItemContent(
        type: NSPasteboard.PasteboardType.png.rawValue,
        value: ImageThumbnailerTests.png(width: width, height: height)
      )]))
    }

    @Test("Preview renders away from the main actor")
    func rendersInBackground() async throws {
      let data = ImageThumbnailerTests.png(width: 4000, height: 2000)
      let box = NSSize(width: 400, height: 800)
      let image = await Task.detached {
        await HistoryItemDecorator.renderPreview(data, fitting: box)
      }.value
      let size = try #require(image).size
      #expect(size.width <= 400 && size.height <= 800)
    }

    @Test("Preview fits the preview pane")
    func fitsPane() async throws {
      let item = imageItem(width: 4000, height: 2000)
      let image = try #require(await item.asyncGetPreviewImage())
      #expect(image.size.width <= HistoryItemDecorator.previewImageSize.width)
      #expect(item.previewImage === image)
    }

    @Test("A preview released while rendering is not kept")
    func releasedWhileRendering() async throws {
      let item = imageItem(width: 4000, height: 2000)
      item.ensurePreviewImage()
      item.releasePreviewImage()
      try await Task.sleep(for: .milliseconds(500))
      #expect(item.previewImage == nil)
      #expect(item.previewImageGenerationTask == nil)
    }

    @Test("A caller still waiting gets the image after a release mid-render")
    func waitingCallerSurvivesRelease() async throws {
      let item = imageItem(width: 4000, height: 2000)
      let waiting = Task { await item.asyncGetPreviewImage() }
      await Task.yield()
      item.releasePreviewImage()
      #expect(await waiting.value != nil)
    }

    @Test("Dimensions and file size come from the image")
    func info() {
      let item = imageItem(width: 300, height: 200)
      #expect(item.pixelSize == CGSize(width: 300, height: 200))
      #expect(item.imageSize != nil)
    }
  }
}

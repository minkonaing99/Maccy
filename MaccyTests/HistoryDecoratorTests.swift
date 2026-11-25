import AppKit
import Testing
import Defaults
@testable import Maccy

extension SharedStateTests {
  @MainActor
  final class HistoryItemDecoratorTests {
    let savedHighlightMatch = Defaults[.highlightMatch]
    let savedImageMaxHeight = Defaults[.imageMaxHeight]

    var firstCopiedAt: Date! {
      let formatter = DateFormatter()
      formatter.dateFormat = "yyyy/MM/dd HH:mm:ss"
      return formatter.date(from: "2020/07/10 12:31:34")
    }

    var lastCopiedAt: Date! {
      let formatter = DateFormatter()
      formatter.dateFormat = "yyyy/MM/dd HH:mm:ss"
      return formatter.date(from: "2020/07/10 12:41:34")
    }

    init() {
      Defaults[.highlightMatch] = .bold
      Defaults[.imageMaxHeight] = 40
    }

    deinit {
      Defaults[.imageMaxHeight] = savedImageMaxHeight
      Defaults[.highlightMatch] = savedHighlightMatch
    }

    @Test("String")
    func string() {
      let title = "foo"
      let itemDecorator = historyItemDecorator(title)
      #expect(itemDecorator.title == title)
      #expect(itemDecorator.previewImage == nil)
      #expect(itemDecorator.thumbnailImage == nil)
    }

    @Test("RTF")
    func rtf() {
      let rtf = NSAttributedString(string: "foo").rtf(
        from: NSRange(0...2),
        documentAttributes: [:]
      )
      let itemDecorator = historyItemDecorator(rtf, .rtf)
      #expect(itemDecorator.title == "foo")
      #expect(itemDecorator.previewImage == nil)
      #expect(itemDecorator.thumbnailImage == nil)
    }

    @Test("HTML")
    func html() {
      let html = "<a href='#'>foo</a>".data(using: .utf8)
      let itemDecorator = historyItemDecorator(html, .html)
      #expect(itemDecorator.title == "foo")
      #expect(itemDecorator.previewImage == nil)
      #expect(itemDecorator.thumbnailImage == nil)
    }

    @Test("Image")
    func image() throws {
      let image = try #require(NSImage(named: "StatusBarMenuImage"))
      let itemDecorator = historyItemDecorator(image)
      itemDecorator.sizeImages()
      #expect(itemDecorator.title == "")
      #expect(try #require(itemDecorator.previewImage).size == image.size)
      #expect(try #require(itemDecorator.thumbnailImage).size == image.size)
    }

    // We also need to add test for image with width bigger than max width.
    @Test("Image taller than the thumbnail box is scaled to the box height")
    func imageWithHeightBiggerThanMaxHeight() throws {
      let image = try #require(NSImage(named: "NSApplicationIcon"))
      let itemDecorator = historyItemDecorator(image)
      itemDecorator.sizeImages()
      let side = HistoryItemDecorator.thumbnailImageSize.height
      #expect(try #require(itemDecorator.thumbnailImage).size == NSSize(width: side, height: side))
    }

    @Test("File", arguments: ["/tmp/foo.bar", "/tmp/产品培训/产品培训.txt"])
    func file(path: String) {
      let url = URL(fileURLWithPath: path)
      let itemDecorator = historyItemDecorator(url)
      #expect(itemDecorator.title == "file://\(path)")
      #expect(itemDecorator.previewImage == nil)
      #expect(itemDecorator.thumbnailImage == nil)
    }

    @Test("Item without data")
    func itemWithoutData() {
      let itemDecorator = historyItemDecorator(nil)
      #expect(itemDecorator.title == "")
      #expect(itemDecorator.previewImage == nil)
      #expect(itemDecorator.thumbnailImage == nil)
    }

    @Test("Thumbnail does not keep the full image")
    func thumbnailIsSmall() throws {
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = [HistoryItemContent(
        type: NSPasteboard.PasteboardType.png.rawValue,
        value: ImageThumbnailerTests.png(width: 3000, height: 2000)
      )]
      let itemDecorator = HistoryItemDecorator(item)
      itemDecorator.sizeImages()
      let thumbnail = try #require(itemDecorator.thumbnailImage)
      let pixels = try #require(thumbnail.cgImage(forProposedRect: nil, context: nil, hints: nil))
      #expect(pixels.width <= 2 * 340)
      #expect(itemDecorator.pixelSize == CGSize(width: 3000, height: 2000))
    }

    @Test("Preview image is sized to the preview pane, not the screen")
    func previewFitsPane() throws {
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = [HistoryItemContent(
        type: NSPasteboard.PasteboardType.png.rawValue,
        value: ImageThumbnailerTests.png(width: 5120, height: 2880)
      )]
      let itemDecorator = HistoryItemDecorator(item)
      itemDecorator.sizeImages()
      let preview = try #require(itemDecorator.previewImage)
      let pixels = try #require(preview.cgImage(forProposedRect: nil, context: nil, hints: nil))
      #expect(preview.size.width <= Defaults[.previewWidth])
      #expect(CGFloat(pixels.width) <= 2 * Defaults[.previewWidth])
    }

    @Test("Preview image can be released")
    func releasePreview() throws {
      let itemDecorator = historyItemDecorator(try #require(NSImage(named: "StatusBarMenuImage")))
      itemDecorator.sizeImages()
      #expect(itemDecorator.previewImage != nil)
      itemDecorator.releasePreviewImage()
      #expect(itemDecorator.previewImage == nil)
      #expect(itemDecorator.thumbnailImage != nil)
    }

    @Test("File name and folder")
    func fileNameAndFolder() {
      let itemDecorator = historyItemDecorator(URL(fileURLWithPath: "/Users/someone/Docs/to_read.pdf"))
      #expect(itemDecorator.fileName == "to_read.pdf")
      #expect(itemDecorator.fileFolder == "~/Docs")
    }

    @Test("iCloud Drive folder is shortened")
    func iCloudFolder() {
      let path = "/Users/someone/Library/Mobile Documents/com~apple~CloudDocs/uni/to_read.pdf"
      let itemDecorator = historyItemDecorator(URL(fileURLWithPath: path))
      #expect(itemDecorator.fileFolder == "iCloud Drive/uni")
    }

    @Test("Several files show first name and count")
    func severalFiles() {
      let urls = ["/tmp/a.pdf", "/tmp/b.pdf", "/tmp/c.pdf"].map { URL(fileURLWithPath: $0) }
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = urls.map {
        HistoryItemContent(type: NSPasteboard.PasteboardType.fileURL.rawValue, value: $0.dataRepresentation)
      }
      let itemDecorator = HistoryItemDecorator(item)
      #expect(itemDecorator.fileName == "a.pdf +2")
      #expect(itemDecorator.fileFolder == "/tmp")
    }

    @Test("Text has no file name")
    func textHasNoFileName() {
      let itemDecorator = historyItemDecorator("foo")
      #expect(itemDecorator.fileName == nil)
      #expect(itemDecorator.fileFolder == nil)
    }

    @Test("Image label uses first line of recognized text")
    func imageLabelFromText() throws {
      let itemDecorator = historyItemDecorator(try #require(NSImage(named: "StatusBarMenuImage")))
      itemDecorator.sizeImages()
      itemDecorator.title = "  Hello there\nsecond line"
      #expect(itemDecorator.imageLabel == "Hello there")
    }

    @Test("Image label falls back to app and time")
    func imageLabelFallback() throws {
      let itemDecorator = historyItemDecorator(try #require(NSImage(named: "StatusBarMenuImage")))
      itemDecorator.sizeImages()
      itemDecorator.title = ""
      #expect(itemDecorator.imageLabel == "Finder - 12:41")
    }

    @Test("Text has no image label")
    func textHasNoImageLabel() {
      #expect(historyItemDecorator("foo").imageLabel == nil)
    }

    @Test("Unpinned by default")
    func unpinnedByDefault() {
      let itemDecorator = historyItemDecorator("foo")
      #expect(itemDecorator.item.pin == nil)
      #expect(!itemDecorator.isPinned)
    }

    @Test("Deallocates when no longer referenced")
    func deallocatesWhenNoLongerReferenced() {
      weak var weakDecorator: HistoryItemDecorator?

      autoreleasepool {
        let itemDecorator = historyItemDecorator("foo")
        weakDecorator = itemDecorator
        #expect(weakDecorator != nil)
      }

      #expect(weakDecorator == nil)
    }

    @Test("Highlight")
    func highlight() throws {
      let itemDecorator = historyItemDecorator("foo bar baz")
      itemDecorator.highlight("random", [
        range(from: 1, to: 2, in: itemDecorator),
        range(from: 8, to: 10, in: itemDecorator)
      ])
      var expectedTitle = AttributedString("foo bar baz")
      expectedTitle[try #require(expectedTitle.range(of: "oo"))].font = .bold(.body)()
      expectedTitle[try #require(expectedTitle.range(of: "baz"))].font = .bold(.body)()
      #expect(itemDecorator.attributedTitle == expectedTitle)
      itemDecorator.highlight("", [])
      #expect(itemDecorator.attributedTitle == nil)
    }

    private func historyItemDecorator(
      _ value: String?,
      application: String? = "com.apple.finder"
    ) -> HistoryItemDecorator {
      let contents = [
        HistoryItemContent(
          type: NSPasteboard.PasteboardType.string.rawValue,
          value: value?.data(using: .utf8)
        )
      ]
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = contents
      item.title = item.generateTitle()
      item.application = application
      item.firstCopiedAt = firstCopiedAt
      item.lastCopiedAt = lastCopiedAt

      return HistoryItemDecorator(item)
    }

    private func historyItemDecorator(
      _ value: Data?,
      _ type: NSPasteboard.PasteboardType
    ) -> HistoryItemDecorator {
      let contents = [
        HistoryItemContent(
          type: type.rawValue,
          value: value
        )
      ]
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = contents
      item.title = item.generateTitle()
      item.application = "com.apple.finder"
      item.firstCopiedAt = firstCopiedAt
      item.lastCopiedAt = lastCopiedAt
      item.numberOfCopies = 2

      return HistoryItemDecorator(item)
    }

    private func historyItemDecorator(_ value: NSImage) -> HistoryItemDecorator {
      let contents = [
        HistoryItemContent(
          type: NSPasteboard.PasteboardType.tiff.rawValue,
          value: value.tiffRepresentation
        )
      ]
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = contents
      item.title = item.generateTitle()
      item.application = "com.apple.finder"
      item.firstCopiedAt = firstCopiedAt
      item.lastCopiedAt = lastCopiedAt
      item.numberOfCopies = 2

      return HistoryItemDecorator(item)
    }

    private func historyItemDecorator(_ value: URL) -> HistoryItemDecorator {
      let contents = [
        HistoryItemContent(
          type: NSPasteboard.PasteboardType.fileURL.rawValue,
          value: value.dataRepresentation
        ),
        HistoryItemContent(
          type: NSPasteboard.PasteboardType.string.rawValue,
          value: value.lastPathComponent.data(using: .utf8)
        )
      ]
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = contents
      item.title = item.generateTitle()
      item.application = "com.apple.finder"
      item.firstCopiedAt = firstCopiedAt
      item.lastCopiedAt = lastCopiedAt
      item.numberOfCopies = 2

      return HistoryItemDecorator(item)
    }

    // swiftlint:disable:next identifier_name
    private func range(from: Int, to: Int, in item: HistoryItemDecorator) -> Range<String.Index> {
      let startIndex = item.title.startIndex
      let lowerBound = item.title.index(startIndex, offsetBy: from)
      let upperBound = item.title.index(startIndex, offsetBy: to + 1)

      return lowerBound..<upperBound
    }
  }
}

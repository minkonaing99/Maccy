import AppKit
import Defaults
import Testing
@testable import Maccy

extension SharedStateTests {
  @MainActor
  struct UIPolishTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    nonisolated static let timeCases: [(Double, String)] = [
      (10, "now"), (300, "5m"), (7_200, "2h"), (259_200, "3d"), (1_296_000, "2w")
    ]

    @Test("Compact relative time", arguments: timeCases)
    func relativeTime(secondsAgo: Double, expected: String) {
      #expect(RelativeTime.compact(from: now.addingTimeInterval(-secondsAgo), now: now) == expected)
    }

    @Test("Screenshot names are shortened")
    func screenshotNames() throws {
      let today = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 23)))
      #expect(ScreenshotName.short("Screenshot 2026-11-25 at 23.16.17.png", now: today) == "Screenshot 23:16:17")
      #expect(ScreenshotName.short("Screenshot 2026-11-24 at 09.05.00.png", now: today) == "Screenshot Nov 24, 09:05")
      #expect(ScreenshotName.short("Screen Recording 2026-11-25 at 23.16.17.mov", now: today) == "Screen Recording 23:16:17")
      #expect(ScreenshotName.short("to_read.pdf", now: today) == "to_read.pdf")
    }

    @Test("Thumbnails fit one fixed box so titles line up")
    func fixedThumbnailBox() throws {
      let wide = try #require(ImageThumbnailer.thumbnail(
        of: ImageThumbnailerTests.png(width: 3000, height: 1000), fitting: HistoryItemDecorator.thumbnailImageSize
      ))
      let tall = try #require(ImageThumbnailer.thumbnail(
        of: ImageThumbnailerTests.png(width: 1000, height: 3000), fitting: HistoryItemDecorator.thumbnailImageSize
      ))
      #expect(wide.size.width <= HistoryItemDecorator.thumbnailImageSize.width)
      #expect(tall.size.height <= HistoryItemDecorator.thumbnailImageSize.height)
      #expect(HistoryItemDecorator.thumbnailImageSize.height <= Popup.itemHeight)
    }

    @Test("Left and right arrows switch filter tabs when search is empty")
    func arrowsSwitchTabs() {
      defer {
        History.shared.searchQuery = ""
        History.shared.kindFilter = nil
      }
      History.shared.searchQuery = ""
      #expect(KeyChord(.rightArrow, []) == .nextFilter)
      #expect(KeyChord(.leftArrow, []) == .previousFilter)
      History.shared.searchQuery = "a"
      #expect(KeyChord(.rightArrow, []) != .nextFilter)

      History.shared.kindFilter = nil
      History.shared.cycleKindFilter(by: 1)
      #expect(History.shared.kindFilter == .text)
      History.shared.kindFilter = .snippet
      History.shared.cycleKindFilter(by: 1)
      #expect(History.shared.kindFilter == nil)
      History.shared.cycleKindFilter(by: -1)
      #expect(History.shared.kindFilter == .snippet)
    }

    @Test("No Images tab; image copies stay under All")
    func noImagesTab() {
      #expect(!ItemKind.tabs.contains(.image))
      #expect(ItemKind.tabs == [.text, .file, .link, .snippet])
    }

    @Test("Day buckets")
    func dayBuckets() {
      let calendar = Calendar.current
      let startOfToday = calendar.startOfDay(for: now)
      #expect(DayBucket.of(startOfToday.addingTimeInterval(60), now: now) == .today)
      #expect(DayBucket.of(startOfToday.addingTimeInterval(-60), now: now) == .yesterday)
      #expect(DayBucket.of(startOfToday.addingTimeInterval(-3 * 86_400), now: now) == .older)
      #expect(DayBucket.today.title == "Today")
    }

    @Test("Space toggles preview only when search is empty")
    func spaceTogglesPreview() {
      defer { History.shared.searchQuery = "" }
      History.shared.searchQuery = ""
      #expect(KeyChord(.space, []) == .togglePreview)
      History.shared.searchQuery = "a"
      #expect(KeyChord(.space, []) != .togglePreview)
    }

    @Test("Stale OCR titles on image-only items are cleared, text titles kept")
    func clearsImageTitles() throws {
      History.shared.clearAll()
      let png = ImageThumbnailerTests.png(width: 8, height: 8)
      let screenshot = item([(.png, png)], title: "Thomas 41")
      let webCopy = item([(.string, Data("hello".utf8)), (.png, png)], title: "hello")

      #expect(screenshot.generateTitle() == "")
      #expect(try Storage.shared.clearImageTitles() == 1)
      #expect(screenshot.title == "")
      #expect(webCopy.title == "hello")
    }

    @Test("Kind counts")
    func kindCounts() {
      let saved = Defaults[.snippets]
      defer { Defaults[.snippets] = saved }
      History.shared.clearAll()
      Defaults[.snippets] = [Snippet(name: "a", text: "1")]
      History.shared.add(item([(.string, Data("hello".utf8))], title: "hello"))
      History.shared.add(item([(.string, Data("https://maccy.app".utf8))], title: "https://maccy.app"))
      let counts = History.shared.kindCounts
      #expect(counts[.text] == 1)
      #expect(counts[.link] == 1)
      #expect(counts[.image] == nil)
      #expect(counts[.snippet] == 1)
    }

    private func item(_ contents: [(NSPasteboard.PasteboardType, Data?)], title: String) -> HistoryItem {
      let item = HistoryItem()
      Storage.shared.context.insert(item)
      item.contents = contents.map { HistoryItemContent(type: $0.0.rawValue, value: $0.1) }
      item.title = title
      return item
    }
  }
}

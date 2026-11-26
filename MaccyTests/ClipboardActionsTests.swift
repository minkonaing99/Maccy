import AppKit
import Defaults
import Testing
@testable import Maccy

extension SharedStateTests {
  @MainActor
  final class ClipboardActionsTests {
    let pasteboard = NSPasteboard.general
    let savedSnippets = Defaults[.snippets]

    init() {
      Defaults[.snippets] = []
    }

    deinit {
      Defaults[.snippets] = savedSnippets
    }

    private func setClipboard(_ text: String) {
      pasteboard.clearContents()
      pasteboard.setString(text, forType: .string)
    }

    // MARK: Plain-text paste

    @Test("Plain paste leaves only plain text on the clipboard")
    func plainPaste() throws {
      let rich = NSAttributedString(string: "bold", attributes: [.font: NSFont.boldSystemFont(ofSize: 12)])
      pasteboard.clearContents()
      pasteboard.writeObjects([rich])
      #expect(pasteboard.data(forType: .rtf) != nil)

      #expect(PlainPaste.makeClipboardPlain())
      #expect(pasteboard.string(forType: .string) == "bold")
      #expect(pasteboard.data(forType: .rtf) == nil)
      #expect(Clipboard.shared.changeCount == pasteboard.changeCount)
    }

    @Test("Plain paste ignores a clipboard with no text")
    func plainPasteImage() {
      pasteboard.clearContents()
      pasteboard.setData(ImageThumbnailerTests.png(width: 4, height: 4), forType: .png)
      #expect(!PlainPaste.makeClipboardPlain())
      #expect(pasteboard.data(forType: .png) != nil)
    }

    @Test("Plain paste keeps a password-manager copy concealed")
    func plainPasteConcealed() {
      pasteboard.clearContents()
      pasteboard.setString("s3cret", forType: .string)
      pasteboard.setString("", forType: .concealed)
      #expect(!PlainPaste.makeClipboardPlain())
      #expect(pasteboard.types?.contains(.concealed) == true)
    }

    @Test("Ignore regex rules also apply to the hotkeys")
    func hotkeysHonorIgnoreRules() {
      let saved = Defaults[.ignoreRegexp]
      defer { Defaults[.ignoreRegexp] = saved }
      Defaults[.ignoreRegexp] = ["^vault:"]
      setClipboard("vault: account 42")
      #expect(!QuickSnippet.saveClipboard())
      #expect(!PlainPaste.makeClipboardPlain())
      #expect(Defaults[.snippets].isEmpty)
    }

    // MARK: Save clipboard as snippet

    @Test("Saves the clipboard with its first line as the name")
    func saveSnippet() throws {
      setClipboard("\n  Dear team,  \nThanks for the update and the long notes")
      #expect(QuickSnippet.saveClipboard())
      let snippet = try #require(Defaults[.snippets].first)
      #expect(snippet.name == "Dear team,")
      #expect(snippet.text == "\n  Dear team,  \nThanks for the update and the long notes")
    }

    @Test("Long first lines are cut to 30 characters")
    func saveSnippetLongName() throws {
      setClipboard(String(repeating: "a", count: 50))
      #expect(QuickSnippet.saveClipboard())
      #expect(try #require(Defaults[.snippets].first).name.count == 30)
    }

    @Test(
      "Skips empty clipboards and secrets",
      arguments: ["", "   \n ", SecretDetectorTests.secrets[1]]
    )
    func saveSnippetSkips(_ text: String) {
      setClipboard(text)
      #expect(!QuickSnippet.saveClipboard())
      #expect(Defaults[.snippets].isEmpty)
    }

    @Test("Skips password-manager copies and files")
    func saveSnippetSkipsConcealed() {
      for type in [NSPasteboard.PasteboardType.concealed, .fileURL] {
        pasteboard.clearContents()
        pasteboard.setString("hunter2-not-a-snippet", forType: .string)
        pasteboard.setString("", forType: type)
        #expect(!QuickSnippet.saveClipboard())
      }
      #expect(Defaults[.snippets].isEmpty)
    }

    @Test("Skips text that is already a snippet")
    func saveSnippetDuplicate() {
      setClipboard("6512345")
      #expect(QuickSnippet.saveClipboard())
      #expect(!QuickSnippet.saveClipboard())
      #expect(Defaults[.snippets].count == 1)
    }

    // MARK: Join

    private func decorator(_ contents: [HistoryItemContent]) -> HistoryItemDecorator {
      HistoryItemDecorator(HistoryItem(contents: contents))
    }

    private func text(_ value: String) -> HistoryItemDecorator {
      decorator([HistoryItemContent(type: NSPasteboard.PasteboardType.string.rawValue, value: Data(value.utf8))])
    }

    @Test("Joins in list order, one per line, skipping rows without text")
    func join() {
      let first = text("first")
      let image = decorator([HistoryItemContent(
        type: NSPasteboard.PasteboardType.png.rawValue, value: ImageThumbnailerTests.png(width: 4, height: 4)
      )])
      let second = text("second")
      let list = [first, image, second]
      #expect(JoinedPaste.join([second, image, first], order: list) == "first\nsecond")
    }

    @Test("Nothing to join without text rows")
    func joinEmpty() {
      #expect(JoinedPaste.join([], order: []) == nil)
    }

    @Test("Joined text lands on the clipboard")
    func joinCopies() {
      let list = [text("a"), text("b")]
      JoinedPaste.copy(list, order: list)
      Clipboard.shared.changeCount = pasteboard.changeCount
      #expect(pasteboard.string(forType: .string) == "a\nb")
    }
  }
}

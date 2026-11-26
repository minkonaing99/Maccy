import AppKit
import Defaults
import Sauce
import Testing
@testable import Maccy

extension SharedStateTests {
  @MainActor
  final class DeletedItemsTests {
    let history = History.shared
    let savedSize = Defaults[.size]

    init() {
      history.clearAll()
      DeletedItems.clear()
      Defaults[.size] = 10
    }

    deinit {
      Defaults[.size] = savedSize
    }

    private func add(_ text: String, app: String? = nil) -> HistoryItemDecorator {
      let item = HistoryItem(contents: [HistoryItemContent(
        type: NSPasteboard.PasteboardType.string.rawValue, value: Data(text.utf8)
      )])
      Storage.shared.context.insert(item)
      item.application = app
      item.title = item.generateTitle()
      return history.add(item)
    }

    private var texts: [String?] { history.items.toArray().map(\.item.text) }

    private func delete(_ items: [HistoryItemDecorator]) {
      DeletedItems.remember(items)
      items.forEach(history.delete)
    }

    @Test("Undo brings back text, app and copy count")
    func restoresFields() throws {
      let item = add("hello", app: "com.apple.Safari")
      item.item.numberOfCopies = 3
      delete([item])
      #expect(texts.isEmpty)
      #expect(DeletedItems.canUndo)

      let restored = try #require(DeletedItems.undo().first)
      #expect(restored.item.text == "hello")
      #expect(restored.item.application == "com.apple.Safari")
      #expect(restored.item.numberOfCopies == 3)
      #expect(texts == ["hello"])
    }

    @Test("A second undo does nothing")
    func secondUndo() {
      delete([add("once")])
      DeletedItems.undo()
      #expect(!DeletedItems.canUndo)
      #expect(DeletedItems.undo().isEmpty)
      #expect(texts == ["once"])
    }

    @Test("Deleting several rows brings them all back")
    func restoresBatch() {
      let first = add("one")
      let second = add("two")
      delete([first, second])
      #expect(DeletedItems.undo().count == 2)
      #expect(Set(texts.compactMap { $0 }) == ["one", "two"])
    }

    @Test("Only the last delete is kept")
    func lastDeleteOnly() {
      delete([add("old")])
      delete([add("new")])
      DeletedItems.undo()
      #expect(texts == ["new"])
    }

    @Test("Closing clears the undo")
    func clear() {
      delete([add("gone")])
      DeletedItems.clear()
      #expect(!DeletedItems.canUndo)
    }

    @Test("Pin comes back when its key is free, otherwise unpinned")
    func pins() throws {
      let pinned = add("pinned")
      history.togglePin(pinned)
      let pin = try #require(pinned.item.pin)
      delete([pinned])
      #expect(try #require(DeletedItems.undo().first).item.pin == pin)

      let again = try #require(history.items.toArray().first { $0.item.text == "pinned" })
      delete([again])
      let other = add("other")
      history.togglePin(other)
      other.item.pin = pin
      #expect(try #require(DeletedItems.undo().first).item.pin == nil)
    }

    @Test("Deleting from the popup can be undone")
    func deleteSelectionRemembers() {
      let item = add("from popup")
      AppState.shared.navigator.select(item: item)
      AppState.shared.deleteSelection()
      #expect(texts.isEmpty)
      #expect(DeletedItems.undo().count == 1)
    }

    @Test("Deleting in the Snippets tab offers no undo")
    func snippetTabDelete() {
      let saved = Defaults[.snippets]
      defer {
        history.kindFilter = nil
        Defaults[.snippets] = saved
      }
      Defaults[.snippets] = [Snippet(name: "s", text: "snip")]
      history.kindFilter = .snippet
      AppState.shared.navigator.select(item: history.unpinnedItems.first)
      AppState.shared.deleteSelection()
      #expect(!DeletedItems.canUndo)
    }

    @Test("Cmd-Z means undo delete only while there is one")
    func keyChord() {
      #expect(KeyChord(.z, [.command]) == .ignored)
      delete([add("x")])
      #expect(KeyChord(.z, [.command]) == .undoDelete)
    }
  }
}

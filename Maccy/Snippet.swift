import AppKit
import Defaults
import KeyboardShortcuts

nonisolated struct Snippet: Codable, Defaults.Serializable, Identifiable, Equatable {
  var id = UUID()
  var name: String
  var text: String

  // Never inserted into storage; the marker keeps the copy out of history.
  @MainActor
  var historyItem: HistoryItem {
    let item = HistoryItem(contents: [
      HistoryItemContent(type: NSPasteboard.PasteboardType.string.rawValue, value: Data(text.utf8)),
      HistoryItemContent(type: NSPasteboard.PasteboardType.fromSnippet.rawValue, value: Data())
    ])
    item.title = name.isEmpty ? text : "\(name) - \(text)"
    return item
  }
}

@MainActor
enum Snippets {
  static func add(name: String, text: String) {
    Defaults[.snippets].append(Snippet(name: name, text: text))
  }

  static func update(_ snippet: Snippet) {
    Defaults[.snippets] = Defaults[.snippets].map { $0.id == snippet.id ? snippet : $0 }
  }

  static func remove(id: Snippet.ID) {
    KeyboardShortcuts.reset(SnippetHotkeys.name(for: id))
    Defaults[.snippets].removeAll { $0.id == id }
  }

  static func move(from source: IndexSet, to destination: Int) {
    Defaults[.snippets].move(fromOffsets: source, toOffset: destination)
  }
}

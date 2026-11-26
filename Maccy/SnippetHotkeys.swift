import Defaults
import KeyboardShortcuts

// One global shortcut per snippet, stored by KeyboardShortcuts under "snippet-<uuid>".
@MainActor
enum SnippetHotkeys {
  private static var registered: Set<Snippet.ID> = []

  static func name(for id: Snippet.ID) -> KeyboardShortcuts.Name {
    KeyboardShortcuts.Name("snippet-\(id.uuidString)")
  }

  static func start() {
    sync()
    Task {
      for await _ in Defaults.updates(.snippets, initial: false) {
        sync()
      }
    }
  }

  // Registers handlers for new snippets and drops handlers of deleted ones.
  static func sync() {
    let ids = Set(Defaults[.snippets].map(\.id))
    for id in registered.subtracting(ids) {
      KeyboardShortcuts.removeHandler(for: name(for: id))
      KeyboardShortcuts.reset(name(for: id))
    }
    for id in ids.subtracting(registered) {
      KeyboardShortcuts.onKeyUp(for: name(for: id)) { perform(id) }
    }
    registered = ids
  }

  static func copy(_ snippet: Snippet) {
    Clipboard.shared.copy(snippet.historyItem)
  }

  private static func perform(_ id: Snippet.ID) {
    guard let snippet = Defaults[.snippets].first(where: { $0.id == id }) else { return }
    copy(snippet)
    Clipboard.shared.paste()
  }
}

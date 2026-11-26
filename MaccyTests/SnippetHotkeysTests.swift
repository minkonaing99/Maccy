import AppKit
import Defaults
import KeyboardShortcuts
import Testing
@testable import Maccy

extension SharedStateTests {
  @MainActor
  final class SnippetHotkeysTests {
    let saved = Defaults[.snippets]

    init() {
      Defaults[.snippets] = []
    }

    deinit {
      Defaults[.snippets] = saved
    }

    @Test("Shortcut name is stable per snippet")
    func stableName() {
      let snippet = Snippet(name: "a", text: "1")
      #expect(SnippetHotkeys.name(for: snippet.id) == SnippetHotkeys.name(for: snippet.id))
      #expect(SnippetHotkeys.name(for: snippet.id).rawValue == "snippet-\(snippet.id.uuidString)")
      #expect(SnippetHotkeys.name(for: snippet.id) != SnippetHotkeys.name(for: UUID()))
    }

    @Test("Copy puts the expanded snippet on the clipboard")
    func copyExpands() {
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString("prev", forType: .string)
      SnippetHotkeys.copy(Snippet(name: "s", text: "got {clipboard}"))
      Clipboard.shared.changeCount = NSPasteboard.general.changeCount
      #expect(NSPasteboard.general.string(forType: .string) == "got prev")
      #expect(NSPasteboard.general.types?.contains(.fromSnippet) == true)
    }

    @Test("Deleting a snippet clears its shortcut")
    func deleteClearsShortcut() throws {
      Snippets.add(name: "s", text: "1")
      let snippet = try #require(Defaults[.snippets].first)
      let name = SnippetHotkeys.name(for: snippet.id)
      KeyboardShortcuts.setShortcut(.init(.one, modifiers: [.control, .option]), for: name)
      #expect(KeyboardShortcuts.getShortcut(for: name) != nil)

      Snippets.remove(id: snippet.id)
      #expect(KeyboardShortcuts.getShortcut(for: name) == nil)
    }
  }
}

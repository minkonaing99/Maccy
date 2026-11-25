import AppKit
import Testing
import Defaults
@testable import Maccy

extension SharedStateTests {
  @MainActor
  final class SnippetsTests {
    let saved = Defaults[.snippets]

    init() {
      Defaults[.snippets] = []
    }

    deinit {
      Defaults[.snippets] = saved
    }

    @Test("Add, update, remove")
    func crud() throws {
      Snippets.add(name: "ID", text: "6512345")
      let added = try #require(Defaults[.snippets].first)
      #expect(added.name == "ID" && added.text == "6512345")

      Snippets.update(Snippet(id: added.id, name: "Student ID", text: "6512346"))
      #expect(Defaults[.snippets] == [Snippet(id: added.id, name: "Student ID", text: "6512346")])

      Snippets.remove(id: added.id)
      #expect(Defaults[.snippets].isEmpty)
    }

    @Test("Copying a snippet without formatting keeps the marker")
    func plainCopyKeepsMarker() {
      Clipboard.shared.copy(Snippet(name: "addr", text: "Faculty of ICT").historyItem, removeFormatting: true)
      Clipboard.shared.changeCount = NSPasteboard.general.changeCount
      #expect(NSPasteboard.general.types?.contains(.fromSnippet) == true)
    }

    @Test("Move")
    func move() {
      Snippets.add(name: "a", text: "1")
      Snippets.add(name: "b", text: "2")
      Snippets.move(from: IndexSet(integer: 1), to: 0)
      #expect(Defaults[.snippets].map(\.name) == ["b", "a"])
    }

    @Test("Snippet history item carries the snippet marker")
    func historyItemMarker() {
      let item = Snippet(name: "addr", text: "Faculty of ICT").historyItem
      #expect(item.text == "Faculty of ICT")
      #expect(item.contents.contains { $0.type == NSPasteboard.PasteboardType.fromSnippet.rawValue })
    }
  }
}

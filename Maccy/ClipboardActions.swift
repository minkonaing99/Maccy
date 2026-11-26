import AppKit
import Defaults

// "Paste as" from the row menu. The changed text is saved to history like any copy.
@MainActor
enum TransformPaste {
  static func paste(_ text: String, with transform: TextTransform) {
    guard let result = transform.apply(text) else { return }
    AppState.shared.popup.close()
    Clipboard.shared.copyInMaccy(result)
    Clipboard.shared.paste()
  }
}

// Global hotkey: strip formatting from whatever is on the clipboard, then paste it.
@MainActor
enum PlainPaste {
  static func perform() {
    _ = makeClipboardPlain()
    Clipboard.shared.paste()
  }

  // Files and images are left alone; a copied file also carries its name as text.
  static func makeClipboardPlain() -> Bool {
    let pasteboard = NSPasteboard.general
    // Password-manager copies keep their concealed marker; ignored apps keep their formatting.
    guard pasteboard.types?.contains(.fileURL) != true,
          !Clipboard.shared.currentContentIsIgnored,
          let text = pasteboard.string(forType: .string), !text.isEmpty else {
      return false
    }

    Clipboard.shared.checkForChangesInPasteboard()
    pasteboard.clearContents()
    pasteboard.setString(text, forType: .string)
    // Already in history with its formatting; don't capture the plain copy as a new item.
    Clipboard.shared.changeCount = pasteboard.changeCount
    return true
  }
}

// Global hotkey: save the clipboard text as a new snippet.
@MainActor
enum QuickSnippet {
  private static let maxNameLength = 30

  private static let skippedTypes: Set<NSPasteboard.PasteboardType> = [.fileURL, .concealed, .transient]

  static func saveClipboard() -> Bool {
    let pasteboard = NSPasteboard.general
    guard Set(pasteboard.types ?? []).isDisjoint(with: skippedTypes),
          !Clipboard.shared.currentContentIsIgnored,
          let text = pasteboard.string(forType: .string),
          let firstLine = text.split(whereSeparator: \.isNewline)
            .map({ $0.trimmingCharacters(in: .whitespaces) })
            .first(where: { !$0.isEmpty }),
          // Snippets live in a plain settings file forever.
          !SecretDetector.isSecret(text),
          !Defaults[.snippets].contains(where: { $0.text == text }) else {
      return false
    }

    Snippets.add(name: String(firstLine.prefix(maxNameLength)), text: text)
    return true
  }
}

// Enter on several selected rows: paste their text as one block, top to bottom.
@MainActor
enum JoinedPaste {
  static func join(_ selected: [HistoryItemDecorator], order: [HistoryItemDecorator]) -> String? {
    let position = Dictionary(order.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
    let texts = selected
      .filter { $0.kind != .image && $0.kind != .file }
      .sorted { (position[$0.id] ?? .max) < (position[$1.id] ?? .max) }
      .compactMap(\.item.text)
    return texts.isEmpty ? nil : texts.joined(separator: "\n")
  }

  @discardableResult
  static func copy(_ selected: [HistoryItemDecorator], order: [HistoryItemDecorator]) -> Bool {
    guard let text = join(selected, order: order) else { return false }
    Clipboard.shared.copyInMaccy(text)
    return true
  }

  // Same rules as a single row: plain Enter pastes only when "paste automatically" is on.
  static func paste(_ selected: [HistoryItemDecorator], order: [HistoryItemDecorator], flags: NSEvent.ModifierFlags) {
    let action = HistoryItemAction(flags)
    guard flags.isEmpty || action != .unknown else { return }

    AppState.shared.popup.close()
    guard copy(selected, order: order) else { return }
    if flags.isEmpty ? Defaults[.pasteByDefault] : action != .copy {
      Clipboard.shared.paste()
    }
  }
}

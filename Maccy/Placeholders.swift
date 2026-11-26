import AppKit

// Snippet placeholders filled in at paste time. Unknown {words} are left as typed.
nonisolated enum Placeholders {
  // Expands the plain text of a snippet item; other items pass through untouched.
  @MainActor
  static func expandSnippet(
    _ contents: [HistoryItemContent],
    clipboard: () -> String?
  ) -> [HistoryItemContent] {
    let stringType = NSPasteboard.PasteboardType.string.rawValue
    guard contents.contains(where: { $0.type == NSPasteboard.PasteboardType.fromSnippet.rawValue }) else {
      return contents
    }

    let current = clipboard()
    return contents.map { content in
      guard content.type == stringType, let data = content.value, let text = String(data: data, encoding: .utf8) else {
        return content
      }
      return HistoryItemContent(type: stringType, value: Data(expand(text, clipboard: current).utf8))
    }
  }

  static func expand(
    _ text: String,
    now: Date = .now,
    clipboard: String?,
    locale: Locale = .current,
    timeZone: TimeZone = .current
  ) -> String {
    guard text.contains("{") else { return text }

    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.timeZone = timeZone

    formatter.dateStyle = .medium
    formatter.timeStyle = .none
    let date = formatter.string(from: now)

    formatter.dateStyle = .none
    formatter.timeStyle = .short
    let time = formatter.string(from: now)

    return text
      .replacingOccurrences(of: "{date}", with: date)
      .replacingOccurrences(of: "{time}", with: time)
      .replacingOccurrences(of: "{clipboard}", with: clipboard ?? "")
  }
}

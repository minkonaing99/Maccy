import Foundation

enum ItemKind: CaseIterable {
  case text
  case image
  case file
  case link
  case snippet

  // Filter tabs. Screenshots arrive as files, so an Images tab stayed empty; image copies show under All.
  static let tabs: [ItemKind] = [.text, .file, .link, .snippet]

  var label: String {
    switch self {
    case .text: "Text"
    case .image: "Images"
    case .file: "Files"
    case .link: "Links"
    case .snippet: "Snippets"
    }
  }

  // Priority: files, then text (so web copies with an image count as text), then images.
  static func of(_ item: HistoryItem) -> ItemKind {
    if !item.universalClipboard, !item.fileURLs.isEmpty {
      return .file
    }

    if let text = item.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
      return isWebLink(text) ? .link : .text
    }

    return item.hasImageContent ? .image : .text
  }

  private static func isWebLink(_ text: String) -> Bool {
    guard !text.contains(where: \.isWhitespace),
          let url = URL(string: text),
          let scheme = url.scheme?.lowercased(),
          url.host != nil else {
      return false
    }

    return scheme == "http" || scheme == "https"
  }
}

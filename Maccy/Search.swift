import AppKit
import Defaults

class Search {
  enum Mode: String, CaseIterable, Identifiable, CustomStringConvertible, Defaults.Serializable {
    case exact
    case regexp

    var id: Self { self }

    var description: String {
      switch self {
      case .exact:
        return NSLocalizedString("Exact", tableName: "GeneralSettings", comment: "")
      case .regexp:
        return NSLocalizedString("Regex", tableName: "GeneralSettings", comment: "")
      }
    }
  }

  struct SearchResult: Equatable {
    var score: Double?
    var object: Searchable
    var ranges: [Range<String.Index>] = []
  }

  typealias Searchable = HistoryItemDecorator

  func search(string: String, within: [Searchable]) -> [SearchResult] {
    let (app, query) = Self.splitAppFilter(string)
    let candidates = app.map { name in within.filter { $0.appSearchText.contains(name) } } ?? within

    guard !query.isEmpty else {
      return candidates.map { SearchResult(object: $0) }
    }

    switch Defaults[.searchMode] {
    case .regexp:
      return simpleSearch(string: query, within: candidates, options: .regularExpression)
    case .exact:
      return simpleSearch(string: query, within: candidates, options: .caseInsensitive)
    }
  }

  // "app:safari invoice" -> ("safari", "invoice"). Queries without an app: word pass through untouched.
  static func splitAppFilter(_ string: String) -> (app: String?, query: String) {
    var words = string.split(separator: " ", omittingEmptySubsequences: false)
    guard let index = words.firstIndex(where: { $0.lowercased().hasPrefix("app:") }) else {
      return (nil, string)
    }

    let app = words.remove(at: index).dropFirst(4).lowercased()
    let query = words.joined(separator: " ").trimmingCharacters(in: .whitespaces)
    return (app.isEmpty ? nil : app, query)
  }

  private func simpleSearch(
    string: String,
    within: [Searchable],
    options: NSString.CompareOptions
  ) -> [SearchResult] {
    return within.compactMap { simpleSearch(for: string, in: $0.title, of: $0, options: options) }
  }

  private func simpleSearch(
    for string: String,
    in searchString: String,
    of item: Searchable,
    options: NSString.CompareOptions
  ) -> SearchResult? {
    if let range = searchString.range(of: string, options: options, range: nil, locale: nil) {
      return SearchResult(object: item, ranges: [range])
    } else {
      return nil
    }
  }
}

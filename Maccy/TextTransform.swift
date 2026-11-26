import Foundation

// "Paste as" changes in the row menu. apply returns nil when the change does not apply, so the entry greys out.
nonisolated enum TextTransform: CaseIterable, Sendable {
  case uppercase
  case lowercase
  case titleCase
  case trim
  case formatJSON
  case urlDecode

  var title: String {
    switch self {
    case .uppercase: "UPPERCASE"
    case .lowercase: "lowercase"
    case .titleCase: "Title Case"
    case .trim: "Trim Whitespace"
    case .formatJSON: "Format JSON"
    case .urlDecode: "URL Decode"
    }
  }

  func apply(_ text: String) -> String? {
    let result: String? = switch self {
    case .uppercase: text.uppercased()
    case .lowercase: text.lowercased()
    case .titleCase: text.capitalized
    case .trim: text.trimmingCharacters(in: .whitespacesAndNewlines)
    case .formatJSON: Self.formatJSON(text)
    case .urlDecode: text.contains("%") ? text.removingPercentEncoding : nil
    }
    guard let result, result != text else { return nil }
    return result
  }

  private static let maxJSONLength = 1_000_000

  // Re-indents the original text instead of re-encoding parsed objects, so key order and number spelling stay.
  private static func formatJSON(_ text: String) -> String? {
    guard text.utf8.count <= maxJSONLength, let data = text.data(using: .utf8),
          (try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)) != nil else {
      return nil
    }

    var output = ""
    var depth = 0
    var inString = false
    var escaped = false
    var characters = Array(text).makeIterator()
    var pending: Character?

    func newline() { output += "\n" + String(repeating: "  ", count: depth) }

    while let char = pending ?? characters.next() {
      pending = nil
      if inString {
        output.append(char)
        if escaped { escaped = false } else if char == "\\" { escaped = true } else if char == "\"" { inString = false }
        continue
      }

      switch char {
      case "\"":
        inString = true
        output.append(char)
      case "{", "[":
        let close: Character = char == "{" ? "}" : "]"
        var next = characters.next()
        while let skipped = next, skipped.isWhitespace { next = characters.next() }
        if next == close {
          output += "\(char)\(close)"
        } else {
          output.append(char)
          depth += 1
          newline()
          pending = next
        }
      case "}", "]":
        depth -= 1
        newline()
        output.append(char)
      case ",":
        output.append(char)
        newline()
      case ":":
        output += ": "
      default:
        if !char.isWhitespace { output.append(char) }
      }
    }
    return output
  }
}

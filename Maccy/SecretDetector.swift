import Foundation

nonisolated enum SecretDetector {
  // Prefix-anchored token formats only. URL query values (Zoom pwd=, token=) are deliberately not matched.
  private static let patterns: [NSRegularExpression] = [
    #"-----BEGIN [A-Z ]*PRIVATE KEY-----"#,
    #"\bAKIA[0-9A-Z]{16}\b"#,
    #"\bgh[pousr]_[A-Za-z0-9]{36,}\b"#,
    #"\bgithub_pat_[A-Za-z0-9_]{60,}\b"#,
    #"\bsk-(?:ant-|proj-)?[A-Za-z0-9_-]{32,}"#,
    #"\b[sr]k_live_[A-Za-z0-9]{20,}\b"#,
    #"\bxox[abposr]-[A-Za-z0-9-]{10,}\b"#,
    #"\bAIza[0-9A-Za-z_-]{35}\b"#,
    #"\beyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}"#
  ].compactMap { try? NSRegularExpression(pattern: $0) }

  private static let cardCandidate = try? NSRegularExpression(pattern: #"(?<![\d.=/])\d(?:[ -]?\d){12,18}(?![\d.])"#)

  private static let maxScannedLength = 20_000

  static func isSecret(_ text: String) -> Bool {
    guard text.utf16.count <= maxScannedLength else { return false }

    let range = NSRange(text.startIndex..., in: text)
    if patterns.contains(where: { $0.firstMatch(in: text, range: range) != nil }) {
      return true
    }

    return (cardCandidate?.matches(in: text, range: range) ?? []).contains { match in
      guard let matchRange = Range(match.range, in: text) else { return false }
      let digits = text[matchRange].filter(\.isNumber)
      return hasCardIssuerShape(digits) && passesLuhn(digits)
    }
  }

  // Visa, Mastercard, Amex, Discover. Rejects timestamps and arbitrary IDs that happen to pass Luhn.
  private static func hasCardIssuerShape(_ digits: String) -> Bool {
    switch digits.count {
    case 15: return digits.hasPrefix("34") || digits.hasPrefix("37")
    case 16:
      let two = Int(digits.prefix(2)) ?? 0
      return digits.hasPrefix("4") || (51...55).contains(two) || (22...27).contains(two)
        || digits.hasPrefix("6011") || digits.hasPrefix("65")
    default: return false
    }
  }

  private static func passesLuhn(_ digits: String) -> Bool {
    let values = digits.reversed().compactMap(\.wholeNumberValue)
    guard (13...19).contains(values.count) else { return false }

    let sum = values.enumerated().reduce(0) { total, pair in
      let doubled = pair.offset.isMultiple(of: 2) ? pair.element : pair.element * 2
      return total + (doubled > 9 ? doubled - 9 : doubled)
    }
    return sum.isMultiple(of: 10)
  }
}

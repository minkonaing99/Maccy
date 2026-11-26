import AppKit

nonisolated enum LinkCleaner {
  // Swaps the plain text and URL values of a lone tracked link; nil when there is nothing to clean.
  @MainActor
  static func clean(_ contents: [HistoryItemContent]) -> [HistoryItemContent]? {
    let stringType = NSPasteboard.PasteboardType.string.rawValue
    let linkTypes: Set<String> = [stringType, NSPasteboard.PasteboardType.URL.rawValue]
    guard let data = contents.first(where: { $0.type == stringType })?.value,
          let text = String(data: data, encoding: .utf8),
          let clean = clean(text) else {
      return nil
    }

    // Rich copies of the link would still paste the tracked URL into Notes or Mail.
    let richTypes: Set<String> = [NSPasteboard.PasteboardType.html.rawValue, NSPasteboard.PasteboardType.rtf.rawValue]
    return contents.compactMap { content -> HistoryItemContent? in
      if richTypes.contains(content.type) { return nil }
      guard linkTypes.contains(content.type) else { return content }
      return HistoryItemContent(type: content.type, value: Data(clean.utf8))
    }
  }

  private static let trackingNames: Set<String> = [
    "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "yclid",
    "mc_cid", "mc_eid", "igshid", "_hsenc", "_hsmi"
  ]

  // Returns the link without tracking parameters, or nil when the text is not a lone web link or nothing changes.
  // Zoom links are left alone, like the secret check does.
  static func clean(_ text: String) -> String? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, !trimmed.contains(where: \.isWhitespace),
          var components = URLComponents(string: trimmed),
          let scheme = components.scheme?.lowercased(), scheme == "http" || scheme == "https",
          let host = components.host?.lowercased(), !isZoom(host),
          let items = components.percentEncodedQueryItems else {
      return nil
    }

    let kept = items.filter { !isTracking($0.name) }
    guard kept.count < items.count else { return nil }

    components.percentEncodedQueryItems = kept.isEmpty ? nil : kept
    return components.string
  }

  private static func isTracking(_ name: String) -> Bool {
    let lowered = name.lowercased()
    return lowered.hasPrefix("utm_") || trackingNames.contains(lowered)
  }

  private static func isZoom(_ host: String) -> Bool {
    host == "zoom.us" || host.hasSuffix(".zoom.us")
  }
}

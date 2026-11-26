import AppKit.NSWorkspace
import Defaults
import Foundation
import Observation
import Sauce

@Observable
class HistoryItemDecorator: Identifiable, Hashable, HasVisibility {
  private static let previewMaxParagraphSize = 10_000

  static func == (lhs: HistoryItemDecorator, rhs: HistoryItemDecorator) -> Bool {
    return lhs.id == rhs.id
  }

  // The preview pane is previewWidth wide; sizing to the whole screen decoded 5K screenshots at full resolution.
  static var previewImageSize: NSSize {
    NSSize(width: Defaults[.previewWidth], height: NSScreen.forPopup?.visibleFrame.height ?? 1536)
  }
  // One fixed box for every thumbnail: titles line up and image rows stay text-row height.
  static var thumbnailImageSize: NSSize { Popup.Metrics.iconSize }

  let id = UUID()

  var title: String = ""
  var attributedTitle: AttributedString?

  var isVisible: Bool = true
  var selectionIndex: Int = -1
  var isSelected: Bool {
    return selectionIndex != -1
  }
  var shortcuts: [KeyShortcut] = []

  var application: String? {
    if item.universalClipboard {
      return "iCloud"
    }

    guard let bundle = item.application,
      let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle)
    else {
      return nil
    }

    return url.deletingPathExtension().lastPathComponent
  }

  // Bundle id and app name, looked up once for app: search instead of on every key press.
  @ObservationIgnored
  private(set) lazy var appSearchText: String = [item.application, application]
    .compactMap { $0 }
    .joined(separator: " ")
    .lowercased()

  var hasImage: Bool { item.hasImageContent }

  // Contents never change after copy, so the kind is computed once instead of decoding text per filter pass.
  @ObservationIgnored
  private(set) lazy var kind: ItemKind = ItemKind.of(item)

  // One read of the image bytes for both the dimensions and the file size lines.
  @ObservationIgnored
  private lazy var imageInfo: (pixelSize: CGSize?, byteCount: Int)? = item.imageData.map {
    (ImageThumbnailer.pixelSize(of: $0), $0.count)
  }

  var pixelSize: CGSize? { imageInfo?.pixelSize }

  @MainActor
  func releasePreviewImage() {
    guard previewImage != nil || previewImageGenerationTask != nil else { return }
    previewImageGenerationTask?.cancel()
    previewImageGenerationTask = nil
    previewImage = nil
  }
  var hasFileURLs: Bool { !item.fileURLs.isEmpty }
  var hasPlainText: Bool { item.text != nil }
  var hasRichText: Bool { item.rtf != nil || item.html != nil }

  var previewImageGenerationTask: Task<(), Error>?
  var thumbnailImageGenerationTask: Task<(), Error>?
  var previewImage: NSImage?
  private(set) var previewText = SizedString("")
  var thumbnailImage: NSImage?
  var applicationImage: ApplicationImage

  var imageSize: String? {
    imageInfo.map { ByteCountFormatter.string(fromByteCount: Int64($0.byteCount), countStyle: .file) }
  }

  // 10k characters seems to be more than enough on large displays
  var text: String { previewText.string.shortened(to: 10_000) }

  private static let timeFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateFormat = "HH:mm"
    return formatter
  }()

  private var displayedFileURLs: [URL] {
    item.universalClipboard ? [] : item.fileURLs
  }

  var fileName: String? {
    guard let first = displayedFileURLs.first else { return nil }

    let name = ScreenshotName.short(first.lastPathComponent)
    let others = displayedFileURLs.count - 1
    return others > 0 ? "\(name) +\(others)" : name
  }

  var fileFolder: String? {
    guard let first = displayedFileURLs.first else { return nil }

    return first.deletingLastPathComponent().path
      .replacingOccurrences(of: "^/Users/[^/]+", with: "~", options: .regularExpression)
      .replacingOccurrences(of: "~/Library/Mobile Documents/com~apple~CloudDocs", with: "iCloud Drive")
  }

  var imageLabel: String? {
    guard thumbnailImage != nil else { return nil }
    if let fileName {
      return fileName
    }

    let firstLine = title
      .split(whereSeparator: \.isNewline)
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .first { !$0.isEmpty }
    if let firstLine {
      return firstLine
    }

    let time = Self.timeFormatter.string(from: item.lastCopiedAt)
    return [application, time].compactMap { $0 }.joined(separator: " - ")
  }

  var isPinned: Bool { item.pin != nil }
  var isUnpinned: Bool { item.pin == nil }

  func hash(into hasher: inout Hasher) {
    // We need to hash title and attributedTitle, so SwiftUI knows it needs to update the view if they chage
    hasher.combine(id)
    hasher.combine(title)
    hasher.combine(attributedTitle)
  }

  private(set) var item: HistoryItem

  var multiSelectionIndex: Int? {
    guard selectionIndex >= 0, AppState.shared.navigator.isMultiSelectInProgress else {
      return nil
    }
    return selectionIndex
  }

  // Describe the complete item independently of its potentially truncated visual content.
  var accessibilityLabel: String {
    var parts: [String] = []
    if hasImage, let size = pixelSize {
      parts.append(
        String(
          format: NSLocalizedString("history_item_image_accessibility_label_no_app", comment: ""),
          Int(size.width),
          Int(size.height)
        )
      )
    } else {
      parts.append(title)
    }
    if let application = application {
      parts.append(application)
    }
    if isPinned {
      parts.append(NSLocalizedString("history_item_pinned_accessibility_value", comment: ""))
    }
    if let index = multiSelectionIndex {
      parts.append(
        String(
          format: NSLocalizedString("history_item_selected_accessibility_value", comment: ""),
          index + 1,
          AppState.shared.navigator.selection.count
        )
      )
    }
    return parts.joined(separator: ", ")
  }

  init(_ item: HistoryItem, shortcuts: [KeyShortcut] = []) {
    self.item = item
    self.shortcuts = shortcuts
    self.title = item.title
    self.applicationImage = ApplicationImageCache.shared.getImage(item: item)

    synchronizeItemPin()
    synchronizeItemTitle()
    synchronizeItemText()
  }

  @MainActor
  func ensureThumbnailImage() {
    guard hasImage else {
      return
    }
    guard thumbnailImage == nil else {
      return
    }
    guard thumbnailImageGenerationTask == nil else {
      return
    }
    thumbnailImageGenerationTask = Task { [weak self] in
      guard !Task.isCancelled else { return }
      self?.generateThumbnailImage()
    }
  }

  @MainActor
  func ensurePreviewImage() {
    guard hasImage else {
      return
    }
    guard previewImage == nil else {
      return
    }
    guard previewImageGenerationTask == nil else {
      return
    }
    // Reading the bytes is quick; downsampling a large screenshot is not, so it runs off the main actor
    // and arrow keys keep moving while the spinner shows.
    let data = item.imageData
    let box = Self.previewImageSize
    previewImageGenerationTask = Task { [weak self] in
      let image = await Self.renderPreview(data, fitting: box)
      guard !Task.isCancelled, let self else { return }
      self.previewImage = image
    }
  }

  @concurrent
  nonisolated static func renderPreview(_ data: Data?, fitting box: NSSize) async -> NSImage? {
    data.flatMap { ImageThumbnailer.thumbnail(of: $0, fitting: box) }
  }

  @MainActor
  func asyncGetPreviewImage() async -> NSImage? {
    if let image = previewImage {
      return image
    }
    // One retry when the render was released under a caller that still wants it.
    for _ in 0..<2 {
      ensurePreviewImage()
      guard let task = previewImageGenerationTask else { break }
      _ = await task.result
      guard !Task.isCancelled else { return nil }
      if previewImage != nil || previewImageGenerationTask != nil { break }
    }
    return previewImage
  }

  @MainActor
  func cleanupImages() {
    thumbnailImageGenerationTask?.cancel()
    previewImageGenerationTask?.cancel()
    thumbnailImageGenerationTask = nil
    previewImageGenerationTask = nil
    thumbnailImage?.recache()
    previewImage?.recache()
    thumbnailImage = nil
    previewImage = nil
  }

  @MainActor
  private func generateThumbnailImage() {
    thumbnailImage = item.imageData.flatMap {
      ImageThumbnailer.thumbnail(of: $0, fitting: HistoryItemDecorator.thumbnailImageSize)
    }
  }

  @MainActor
  private func generatePreviewImage() {
    previewImage = item.imageData.flatMap {
      ImageThumbnailer.thumbnail(of: $0, fitting: HistoryItemDecorator.previewImageSize)
    }
  }

  @MainActor
  func sizeImages() {
    generatePreviewImage()
    generateThumbnailImage()
  }

  func highlight(_ query: String, _ ranges: [Range<String.Index>]) {
    guard !query.isEmpty, !title.isEmpty else {
      attributedTitle = nil
      return
    }

    var attributedString = AttributedString(title.shortened(to: 500))
    for range in ranges {
      if let lowerBound = AttributedString.Index(range.lowerBound, within: attributedString),
         let upperBound = AttributedString.Index(range.upperBound, within: attributedString) {
        switch Defaults[.highlightMatch] {
        case .bold:
          attributedString[lowerBound..<upperBound].font = .bold(.body)()
        case .italic:
          attributedString[lowerBound..<upperBound].font = .italic(.body)()
        case .underline:
          attributedString[lowerBound..<upperBound].underlineStyle = .single
        default:
          attributedString[lowerBound..<upperBound].backgroundColor = .findHighlightColor
          attributedString[lowerBound..<upperBound].foregroundColor = .black
        }
      }
    }

    attributedTitle = attributedString
  }

  private func synchronizeItemPin() {
    _ = withObservationTracking {
      item.pin
    } onChange: { [weak self] in
      DispatchQueue.main.async {
        guard let self else { return }
        if let pin = self.item.pin {
          self.shortcuts = KeyShortcut.create(character: pin)
        }
        // History assigns numeric shortcuts when unpinning. Preserve them when
        // this observation callback runs after the history has been updated.
        self.synchronizeItemPin()
      }
    }
  }

  private func synchronizeItemTitle() {
    _ = withObservationTracking {
      item.title
    } onChange: { [weak self] in
      DispatchQueue.main.async {
        guard let self else { return }
        self.title = self.item.title
        self.synchronizeItemTitle()
      }
    }
  }

  private func synchronizeItemText() {
    previewText = withObservationTracking {
      SizedString(item.previewableText, maxParagraphBytes: Self.previewMaxParagraphSize)
    } onChange: { [weak self] in
      DispatchQueue.main.async { [weak self] in
        self?.synchronizeItemText()
      }
    }
  }
}

import AppKit
import Quartz

// Full-size, zoomable view of an image item using the system Quick Look panel.
// The popup stays open behind it and gets focus back when Quick Look closes.
@MainActor
final class QuickLook: NSObject, QLPreviewPanelDataSource {
  static let shared = QuickLook()

  private static let extensions: [NSPasteboard.PasteboardType: String] = [
    .png: "png", .jpeg: "jpg", .tiff: "tiff", .heic: "heic"
  ]
  nonisolated private static let directory = FileManager.default.temporaryDirectory.appending(path: "maccy-quicklook")

  private var url: URL?
  private var closeObserver: NSObjectProtocol?

  // Leftovers from a crash while the panel was open.
  static func clearFiles() {
    try? FileManager.default.removeItem(at: directory)
  }

  // Clipboard images go to a unique temp file (the sandbox may not grant Quick Look the original path,
  // and a reused name lets Quick Look show a cached older image). Deleted when the panel closes.
  static func previewURL(for item: HistoryItem, in directory: URL = directory) -> URL? {
    for content in item.contents {
      let type = NSPasteboard.PasteboardType(content.type)
      guard let ext = extensions[type], let data = content.value, !data.isEmpty else { continue }

      do {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: "\(UUID().uuidString).\(ext)")
        try data.write(to: url)
        return url
      } catch {
        NSLog("Maccy: Quick Look write failed: %@", String(describing: error))
        return nil
      }
    }
    return nil
  }

  func show(_ item: HistoryItem) {
    guard let newURL = Self.previewURL(for: item), let panel = QLPreviewPanel.shared() else { return }

    removeFile()
    url = newURL
    AppState.shared.isQuickLookOpen = true
    observeClose(of: panel)
    panel.dataSource = self
    panel.reloadData()
    panel.refreshCurrentPreviewItem()
    panel.level = .popUpMenu
    panel.makeKeyAndOrderFront(nil)
  }

  func close() {
    guard QLPreviewPanel.sharedPreviewPanelExists(),
          let panel = QLPreviewPanel.shared(),
          panel.dataSource === self,
          panel.isVisible else { return }

    panel.orderOut(nil)
    didClose(panel)
  }

  private func observeClose(of panel: QLPreviewPanel) {
    guard closeObserver == nil else { return }
    closeObserver = NotificationCenter.default.addObserver(
      forName: NSWindow.willCloseNotification, object: panel, queue: .main
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.didClose(panel) }
    }
  }

  private func didClose(_ panel: QLPreviewPanel) {
    if let closeObserver {
      NotificationCenter.default.removeObserver(closeObserver)
    }
    closeObserver = nil
    panel.dataSource = nil
    removeFile()
    url = nil

    let appState = AppState.shared
    guard appState.isQuickLookOpen else { return }
    appState.isQuickLookOpen = false
    if let popup = appState.appDelegate?.panel, popup.isPresented {
      popup.makeKey()
    }
  }

  private func removeFile() {
    guard let url else { return }
    try? FileManager.default.removeItem(at: url)
  }

  nonisolated func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
    MainActor.assumeIsolated { url == nil ? 0 : 1 }
  }

  nonisolated func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
    MainActor.assumeIsolated { url as NSURL? }
  }
}

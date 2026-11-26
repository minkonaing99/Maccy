import AppKit
import SwiftUI

// What a history row hands to Finder, Slack or a browser when dragged out of the popup.
@MainActor
enum DragPayload {
  // Image drags are written here. The drop target may read late, so files are kept 10 minutes and cleared at launch.
  static let directory = FileManager.default.temporaryDirectory.appending(path: "maccy-drag")

  private static let fileLifetime: TimeInterval = 10 * 60

  static func clearFiles() {
    try? FileManager.default.removeItem(at: directory)
  }

  // A drop has long finished reading after 10 minutes; don't leave screenshots in tmp for the app's lifetime.
  private static func removeOldFiles() {
    let files = (try? FileManager.default.contentsOfDirectory(
      at: directory, includingPropertiesForKeys: [.creationDateKey]
    )) ?? []
    let cutoff = Date.now.addingTimeInterval(-fileLifetime)
    for file in files {
      let created = (try? file.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
      if created < cutoff {
        try? FileManager.default.removeItem(at: file)
      }
    }
  }

  static func provider(for item: HistoryItem) -> NSItemProvider {
    switch ItemKind.of(item) {
    case .file:
      if let url = item.fileURLs.first {
        return NSItemProvider(object: url as NSURL)
      }
    case .image:
      removeOldFiles()
      if let url = QuickLook.previewURL(for: item, in: directory) {
        return NSItemProvider(object: url as NSURL)
      }
    case .link:
      if let text = item.text?.trimmingCharacters(in: .whitespacesAndNewlines), let url = URL(string: text) {
        return NSItemProvider(object: url as NSURL)
      }
    case .text, .snippet:
      break
    }

    return NSItemProvider(object: (item.text ?? "") as NSString)
  }
}

// Lets a history row be dragged into other apps. The popup stays open while the drag runs (macOS 26 reports its end).
struct DragOutModifier: ViewModifier {
  let item: HistoryItem
  let isEnabled: Bool

  func body(content: Content) -> some View {
    if !isEnabled {
      content
    } else if #available(macOS 26.0, *) {
      content
        .onDrag {
          AppState.shared.navigator.isDragAndDropInProgress = true
          return DragPayload.provider(for: item)
        }
        .onDragSessionUpdated { session in
          if case .ended = session.phase {
            AppState.shared.navigator.isDragAndDropInProgress = false
          }
        }
    } else {
      content.onDrag { DragPayload.provider(for: item) }
    }
  }
}

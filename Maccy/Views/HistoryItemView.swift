import Defaults
import SwiftUI

struct HistoryItemView: View {
  @Bindable var item: HistoryItemDecorator
  var previous: HistoryItemDecorator?
  var next: HistoryItemDecorator?
  var index: Int

  // A day header between two selected rows breaks the connected highlight.
  private var selectionAppearance: SelectionAppearance {
    let previousSelected = (previous?.isSelected ?? false) && dayHeader == nil
    let nextSelected = (next?.isSelected ?? false) && !(next.map(startsGroup) ?? false)
    switch (previousSelected, nextSelected) {
    case (true, false):
      return .topConnection
    case (false, true):
      return .bottomConnection
    case (true, true):
      return .topBottomConnection
    default:
      return .none
    }
  }

  @Default(.showHexColorSwatch) private var showHexColorSwatch
  @Environment(AppState.self) private var appState

  private var colorSwatchImage: NSImage? {
    guard showHexColorSwatch else { return nil }
    return ColorImage.from(item.title)
  }

  private func performSelect() {
    if NSEvent.modifierFlags.contains(.command) && appState.multiSelectionEnabled {
      appState.navigator.addToSelection(item: item)
    } else {
      let flags = NSEvent.ModifierFlags.currentModifierFlags
      Task {
        appState.history.select(item, flags: flags)
      }
    }
  }

  @Default(.sortBy) private var sortBy

  private func groupingDate(_ item: HistoryItemDecorator) -> Date? {
    switch sortBy {
    case .lastCopiedAt: item.item.lastCopiedAt
    case .firstCopiedAt: item.item.firstCopiedAt
    case .numberOfCopies: nil
    }
  }

  private var isSnippetRow: Bool { appState.history.kindFilter == .snippet }

  // Same path as the Delete shortcut, so selection moves to the next item instead of the deleted one.
  private func deleteThroughSelection() {
    appState.navigator.select(item: item)
    appState.deleteSelection()
  }

  // Snippet rows are transient and have no real copy date.
  private func bucket(_ row: HistoryItemDecorator) -> DayBucket? {
    guard !isSnippetRow, row.isUnpinned, let date = groupingDate(row) else { return nil }
    return DayBucket.of(date, now: appState.history.now)
  }

  // True when this row is the first of a day group.
  private func startsGroup(_ row: HistoryItemDecorator) -> Bool {
    guard let rowBucket = bucket(row) else { return false }
    let rows = appState.history.unpinnedItems
    guard let rowIndex = rows.firstIndex(of: row), rowIndex > 0 else { return true }
    return bucket(rows[rowIndex - 1]) != rowBucket
  }

  // Header above the first row of each day group; pins, snippets and count-sorted lists stay flat.
  private var dayHeader: String? {
    guard let current = bucket(item) else { return nil }
    if let previous, bucket(previous) == current {
      return nil
    }
    return current.title
  }

  private var trailingText: String? {
    guard item.shortcuts.isEmpty, !isSnippetRow else { return nil }
    return RelativeTime.compact(from: item.item.lastCopiedAt, now: appState.history.now)
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      if let dayHeader {
        Text(verbatim: dayHeader)
          .font(.caption.weight(.semibold))
          .foregroundStyle(.secondary)
          .padding(.leading, 10)
          .padding(.top, index == 0 ? 0 : 6)
          .accessibilityAddTraits(.isHeader)
      }
      row
    }
  }

  private var row: some View {
    ListItemView(
      id: item.id,
      selectionId: item.id,
      appIcon: item.applicationImage,
      image: item.thumbnailImage,
      accessoryImage: item.thumbnailImage != nil ? nil : colorSwatchImage,
      attributedTitle: item.attributedTitle,
      shortcuts: item.shortcuts,
      isSelected: item.isSelected,
      selectionIndex: item.multiSelectionIndex,
      selectionAppearance: selectionAppearance,
      accessibilityLabel: item.accessibilityLabel,
      imageLabel: item.imageLabel,
      trailingText: trailingText,
      isPinned: item.isPinned,
      onPin: isSnippetRow ? nil : { appState.history.togglePin(item) },
      onDelete: isSnippetRow ? nil : { deleteThroughSelection() }
    ) {
      if let fileName = item.fileName {
        VStack(alignment: .leading, spacing: 1) {
          Text(verbatim: fileName)
          Text(verbatim: item.fileFolder ?? "")
            .font(.caption)
            .opacity(0.6)
        }
        .padding(.vertical, 3)
      } else {
        Text(verbatim: item.title)
      }
    }
    .accessibilityIdentifier("copy-history-item")
    .buttonAction(performSelect)
    .contextMenu {
      if let text = item.item.text, appState.history.kindFilter != .snippet {
        Button("Save as snippet") {
          Snippets.add(name: "", text: text)
        }
      }
    }
    .onAppear {
      item.ensureThumbnailImage()
    }
    .accessibilityAction(named: Text(item.isPinned ? "history_item_unpin_action" : "history_item_pin_action")) {
      appState.history.togglePin(item)
    }
    .accessibilityAction(named: Text("history_item_delete_action")) {
      deleteThroughSelection()
    }
  }
}

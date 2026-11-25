import Defaults
import SwiftUI

enum SelectionAppearance {
  case none
  case topConnection
  case bottomConnection
  case topBottomConnection

  func rect(cornerRadius: CGFloat) -> some Shape {
    var cornerRadii = RectangleCornerRadii()
    switch self {
    case .none:
      cornerRadii.topLeading = cornerRadius
      cornerRadii.topTrailing = cornerRadius
      cornerRadii.bottomLeading = cornerRadius
      cornerRadii.bottomTrailing = cornerRadius
    case .topConnection:
      cornerRadii.bottomLeading = cornerRadius
      cornerRadii.bottomTrailing = cornerRadius
    case .bottomConnection:
      cornerRadii.topLeading = cornerRadius
      cornerRadii.topTrailing = cornerRadius
    case .topBottomConnection:
      break
    }
    return .rect(cornerRadii: cornerRadii)
  }
}

struct ListItemView<Title: View, ID: Hashable>: View {
  var id: ID
  var selectionId: UUID
  var appIcon: ApplicationImage?
  var image: NSImage?
  var accessoryImage: NSImage?
  var attributedTitle: AttributedString?
  var shortcuts: [KeyShortcut]
  var isSelected: Bool
  var selectionIndex: Int?
  var help: LocalizedStringKey?
  var selectionAppearance: SelectionAppearance = .none
  // Complete description used when the row's visual content is hidden from accessibility.
  var accessibilityLabel: String = ""
  var imageLabel: String?
  // Shown in the shortcut column when the row has no shortcut, e.g. "2h".
  var trailingText: String?
  // Pin and delete buttons shown on the selected row, next to the item they act on.
  var isPinned = false
  var onPin: (() -> Void)?
  var onDelete: (() -> Void)?
  @ViewBuilder var title: () -> Title

  // Always laid out (hidden when not selected) so hovering never changes row width; padded hit targets
  // with a gap so a near miss on pin does not delete.
  private var rowActions: some View {
    HStack(spacing: 10) {
      if let onPin {
        Button(action: onPin) {
          Image(systemName: isPinned ? "pin.slash" : "pin")
            .frame(width: 18, height: 18)
            .contentShape(Rectangle())
        }
        .help(isPinned ? "Unpin" : "Pin")
      }
      if let onDelete {
        Button(action: onDelete) {
          Image(systemName: "trash")
            .frame(width: 18, height: 18)
            .contentShape(Rectangle())
        }
        .help("Delete")
      }
    }
    .buttonStyle(.plain)
    .font(.caption)
    .opacity(isSelected ? 0.85 : 0)
    .allowsHitTesting(isSelected)
    .accessibilityHidden(!isSelected)
  }

  @Default(.showApplicationIcons) private var showIcons
  @Environment(AppState.self) private var appState
  @Environment(ModifierFlags.self) private var modifierFlags

  // Use the same selection number for the visible badge and accessibility value.
  private var displaySelectionIndex: String? {
    selectionIndex.map { "\($0 + 1)" }
  }

  var body: some View {
    HStack(spacing: 0) {
      if showIcons, let appIcon {
        VStack {
          Spacer(minLength: 0)
          AppImageView(appImage: appIcon, size: NSSize(width: 15, height: 15))
          Spacer(minLength: 0)
        }
        .padding(.leading, 4)
        .padding(.vertical, 5)
      }

      Spacer()
        .frame(width: showIcons ? 5 : 10)

      if let accessoryImage {
        Image(nsImage: accessoryImage)
          .accessibilityIdentifier("copy-history-item")
          .accessibilityHidden(true)
          .padding(.trailing, 5)
          .padding(.vertical, 5)
      }

      if let image {
        // Fixed box: every title starts at the same x and image rows keep text-row height.
        Image(nsImage: image)
          .accessibilityIdentifier("copy-history-item")
          .accessibilityHidden(true)
          .frame(
            width: HistoryItemDecorator.thumbnailImageSize.width,
            height: HistoryItemDecorator.thumbnailImageSize.height
          )
          .clipShape(.rect(cornerRadius: 3))
          .padding(.trailing, 6)
          .padding(.vertical, 1)
        if let imageLabel {
          Text(verbatim: imageLabel)
            .lineLimit(1)
            .truncationMode(.tail)
            .opacity(0.8)
            .accessibilityHidden(true)
            .padding(.trailing, 5)
        }
      } else {
        ListItemTitleView(attributedTitle: attributedTitle, title: title)
          .accessibilityHidden(true)
          .padding(.trailing, 5)
      }

      Spacer()

      HStack(spacing: 5) {
        if onPin != nil || onDelete != nil {
          rowActions
        }

        if let displaySelectionIndex {
          Text(displaySelectionIndex)
            .font(.caption)
            .frame(minWidth: 10, alignment: .center)
            .padding(3)
            .background(
              Color.secondary.opacity(isSelected ? 0.5 : 0.8),
              in: Capsule()
            )
            .foregroundStyle(Color.white)
            .accessibilityHidden(true)
        }

        if shortcuts.isEmpty, let trailingText {
          Text(verbatim: trailingText)
            .font(.caption)
            .monospacedDigit()
            .opacity(0.5)
            .accessibilityHidden(true)
        }

        if !shortcuts.isEmpty {
          ZStack(alignment: .trailing) {
            ForEach(shortcuts) { shortcut in
              let visible = shortcut.isVisible(shortcuts, modifierFlags.flags)
              KeyboardShortcutView(shortcut: shortcut)
                .opacity(visible ? 1 : 0)
                .accessibilityHidden(true)
                .frame(width: visible ? nil : 0)
            }
          }
        }
      }
      .padding(.trailing, 10)
    }
    .frame(minHeight: Popup.itemHeight)
    .id(id)
    .frame(maxWidth: .infinity, alignment: .leading)
    .foregroundStyle(isSelected ? Color.white : .primary)
    // macOS 26 broke hovering if no background is present.
    // The slight opcaity white background is a workaround
    .background(
      isSelected ? Color.accentColor.opacity(0.8) : .white.opacity(0.001),
      in: selectionAppearance.rect(cornerRadius: Popup.cornerRadius)
    )
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(accessibilityLabel))
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityValue(Text(displaySelectionIndex ?? ""))
    .hoverSelectionId(selectionId)
    .help(help ?? "")
  }
}

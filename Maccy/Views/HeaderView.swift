import Defaults
import SwiftUI

struct HeaderView: View {
  @State private var appState = AppState.shared

  let controller: SlideoutController
  @FocusState.Binding var searchFocused: Bool

  var previewPlacement: SlideoutPlacement {
    return controller.placement
  }

  // Search and chips share Metrics.inset edges with rows and footer; gaps follow the 4 pt grid.
  var body: some View {
    VStack(spacing: Popup.Metrics.itemGap) {
      searchRow
      KindFilterView(history: appState.history)
        .opacity(appState.searchVisible ? 1 : 0)
        .allowsHitTesting(appState.searchVisible)
        .accessibilityHidden(!appState.searchVisible)
    }
    .padding(.top, Popup.Metrics.edge)
    .padding(.bottom, appState.searchVisible ? Popup.Metrics.groupGap : 0)
    .padding(.horizontal, Popup.Metrics.inset)
    .animation(.default.speed(3), value: appState.navigator.leadSelection)
    .background(.clear)
    .frame(maxHeight: !appState.searchVisible ? 0 : nil, alignment: .top)
    .readHeight(appState, into: \.popup.headerHeight)
  }

  private var searchRow: some View {
    HStack(alignment: .center, spacing: Popup.Metrics.itemGap) {
      ListHeaderView(
        searchFocused: $searchFocused,
        searchQuery: $appState.history.searchQuery
      )

      ToolbarButton {
        controller.togglePreview()
      } label: {
        Image(
          systemName: previewPlacement == .right
            ? "sidebar.left" : "sidebar.right"
        )
      }
      .shortcutKeyHelp(
        name: .togglePreview,
        key: controller.state.isOpen ? "ClosePreview" : "OpenPreview",
        tableName: "PreviewItemView",
        replacementKey: "previewKey"
      )
    }
    .opacity(appState.searchVisible ? 1 : 0)
    .accessibilityHidden(!appState.searchVisible)
    .layoutPriority(1)
  }
}

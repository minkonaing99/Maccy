import SwiftUI

// Chips instead of a segmented control: a segmented control cannot shrink, and with counts it
// grew wider than the popup and pushed the whole header off the left edge.
struct KindFilterView: View {
  @Bindable var history: History

  var body: some View {
    let counts = history.kindCounts
    HStack(spacing: 4) {
      chip("All", count: nil, kind: nil)
      ForEach(ItemKind.tabs, id: \.self) { kind in
        chip(kind.label, count: counts[kind], kind: kind)
      }
    }
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(Text(verbatim: "Filter by type"))
  }

  private func chip(_ title: String, count: Int?, kind: ItemKind?) -> some View {
    let selected = history.kindFilter == kind
    return Button {
      history.kindFilter = kind
    } label: {
      HStack(spacing: 3) {
        Text(verbatim: title)
        if let count, count > 0 {
          Text(verbatim: "\(count)").opacity(0.6)
        }
      }
      .font(.caption)
      .lineLimit(1)
      .minimumScaleFactor(0.8)
      .padding(.horizontal, 6)
      .padding(.vertical, 3)
      .frame(maxWidth: .infinity)
      .foregroundStyle(selected ? Color.white : Color.primary)
      .background(selected ? Color.accentColor : Color.secondary.opacity(0.12), in: Capsule())
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .focusable(false)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

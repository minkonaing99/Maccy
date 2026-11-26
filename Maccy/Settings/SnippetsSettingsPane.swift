import Defaults
import KeyboardShortcuts
import SwiftUI

// Two-column editor: snippet list on the left, name and text on the right.
// Plain buttons instead of List(selection:), which did not select rows inside the Settings window.
struct SnippetsSettingsPane: View {
  @Default(.snippets) private var snippets
  @State private var selection: Snippet.ID?

  private var selected: Snippet? {
    snippets.first { $0.id == selection }
  }

  // Look up by id on every read and write, so a late edit after delete cannot hit a stale index.
  private func binding(_ id: Snippet.ID, _ field: WritableKeyPath<Snippet, String>) -> Binding<String> {
    Binding(
      get: { snippets.first { $0.id == id }?[keyPath: field] ?? "" },
      set: { value in
        guard var snippet = Defaults[.snippets].first(where: { $0.id == id }) else { return }
        snippet[keyPath: field] = value
        Snippets.update(snippet)
      }
    )
  }

  var body: some View {
    HStack(alignment: .top, spacing: 16) {
      sidebar
      editor
    }
    .padding(20)
    .frame(width: 560, height: 380)
    .onAppear {
      if selection == nil { selection = snippets.first?.id }
    }
  }

  private var sidebar: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(spacing: 2) {
          ForEach(snippets) { snippet in
            row(snippet)
          }
        }
        .padding(6)
      }

      Divider()

      HStack(spacing: 0) {
        Button {
          Snippets.add(name: "New snippet", text: "")
          selection = Defaults[.snippets].last?.id
        } label: {
          Image(systemName: "plus").frame(width: 28, height: 22)
        }
        .help("Add snippet")
        Divider().frame(height: 14)
        Button {
          guard let id = selection else { return }
          let index = snippets.firstIndex { $0.id == id }
          Snippets.remove(id: id)
          let remaining = Defaults[.snippets]
          selection = index.flatMap { remaining.indices.contains($0) ? remaining[$0].id : remaining.last?.id }
        } label: {
          Image(systemName: "minus").frame(width: 28, height: 22)
        }
        .help("Delete snippet")
        .disabled(selection == nil)
        Spacer()
      }
      .buttonStyle(.borderless)
      .padding(.horizontal, 4)
    }
    .frame(width: 190)
    .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.1)))
  }

  private func row(_ snippet: Snippet) -> some View {
    let isSelected = snippet.id == selection
    return Button {
      selection = snippet.id
    } label: {
      VStack(alignment: .leading, spacing: 1) {
        Text(verbatim: snippet.name.isEmpty ? "Untitled" : snippet.name)
          .lineLimit(1)
        Text(verbatim: snippet.text.isEmpty ? "Empty" : snippet.text)
          .font(.caption)
          .lineLimit(1)
          .opacity(0.6)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, 8)
      .padding(.vertical, 5)
      .foregroundStyle(isSelected ? Color.white : Color.primary)
      .background(isSelected ? Color.accentColor : Color.clear, in: RoundedRectangle(cornerRadius: 6))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  @ViewBuilder
  private var editor: some View {
    if let snippet = selected {
      VStack(alignment: .leading, spacing: 10) {
        VStack(alignment: .leading, spacing: 4) {
          Text(verbatim: "Name").font(.caption).foregroundStyle(.secondary)
          TextField(text: binding(snippet.id, \.name), prompt: Text(verbatim: "e.g. Student ID")) {
            Text(verbatim: "Name")
          }
          .textFieldStyle(.roundedBorder)
        }
        VStack(alignment: .leading, spacing: 4) {
          Text(verbatim: "Text").font(.caption).foregroundStyle(.secondary)
          TextEditor(text: binding(snippet.id, \.text))
            .font(.body)
            .scrollContentBackground(.hidden)
            .padding(6)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.1)))
        }
        HStack(spacing: 8) {
          Text(verbatim: "Shortcut").font(.caption).foregroundStyle(.secondary)
          KeyboardShortcuts.Recorder(for: SnippetHotkeys.name(for: snippet.id))
          Spacer()
        }
        Text(verbatim: "Placeholders: {date}, {time}, {clipboard}. Saved as you type.")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    } else {
      VStack(spacing: 8) {
        Image(systemName: "text.quote").font(.largeTitle).foregroundStyle(.secondary)
        Text(verbatim: "No snippet selected").font(.headline)
        Text(verbatim: "Click + to add text you paste often, like your student ID or address.")
          .font(.caption)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}

#Preview {
  SnippetsSettingsPane()
}

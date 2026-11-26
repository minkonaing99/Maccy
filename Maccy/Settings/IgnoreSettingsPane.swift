import Defaults
import SwiftUI

struct IgnoreSettingsPane: View {
  @Default(.detectSecrets) private var detectSecrets
  @Default(.cleanLinks) private var cleanLinks

  var body: some View {
    VStack(alignment: .leading) {
      Toggle(isOn: $detectSecrets) {
        Text(verbatim: "Delete API keys, tokens and card numbers 1 minute after copying")
      }
      Toggle(isOn: $cleanLinks) {
        Text(verbatim: "Remove tracking (utm_, fbclid, gclid) from copied links")
      }
      tabs
    }
    .frame(maxWidth: 500, minHeight: 400)
    .padding()
  }

  private var tabs: some View {
    TabView {
      IgnoreApplicationsSettingsView()
        .tabItem {
          Text("ApplicationsTab", tableName: "IgnoreSettings")
        }
      IgnorePasteboardTypesSettingsView()
        .tabItem {
          Text("PasteboardTypesTab", tableName: "IgnoreSettings")
        }
      IgnoreRegexpsSettingsView()
        .tabItem {
          Text("RegexpTab", tableName: "IgnoreSettings")
        }
    }
  }
}

#Preview {
  IgnoreSettingsPane()
    .environment(\.locale, .init(identifier: "en"))
}

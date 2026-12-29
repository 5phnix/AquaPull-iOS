import SwiftUI

struct VaultView: View {
    @EnvironmentObject var coordinator: DownloadCoordinator

    var body: some View {
        let theme = coordinator.selectedTheme
        NavigationStack {
            List {
                Section("Files.app Synced") {
                    ForEach(coordinator.items.filter { $0.status == .completed }) { item in
                        HStack {
                            Image(systemName: "doc.fill").foregroundColor(theme.accentGold)
                            VStack(alignment: .leading) {
                                Text(item.name).font(.subheadline)
                                Text(item.destinationFolder).font(.caption).foregroundColor(theme.muted)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Vault")
        }
    }
}

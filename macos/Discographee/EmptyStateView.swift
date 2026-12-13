import SwiftUI

struct EmptyStateView: View {
    let openFolder: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(AppInfo.name, systemImage: "opticaldisc")
        } description: {
            Text("Open or drag in an album folder to edit its metadata.")
        } actions: {
            Button("Open Folder", action: openFolder)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
    }
}

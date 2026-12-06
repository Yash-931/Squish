import SwiftUI
import MacEverythingCore

struct ContentView: View {
    @ObservedObject private var registry = ToolRegistry.shared
    @State private var selectedToolID: String?

    var body: some View {
        NavigationSplitView {
            SidebarView(selectedToolID: $selectedToolID)
        } detail: {
            if let tool = registry.tools.first(where: { $0.id == selectedToolID }) {
                tool.makeView()
            } else {
                ContentUnavailableView(
                    "Select a Tool",
                    systemImage: "square.grid.2x2",
                    description: Text("Choose a tool from the sidebar to get started.")
                )
            }
        }
    }
}

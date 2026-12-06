import SwiftUI
import MacEverythingCore

struct SidebarView: View {
    @ObservedObject private var registry = ToolRegistry.shared
    @Binding var selectedToolID: String?

    var body: some View {
        Group {
            if registry.tools.isEmpty {
                ContentUnavailableView(
                    "No Tools Yet",
                    systemImage: "wrench.and.screwdriver",
                    description: Text("Tools will appear here as they're added.")
                )
            } else {
                List(registry.tools, selection: $selectedToolID) { tool in
                    Label(tool.name, systemImage: tool.systemImage)
                }
            }
        }
        .navigationTitle("Mac Everything")
        .frame(minWidth: 200)
    }
}

import SwiftUI

/// A single utility (image compressor, PDF merger, etc.) that plugs into the app.
/// New tools implement this and register with `ToolRegistry` — nothing else
/// in the app needs to know about them.
protocol Tool {
    var id: String { get }
    var name: String { get }
    var systemImage: String { get }

    /// The tool's main UI, shown in the detail pane when selected in the sidebar.
    @ViewBuilder func makeView() -> AnyView
}

/// Type-erased wrapper around a `Tool`. `ToolRegistry` stores these (rather
/// than `any Tool` directly) so SwiftUI lists can key off a concrete,
/// `Identifiable` type instead of an existential's associated-type-witness
/// `id`, which trips a compiler crash with keypaths like `\.id`.
struct AnyTool: Identifiable {
    let id: String
    let name: String
    let systemImage: String
    private let viewBuilder: () -> AnyView

    init(_ tool: some Tool) {
        id = tool.id
        name = tool.name
        systemImage = tool.systemImage
        viewBuilder = tool.makeView
    }

    func makeView() -> AnyView { viewBuilder() }
}

import Foundation

/// Central list of tools available in the app. Each tool registers itself
/// here; the sidebar and detail views just read from this list, so adding a
/// tool never requires touching the UI code.
@MainActor
public final class ToolRegistry: ObservableObject {
    public static let shared = ToolRegistry()

    @Published public private(set) var tools: [AnyTool] = []

    private init() {}

    public func register(_ tool: some Tool) {
        tools.append(AnyTool(tool))
    }
}

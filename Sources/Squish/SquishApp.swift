import SwiftUI
import SquishCore

@main
struct SquishApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        ToolRegistry.shared.register(ImageCompressorTool())
        ToolRegistry.shared.register(PDFToolsTool())
        ToolRegistry.shared.register(VideoCompressorTool())
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 720, minHeight: 480)
        }
    }
}

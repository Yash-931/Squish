import SwiftUI
import MacEverythingCore

@main
struct MacEverythingApp: App {
    init() {
        ToolRegistry.shared.register(ImageCompressorTool())
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 720, minHeight: 480)
        }
    }
}

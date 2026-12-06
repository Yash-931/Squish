import AppKit

/// Forces the app to the foreground on launch and explicitly makes its
/// window key. Needed because this runs as a bare SPM executable (no
/// `.app` bundle / Launch Services registration) — without a bundle,
/// AppKit's defaults for activation policy and key-window assignment
/// aren't guaranteed the way they are for a normal double-clicked app.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            NSApp.windows.first?.makeKeyAndOrderFront(nil)
        }
    }
}

# Architecture

## Project shape

A Swift Package (not an `.xcodeproj`) with two targets, built with SwiftUI.
Opening `Package.swift` in Xcode gives the full IDE experience (previews,
debugging); `swift build` / `swift run` / `swift test` work from the CLI too.

```
Sources/MacEverythingCore/     — pure logic, no app-shell dependencies
  Tool.swift                   — Tool protocol + AnyTool type-eraser
  ToolRegistry.swift           — holds the list of registered tools
  ImageCompressor/
    ImageCompressorEngine.swift — target-file-size JPEG compression

Sources/MacEverything/         — the app itself (executable target)
  MacEverythingApp.swift       — @main entry point; registers tools here
  UI/
    ContentView.swift          — top-level NavigationSplitView
    SidebarView.swift          — tool list / empty state
  Tools/<ToolName>/            — one folder per tool: a Tool conformance
                                  + its SwiftUI view
  Utilities/
    ByteFormatter.swift        — shared "482 KB"-style size formatting

Tests/MacEverythingCoreTests/  — unit tests for MacEverythingCore
```

`MacEverythingCore` has no SwiftUI-app dependency beyond importing SwiftUI
for `AnyView`/`Tool`; its actual processing logic (like
`ImageCompressorEngine`) has zero UI dependency, which is what makes it
unit-testable without launching the app. `MacEverything` (the executable)
depends on `MacEverythingCore` and owns everything UI-specific. See
[DECISIONS.md](DECISIONS.md) for why the split exists.

## Plugin model

Every utility (image compressor, PDF merger, ...) implements `Tool`:

```swift
protocol Tool {
    var id: String { get }
    var name: String { get }
    var systemImage: String { get }
    func makeView() -> AnyView
}
```

and registers itself with `ToolRegistry.shared.register(...)` — currently
done in `MacEverythingApp.init()`. The sidebar and detail pane only ever
read from `ToolRegistry.tools`; they have no knowledge of individual
tools, so adding a new one never requires touching shared UI code.

`ToolRegistry` stores `AnyTool` (a concrete, `Identifiable` wrapper), not
`any Tool` directly — see [DECISIONS.md](DECISIONS.md) for why.

## Tool anatomy: Image Compressor (the first real tool)

- `ImageCompressorEngine` (in Core, no SwiftUI): given a source image and a
  target byte count, binary-searches JPEG quality, and falls back to
  downscaling resolution if quality alone can't reach the target. Always
  best-effort — never throws just because the target is unreachable;
  reports `metTarget: false` instead. See
  [ImageCompressorEngineTests.swift](../Tests/MacEverythingCoreTests/ImageCompressorEngineTests.swift)
  for the behavior this locks in.
- `ImageCompressorTool` (in the app target): the `Tool` conformance —
  just id/name/icon and a pointer to the view.
- `ImageCompressorView`: drag-and-drop or file-picker input, a target
  size field, a compress button that runs the engine off the main thread
  via `Task.detached`, and a native `NSSavePanel` for output (not
  SwiftUI's `.fileExporter` — see DECISIONS.md).

This is the template later tools should follow: engine logic in Core with
tests, a thin `Tool` conformance and view in the app target.

## Processing model

Each tool currently runs its own processing inline (`Task` + off-main-thread
work) rather than through a shared job queue. There's still only one tool
doing real work, so a shared queue/batch system would be speculative;
revisit once a second tool needs batching or cross-tool progress UI.

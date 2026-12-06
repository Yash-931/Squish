# Architecture

## Project shape

A Swift Package (not an `.xcodeproj`) with a single executable target,
`MacEverything`, built with SwiftUI. Opening `Package.swift` in Xcode gives
the full IDE experience (previews, debugging); `swift build` / `swift run`
work from the CLI too.

```
Sources/MacEverything/
  MacEverythingApp.swift   — @main entry point, app window
  Core/
    Tool.swift             — Tool protocol + AnyTool type-eraser
    ToolRegistry.swift     — holds the list of registered tools
  UI/
    ContentView.swift      — top-level NavigationSplitView
    SidebarView.swift      — tool list / empty state
  <ToolName>/               — one folder per tool (added in later slices)
```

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

and registers itself with `ToolRegistry.shared.register(...)`. The sidebar
and detail pane only ever read from `ToolRegistry.tools` — they have no
knowledge of individual tools, so adding a new one never requires touching
shared UI code.

`ToolRegistry` stores `AnyTool` (a concrete, `Identifiable` wrapper), not
`any Tool` directly — see [DECISIONS.md](DECISIONS.md) for why.

## Processing model (not yet implemented)

Tools that do real work (compress an image, merge PDFs) will run their
processing off the main thread via Swift concurrency, reporting progress
back to their own view's state. There's no shared "job queue" yet — it'll
be introduced once a second tool needs it, rather than speculatively now.

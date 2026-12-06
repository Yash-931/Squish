# Architecture

## Project shape

A Swift Package (not an `.xcodeproj`) with two targets, built with SwiftUI.
Opening `Package.swift` in Xcode gives the full IDE experience (previews,
debugging); `swift build` / `swift run` / `swift test` work from the CLI too.

```
Sources/SquishCore/     — pure logic, no app-shell dependencies
  Tool.swift                   — Tool protocol + AnyTool type-eraser
  ToolRegistry.swift           — holds the list of registered tools
  ImageCompressor/
    ImageCompressorEngine.swift — target-file-size JPEG compression
  PDFTools/
    PDFToolError.swift          — shared error type for merge + split
    PDFMergeEngine.swift        — combines PDFs into one, given order
    PDFSplitEngine.swift        — splits one PDF by page ranges
    PDFPageRangeParser.swift    — parses "1-3, 5, 7-9"-style input

Sources/Squish/         — the app itself (executable target)
  SquishApp.swift       — @main entry point; registers tools here
  AppDelegate.swift           — forces foreground/key-window on launch
  UI/
    ContentView.swift          — top-level NavigationSplitView
    SidebarView.swift          — tool list / empty state
  Tools/<ToolName>/            — one folder per tool: a Tool conformance
                                  + its SwiftUI view
  Utilities/
    ByteFormatter.swift        — shared "482 KB"-style size formatting

Tests/SquishCoreTests/  — unit tests for SquishCore
```

`SquishCore` has no SwiftUI-app dependency beyond importing SwiftUI
for `AnyView`/`Tool`; its actual processing logic (like
`ImageCompressorEngine`) has zero UI dependency, which is what makes it
unit-testable without launching the app. `Squish` (the executable)
depends on `SquishCore` and owns everything UI-specific. See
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
done in `SquishApp.init()`. The sidebar and detail pane only ever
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
  [ImageCompressorEngineTests.swift](../Tests/SquishCoreTests/ImageCompressorEngineTests.swift)
  for the behavior this locks in.
- `ImageCompressorTool` (in the app target): the `Tool` conformance —
  just id/name/icon and a pointer to the view.
- `ImageCompressorView`: drag-and-drop or file-picker input, a target
  size field, a compress button that runs the engine off the main thread
  via `Task.detached`, and a native `NSSavePanel` for output (not
  SwiftUI's `.fileExporter` — see DECISIONS.md).

This is the template later tools should follow: engine logic in Core with
tests, a thin `Tool` conformance and view in the app target.

## Tool anatomy: PDF Merge & Split

One `Tool` (`PDFToolsTool`), one sidebar entry, with a segmented Merge/Split
mode switch inside — not two separate tools, since both are PDFKit page
operations on the same kind of input.

- `PDFMergeEngine` / `PDFSplitEngine` (Core, PDFKit, no SwiftUI): merge
  takes an ordered list of file URLs and returns one `PDFDocument`; split
  takes a URL and 1-based inclusive page ranges and returns one
  `PDFDocument` per range. Both always `.copy()` each `PDFPage` before
  inserting it into an output document — inserting the original reparents
  it, corrupting the still-open source document.
- `PDFPageRangeParser` (Core): turns "1-3, 5, 7-9"-style text into
  validated `[ClosedRange<Int>]`, pulled out specifically so its edge
  cases (empty input, reversed ranges, out-of-bounds, whitespace) have
  their own tests independent of the split engine.
- `PDFMergeView` / `PDFSplitView` (app target): merge shows a reorderable
  file list (up/down buttons, not drag-and-drop — see DECISIONS.md) and
  saves via `NSSavePanel`; split shows "every page" vs. custom-range mode
  and saves all outputs via an `NSOpenPanel` folder picker, since there
  can be many output files from one split.

Unlike Image Compressor, these run synchronously on the main thread
rather than via `Task.detached` — see DECISIONS.md.

## Processing model

Each tool currently runs its own processing inline rather than through a
shared job queue. There's still no tool with a real need for background
batching (Image Compressor's search is fast enough inline on a background
task; PDF operations are fast enough to run synchronously — see
DECISIONS.md for both), so a shared queue would be speculative; revisit
once a tool actually needs batching or cross-tool progress UI.

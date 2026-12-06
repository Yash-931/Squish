# Mac Everything

An open-source, native macOS utility toolbox — image compression, video
compression, PDF editing/merging/splitting, and more, all in one app.

Built progressively in small, reviewable slices. See
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for how tools plug in, and
[docs/DECISIONS.md](docs/DECISIONS.md) for why things are built the way
they are.

## Requirements

- macOS 14+
- Xcode 16+ (needed for SwiftUI's macro support, even when building from
  the command line — plain Command Line Tools are not enough)

## Build & run

```sh
swift build   # compile
swift run     # compile and launch
swift test    # run MacEverythingCore's unit tests
```

Or open `Package.swift` directly in Xcode.

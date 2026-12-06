# Decisions

Short log of non-obvious tradeoffs. Newest first.

## `AVAssetExportSession.fileLengthLimit` instead of a hand-rolled bitrate pipeline

**Context:** Video compression needed to hit a target file size, the same
headline feature as Image Compressor but for video. The "proper" way to
guarantee an exact bitrate is a manual `AVAssetReader`/`AVAssetWriter`
pipeline: decode to pixel buffers, re-encode at a computed bitrate,
handle audio tracks and orientation metadata separately — real
complexity, and a lot of surface area for subtle bugs.

**Decision:** Use `AVAssetExportSession`'s `fileLengthLimit` property —
Apple's own documented mechanism for exactly this ("export output no
larger than N bytes," adjusting bitrate internally). Verified empirically
with a real encode in
[VideoCompressorEngineTests.swift](../Tests/SquishCoreTests/VideoCompressorEngineTests.swift)
rather than trusting the docs blindly, given how many "should work per
the docs" assumptions this project has already had to walk back. It does
work as documented.

**Tradeoff:** Less control than a manual pipeline — can't independently
tune audio bitrate, can't downscale resolution as a second lever the way
Image Compressor does when quality alone can't reach a tiny target.
Good enough for v1; revisit with a manual pipeline only if that control
turns out to actually matter to someone.

## Video test fixture uses random-noise frames, not solid color

**Context:** `VideoCompressorEngineTests` needed a source video
guaranteed to need real compression to shrink, to make "does the output
end up smaller" a meaningful assertion rather than a trivial pass.

**Problem:** First attempt filled each frame with a single uniform byte
value (`memset`). H.264's inter-frame prediction crushed a 2-second clip
requested at 8 Mbps down to **2.2 KB** regardless of the requested
bitrate — a flat-color video has essentially zero information after the
first frame, so the encoder had nothing to spend bits on. That made the
"source is bigger than target" sanity check fail immediately, not because
compression was broken but because the fixture was accidentally already
smaller than any realistic target.

**Decision:** Fill each frame with `arc4random_buf` noise instead.
Uncorrelated random pixels are close to incompressible, so the fixture
reliably produces a large source file that genuinely needs the target
bitrate to shrink — the property the test actually depends on.

**Revisit if:** never, really — this is specifically a test-fixture
property; real-world videos are correlated (unlike noise) and compress
fine under `fileLengthLimit` regardless.

## PDF merge/split run synchronously on the main thread

**Context:** Image Compressor's engine runs via `Task.detached` off the
main thread, since its quality binary-search is real CPU work. PDF
merge/split needed the same question answered.

**Problem:** `PDFMergeEngine.merge`/`PDFSplitEngine.split` return a
`PDFDocument` — a mutable AppKit/PDFKit reference type with no `Sendable`
conformance. Handing one from a detached task back to the main actor is
exactly the kind of cross-actor sharing Sendable checking exists to catch.

**Decision:** Run both synchronously on the main thread — no `Task`,
no `Task.detached`. Copying/combining PDF pages is fast for realistic
document sizes (not an iterative search like image compression), so the
UI cost is negligible, and it sidesteps the Sendable question entirely
rather than reaching for `@unchecked Sendable` to paper over it.

**Revisit if:** someone merges/splits a genuinely huge PDF (hundreds of
MB, thousands of pages) and the UI visibly stalls — then it's worth
actually solving the Sendable question properly rather than avoiding it.

## Up/down buttons instead of drag-to-reorder for the merge file list

**Context:** Image Compressor's merge mode needs the user to control
input file order.

**Decision:** Plain chevron up/down buttons per row, not SwiftUI
`List.onMove` drag reordering. `onMove`'s edit-mode/drag-handle behavior
is iOS-shaped and its exact behavior on macOS `List` wasn't a sure thing
worth gambling on, given how many macOS-specific SwiftUI surprises this
project has already hit (`.fileExporter` overload ambiguity, the
existential-keypath compiler crash, bare-executable activation quirks).
Up/down buttons are a few lines, impossible to get subtly wrong, and
perfectly adequate for reordering a handful of files.

**Revisit if:** merge lists regularly have 10+ files and reordering by
button starts to feel tedious — drag-and-drop would be worth the risk at
that point.

## `kCGPDFContextMediaBox` needs its value as `CFData`, not a raw `CGRect`

**Context:** Test fixtures generate multi-page PDFs with distinguishable
page sizes, to verify merge/split preserve page order without needing to
render or parse real content.

**Problem:** First attempt passed the `CGRect` directly as the dictionary
value for `kCGPDFContextMediaBox` in `beginPDFPage(_:)`. It was silently
ignored — every page came out sized like the *first* page, not its own
size — which looked like a merge/split ordering bug until the fixture
itself was the actual culprit.

**Decision:** Wrap the `CGRect` as `Data` (via `Data(bytes:count:)`)
before putting it in the page-info dictionary, per what the key actually
expects. Worth remembering if any future feature generates PDFs directly
with Core Graphics (not just tests) — the same gotcha will resurface.

## Explicit `NSApp.activate` on launch

**Context:** Running via `swift run` from Terminal, buttons worked but
text fields couldn't be typed into — clicks landed, keystrokes didn't.

**Problem:** This is a bare SPM executable, not a Launch-Services-registered
`.app` bundle. Terminal can stay the keyboard-focus-holding app even after
the SwiftUI window appears frontmost, so clicks (window-targeted) still
work but typed keys (routed to whichever app is "active") never arrive.

**Decision:** Added `AppDelegate` (`Sources/Squish/AppDelegate.swift`)
wired via `@NSApplicationDelegateAdaptor`, calling
`NSApp.activate(ignoringOtherApps: true)` in `applicationDidFinishLaunching`.
Forces the app to the foreground unconditionally on launch.

**Revisit if:** the app later gets a real `.app` bundle for distribution —
Launch Services activation then works normally and this becomes
redundant-but-harmless; no need to remove it pre-emptively.

## NSSavePanel instead of SwiftUI's `.fileExporter`

**Context:** Image Compressor needs a "Save As…" flow for the compressed
output.

**Problem:** `.fileExporter(isPresented:data:contentType:defaultFilename:onCompletion:)`
failed to compile with "no exact matches," reporting two identical-looking
candidate signatures — an overload ambiguity on this SDK, not a logic
error on our side.

**Decision:** Use AppKit's `NSSavePanel` directly (this is a macOS-only
app, so that's not a portability loss). Simpler, one unambiguous API, full
control over the panel.

**Revisit if:** a future SDK resolves the `.fileExporter` ambiguity and a
reason to prefer the SwiftUI-native API shows up (there isn't one now).

## Split into `SquishCore` (library) + `Squish` (executable)

**Context:** Image Compressor's core algorithm (binary-search JPEG quality
to hit a target size) is non-trivial and needed real unit tests, not just
"does the app launch" smoke checks.

**Decision:** Pulled `Tool`/`ToolRegistry`/engines into a separate
`SquishCore` library target. `Tests/SquishCoreTests` depends
on the library directly, sidestepping any question of whether SwiftPM's
test targets can cleanly test an `executableTarget`. The app target now
depends on Core and holds only UI.

**Tradeoff:** One more target to keep in sync (public access modifiers on
anything the app target needs to see). Worth it: every future tool's
non-UI logic gets this for free.

## Always output JPEG from Image Compressor, regardless of input format

**Context:** Needed a format whose encoder exposes a quality knob to
search over.

**Decision:** Always re-encode to JPEG. PNG is lossless (no quality knob,
can't hit an arbitrary target size without touching resolution only);
HEIC would work too but adds encoder complexity for no real benefit yet.
Transparency gets flattened away, same as any JPEG export — called out in
the tool's own UI copy, not hidden.

**Revisit if:** someone needs transparency preserved — would mean adding a
separate PNG/quantization-based path, not extending the JPEG one.

## Best-effort target size, never a hard failure

**Context:** Some combination of image + target size is just unreachable
(e.g. a 4K photo into 1 KB).

**Decision:** `ImageCompressorEngine.compress` never throws just because
the target wasn't met — it downscales resolution as a second lever after
quality bottoms out, and if that still isn't enough, returns its smallest
achieved result with `metTarget: false` so the UI can say so. Throwing is
reserved for actual I/O/decode failures.

**Why:** a tool that errors out on "can't hit your target exactly" is less
useful than one that gets as close as possible and says so.

## Type-erase tools as `AnyTool` instead of storing `any Tool`

**Context:** `ToolRegistry.tools` needs to hold a heterogeneous list of
tools for SwiftUI's `List` to render.

**Problem:** Making `Tool` inherit `Identifiable where ID == String` and
storing `[any Tool]` compiles, but crashes the Swift compiler (an assertion
in `SILGenExpr::emitKeyPathComponentForDecl`) as soon as a keypath like
`\.id` is formed against the existential — `id`'s witness comes through an
associated-type constraint, which the compiler's existential-keypath
support doesn't handle yet.

**Decision:** `Tool` is a plain protocol (no `Identifiable`); `ToolRegistry`
wraps each registered tool in a concrete `AnyTool: Identifiable` struct.
SwiftUI then keys off a concrete type's stored property, not an
existential's associated-type witness, and the crash disappears.

**Revisit if:** a future Swift toolchain fixes the existential-keypath
case — at that point `AnyTool` could be dropped in favor of `[any Tool]`
directly, but there's no pressure to do that pre-emptively.

## Swift Package instead of an `.xcodeproj`

**Context:** Needed a project format to scaffold.

**Decision:** Plain SPM executable target. It builds and runs from the
CLI (`swift build` / `swift run`), which lets each slice be verified
without a human opening Xcode, while still opening fine in Xcode via
`Package.swift` for anyone who wants the full IDE.

**Tradeoff:** No `.xcodeproj` means no Info.plist-driven app bundle
metadata (icon, bundle ID, entitlements) yet. That'll need to be added
once the app needs to be signed/notarized for distribution, or once a
tool needs sandboxed entitlements (e.g. file access prompts).

## macOS 14 minimum

**Context:** Needed a platform floor.

**Decision:** `.macOS(.v14)`, to use `ContentUnavailableView` and newer
SwiftUI APIs without workarounds. Revisit only if a real user turns up on
macOS 13 and older APIs become worth the extra code.

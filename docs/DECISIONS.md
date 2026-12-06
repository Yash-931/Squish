# Decisions

Short log of non-obvious tradeoffs. Newest first.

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

# AGENTS.md — instructions for AI coding assistants

This file is **for AI coding assistants** working on EarendilKit (Claude
Code, Cursor, GitHub Copilot Chat, Codex, ...).  Read it fully **before**
proposing any change. Human-facing usage docs live in `README.md` and
`README-<TargetName>.md` — do not duplicate those here.

The rules below are load-bearing. Every one has been distilled from a
real design decision in the codebase. Violating them will produce
technically-compiling code that breaks the package's invariants.

---

## 0. TL;DR — the 11 non-negotiable rules

1. **A Foundation MUST NOT depend on a sibling Foundation** — except in the
   two sanctioned shapes (§2): Composite (`AuthFoundation`) and
   Contract←Adapter (`SystemPermissionsFoundation`).
2. **A Kernel has zero deps — not even another kernel.** A kernel is a leaf
   of the graph. Currently `ConcurrencyKernel` and `LoggingKernel`. When a
   kernel needs observability (e.g. logging a swallowed retry), it exposes an
   injected hook (a `@Sendable` closure), never a dependency — the caller one
   tier up wires the logging.
3. **Every Foundation with a protocol ships `NoOp` + `Composite` + `Recording`.**
4. **Actor-back the recording variant.** `RecordingXxx` is always an actor.
5. **Zero third-party dependencies in Package.swift.** No SPM URLs, ever.
6. **Zero vendor SDKs shipped in Foundations.** Adapters (Mixpanel,
   Sentry, LaunchDarkly, Firebase) live in the app code that consumes us.
7. **All async protocols.** Public API methods are `async` — enables actor
   conformance + `TaskGroup` composition.
8. **Swift 6 strict concurrency.** `Sendable` everywhere. `@MainActor`
   on UI/observable state. `@Sendable` on escaping closures.
9. **`swift-testing`, not XCTest.** `@Suite`, `@Test`, `#expect`.
10. **Never edit `AuraAtomicDS.xcodeproj/project.pbxproj` while Xcode
    is open** — the steering extension blocks it, ask the human user.
11. **Reuse before reinventing — always look down the tiers first.** Before
    writing a Foundation, survey the kernels (and lower Foundations you're
    allowed to use): if the capability exists, depend on it — never re-roll
    retry/timeout/coalescing, logging, or storage by hand. And the reverse:
    while building a Foundation, if a chunk is a domain-agnostic primitive
    (pure Swift, zero opinion, useful beyond this module), **extract it into a
    kernel** rather than burying it. Kernels grow bottom-up from real reuse.

---

## 1. Repository facts

- **Package**: `EarendilKit` at `/Users/kiefer/Desktop/EarendilKit`
- **Manifest**: `Package.swift` uses `swift-tools-version: 6.3`
- **Platforms**: iOS 26 / macOS 26 / tvOS 26 / watchOS 26 / visionOS 26
- **Language mode**: `swiftLanguageModes: [.v6]` (strict)
- **Consumer app**: `AuraAtomicDS` (SwiftUI app in a sibling folder)
- **Sibling package**: `AuraUI` (design system UI kit, depends on
  `DesignFoundation` from EarendilKit)
- **Test count**: 183+ (as of last recount)

Working directory when the human runs Claude Code: usually
`/Users/kiefer/Desktop/AuraAtomicDS`.

---

## 2. Architecture — four tiers

```
KERNEL ────► FOUNDATIONS ────► INTEGRATIONS
                │
                └───► DEBUG (attached to one Foundation each)
```

The one hard invariant: **you depend only on strictly-lower tiers, never on
a sibling** — with two explicitly-named exceptions among Foundations (below).
The graph stays an acyclic, downward DAG.

| Tier | Rule for dependencies |
|---|---|
| **Kernel** | ZERO deps — a leaf node, never depends on anything (not even another kernel). Expose injection hooks for observability. |
| **Foundation** | Kernels only — **plus** another Foundation *only* in the two sanctioned shapes below. Any other Foundation→Foundation edge is a smell: extract an Integration. |
| **Integration** | One or more Foundations (+ optional Kernels). Pure glue / higher-level assembly with no domain contract of its own. Named `<X><Y>` (no `Foundation` suffix). |
| **Debug** | Only the target it instruments. Named `<Target>Debug`. |

#### Sanctioned Foundation→Foundation dependencies

A Foundation may depend on another Foundation **only** in one of these two
shapes. Both keep the DAG acyclic and downward; anything else is wrong.

1. **Composite Foundation** — a Foundation whose domain inherently needs
   lower Foundations and which is *not* independently adoptable.
   Current: `AuthFoundation → NetworkFoundation + PersistenceFoundation`
   (auth genuinely needs a client + a secure store).
2. **Contract ← Adapter** — a zero-dep "contract" Foundation (pure
   protocols + value types) plus a platform-implementation Foundation that
   depends on it. Current: `SystemPermissionsFoundation → PermissionsFoundation`
   (the system impl — AVFoundation / HealthKit / notifications — realises the
   `PermissionProvider` contract).

If a **third** module of either shape appears, revisit whether it earns its
own named tier (`Services` for composites, `Adapters` for impls). Don't add a
tier for one or two inhabitants — a rule is paid for by its residents.

### Current targets

```
Kernel:        ConcurrencyKernel, LoggingKernel
Foundations:   DesignFoundation, NetworkFoundation, PersistenceFoundation,
               AuthFoundation (composite), RouterFoundation, AnalyticsFoundation,
               ErrorReportingFoundation, FeatureFlagsFoundation,
               PermissionsFoundation (contract), SystemPermissionsFoundation (adapter),
               EntitlementsFoundation, ValidationFoundation, ConnectivityFoundation
Integrations:  RouterAnalytics, RouterAuth, RouterPersistence, RouterPermissions,
               EntitlementsPermissions, DesignComponents
Debug:         DesignFoundationDebug, FeatureFlagsFoundationDebug,
               RouterFoundationDebug
```

Never propose adding a dep that violates the tier rule. If you feel the
need — the correct answer is a new **Integration** target, not a cross-
Foundation dependency.

---

## 3. Folder layout — enforced

```
Sources/
├── Kernel/                                — one folder per Kernel target
│   ├── ConcurrencyKernel/
│   └── LoggingKernel/
├── Foundations/                           — one folder per Foundation
├── Integrations/                          — one folder per Integration
└── Debug/                                 — one folder per Debug helper

Tests/
├── Kernel/
├── Foundations/
└── Integrations/
```

**Every** `.target` and `.testTarget` in `Package.swift` MUST have an
explicit `path: "Sources/<Tier>/<Name>"` (or `Tests/<Tier>/<Name>Tests`).

---

## 4. The mandatory "protocol + trio" pattern

Any Foundation that defines a *contract* (Tracker, Reporter, Provider,
Store...) MUST ship these four types together:

| Type | Purpose | Kind |
|---|---|---|
| `XxxProtocol` | The contract | `protocol Xxx: Sendable` |
| `NoOpXxx` | Discards everything — for previews, opted-out runtimes | `struct` |
| `CompositeXxx` | Fans one call out to N children (concurrent via `TaskGroup`) | `struct` |
| `RecordingXxx` | Captures every call for unit tests | `actor` |

Precedents: `AnalyticsTracker`, `ErrorReporter`, `FeatureFlagsProvider`.

Do not skip any of these when adding a new Foundation in this shape.
The absence of `RecordingXxx` cripples testability. The absence of
`NoOpXxx` forces preview boilerplate. The absence of `CompositeXxx`
forces apps to write their own fan-out.

---

## 5. Naming conventions

| Kind | Convention | Example |
|---|---|---|
| Foundation target | `<Domain>Foundation` | `NetworkFoundation` |
| Kernel target | `<Domain>Kernel` — the `Kernel` suffix marks the zero-dep tier | `ConcurrencyKernel`, `LoggingKernel` |
| Integration target | `<X><Y>` — no `Foundation` suffix | `RouterAnalytics` |
| Debug helper target | `<Target>Debug` | `DesignFoundationDebug` |
| Test target | `<TargetName>Tests` | `NetworkFoundationTests` |
| Public error type | `<Domain>FoundationError` (enum) | `NetworkFoundationError` |
| Public entry-point enum | `<TargetName>` with `static let version` | `enum RouterFoundation { static let version = "1.0.0" }` |
| README file | `README-<TargetName>.md` at package root | `README-RouterFoundation.md` |

**Do not invent new suffix conventions.** If a target doesn't fit any of
the above, its scope is probably wrong.

---

## 6. Swift 6 code style

### Concurrency
- **`Sendable` on every public type.** Value types get free
  conformance; classes must be marked explicitly or actor-isolated.
- **`@MainActor` on any type that drives SwiftUI state.** Routers,
  observable stores, ViewModels.
- **`@Observable` (Observation macro) — never `ObservableObject`.**
  We're iOS 26+.
- **`@Sendable` on every escaping closure** stored in a `Sendable` type.
- **`async` everywhere** in public protocols — even where a sync
  implementation is possible. Enables actor conformance without breaking
  the protocol.
- **No `Task { }` inside init** — spawn tasks from the caller side.
- **Structured concurrency only** — no `DispatchQueue`, no `NSLock`,
  no unstructured `Task.detached` unless there's an explicit reason.

### Errors
- Every Foundation exposes a `<Domain>FoundationError` enum:
  - `Error, LocalizedError, Sendable`
  - Cases model the failure modes documented in the README
  - `errorDescription` never leaks user secrets

### API surface
- **No singletons.** Ever. Every dependency is injected explicitly at
  construction site.
- **No global mutable state.** Use `actor` for controlled shared state.
- **Public types are `final` by default.** No open inheritance except
  when the protocol requires it.
- **`Codable` on every route / message type** — enables state
  restoration and deep-link round-trips.
- **No `Any`.** If you need heterogeneous storage, define a typed enum
  (see `AnalyticsValue`).

### SwiftUI
- **Environment injection via `@Entry`** (Swift 6.3 macro) for
  environment values.
- **View modifiers via `View` extensions**, not `ViewModifier` structs
  unless the modifier is complex or reusable across call sites.
- **`@Bindable` on observable properties in views** consumed by
  `.sheet(item:)` etc.
- Use `#if os(...)` for platform-specific presentations
  (`.fullScreenCover` doesn't exist on macOS; `.popover` doesn't on
  watchOS/tvOS). Fall through to the base content on unsupported
  platforms — never crash.

### Comments
- Doc comments on every public type + public member.
- Comments explain **why**, not what. If a comment restates the code,
  delete it.
- No `MARK: -` proliferation inside small files. Use them once per
  section boundary.

---

## 7. Testing conventions

We use **`swift-testing`**, not XCTest.

```swift
import Testing
@testable import <TargetName>

@Suite("Suite title in plain english")
struct FooTests {

    @Test("descriptive title with what's being asserted")
    func exampleTest() async throws {
        #expect(actual == expected)
        try #require(optional != nil)
        await #expect(throws: SomeError.self) { try await ... }
    }
}
```

Rules:
- **One file per Suite when a suite covers a single component.**
- **`@MainActor` on the whole suite when it uses SwiftUI-facing types**
  like `Router` — do not spray `@MainActor` on each test.
- **Use the `Recording*` trio type** for any assertion on side effects.
- **Never use `XCTAssert*`**. If you find one, it's a legacy test — port
  it to `#expect`.
- **Test the boundary, not the internals.** Assert against public API.
- **Deterministic timings.** Use `retry(policy: .immediate(maxAttempts: N))`
  or `initialDelay: .milliseconds(1)` in retry tests. Never sleep for
  seconds in a test.

Tests live in `Tests/<Tier>/<TargetName>Tests/`.

---

## 8. Adding a new target — the checklist

If asked to add a target, follow **exactly** this sequence:

0. **Survey the tiers below first.** List what the kernels (and any
   Foundation you're allowed to depend on) already provide. Reuse it — do not
   re-roll retry/timeout/coalescing, logging, or storage. Conversely, if part
   of what you're about to write is a domain-agnostic primitive, plan to
   extract it into a kernel instead of embedding it.
1. **Pick the tier.** Pure Swift, zero opinion, zero deps? → Kernel. Owns a
   domain contract, depends only on kernels (or fits a sanctioned
   Foundation→Foundation shape)? → Foundation. Pure glue assembling one or
   more Foundations with no domain of its own? → Integration. Instruments an
   existing target? → Debug.
2. **Choose the name** matching §5 conventions.
3. **`mkdir -p Sources/<Tier>/<Name>` + `Tests/<Tier>/<Name>Tests`.**
4. **Update `Package.swift`** in the matching MARK section:
   - Add `.library(name: "<Name>", targets: ["<Name>"])` in `products`
   - Add `.target(name: "<Name>", path: "Sources/<Tier>/<Name>", ...)`
     in `targets`, respecting the dep rule
   - Add matching `.testTarget(name: "<Name>Tests", dependencies: ["<Name>"], path: "Tests/<Tier>/<Name>Tests")`
5. **Create `Sources/<Tier>/<Name>/<Name>.swift`** — umbrella file
   with a `public enum <Name> { public static let version = "1.0.0" }`.
6. **If it defines a protocol**, ship the trio: `NoOp`, `Composite`, `Recording`.
7. **Create at least one test file** — even a single `@Test("scaffold")`.
8. **Create `README-<Name>.md`** at package root following the pattern
   of existing per-target READMEs (Tier, Deps, What ships, Core concepts,
   Quick start, Common patterns, Testing, Companion targets).
9. **Update the umbrella `README.md`** — add the target to the Catalog
   section under its tier.
10. **Build + test locally**: `swift build --target <Name>` and
    `swift test --filter <Name>Tests`.

Skipping any step will drift the codebase. Do not skip.

---

## 9. Adding new code to an existing target

- **New public type** → add doc comment on the type + every public
  member. Add tests. Update the target's `README-*.md` if it changes
  the public API surface.
- **New method on a protocol** → **breaking change**. Add a default
  implementation via `extension SomeProtocol { func newMethod() async {} }`
  unless it truly must be implemented by every conforming type.
- **New `NoOp` requirement** — remember to update `Composite` and
  `Recording` in the same commit. They MUST stay in sync.
- **New public error case** → confirm every existing `catch` still
  behaves correctly. Add a test.
- **New environment value** → `@Entry` in `EnvironmentValues`
  extension, plus a paired `.myModifier(_:)` on `View`.

---

## 10. What you MUST NEVER do

- ❌ Add a Foundation→Foundation dependency outside the two sanctioned shapes (Composite `AuthFoundation`, Contract←Adapter `SystemPermissionsFoundation`). Anything else → extract an Integration.
- ❌ Add a third-party SPM URL to `Package.swift`.
- ❌ Ship a vendor SDK adapter (Mixpanel/Sentry/Firebase/LaunchDarkly) inside a Foundation. Apps own their adapters.
- ❌ Introduce a singleton.
- ❌ Introduce `[String: Any]`. Use typed enums (`AnalyticsValue` pattern).
- ❌ Use `ObservableObject` / `@Published`. Use `@Observable`.
- ❌ Use `Combine`. Use `AsyncSequence` / `async/await`.
- ❌ Import `UIKit` or `AppKit` in a Foundation unless the whole target
  is UIKit-specific (currently none is).
- ❌ Use `#if canImport(UIKit)`. Prefer `#if os(iOS)/tvOS/watchOS/visionOS`.
- ❌ Directly edit `AuraAtomicDS.xcodeproj/project.pbxproj`. The steering
  extension blocks it. If you need to (e.g., re-add a local package),
  **ask the user** — they do it in Xcode UI.
- ❌ Use `swiftlang-6.0` idioms deprecated in 6.3 (e.g., `withCheckedThrowingContinuation` where `async let` would do).
- ❌ Add features "just in case". If the app doesn't consume it yet, don't build it.

---

## 11. What you MAY do freely

- ✅ Add tests. Always.
- ✅ Improve doc comments.
- ✅ Refactor within a single target as long as public API stays stable.
- ✅ Add new integration targets assembling one or more Foundations.
- ✅ Extend the trio pattern (`NoOp`/`Composite`/`Recording`) with new decorators like `LoggingXxx`, `BatchingXxx`, `RetryingXxx` — but keep them in the app, not in this package, unless they're clearly universal.
- ✅ Suggest new Kernels for pure-Swift utilities that would benefit multiple Foundations. Discuss before implementing.

---

## 12. Build & test — quick commands

Run these from any directory. Prefer absolute paths.

```bash
# Full build
cd /Users/kiefer/Desktop/EarendilKit && swift build

# Single target build (fast)
cd /Users/kiefer/Desktop/EarendilKit && swift build --target RouterFoundation

# Full test
cd /Users/kiefer/Desktop/EarendilKit && swift test

# Single target tests
cd /Users/kiefer/Desktop/EarendilKit && swift test --filter RouterFoundationTests

# Xcode app build (via BuildProject MCP or xcodebuild CLI)
xcodebuild -project /Users/kiefer/Desktop/AuraAtomicDS/AuraAtomicDS.xcodeproj \
  -scheme AuraAtomicDS \
  -destination "generic/platform=iOS Simulator" \
  build
```

Never break the test suite. If a test is legitimately outdated, update
it in the same commit as the code change.

---

## 13. Xcode caveats — read before touching anything

- **The consumer app's `project.pbxproj` references `../EarendilKit` as
  a local package.** Renaming or moving the folder breaks this ref.
- **The steering extension blocks direct `pbxproj` edits while Xcode is
  open.** If a change is required, ask the user to do it via the Xcode
  UI: *File → Packages → Reset Package Caches*, or *File → Add Package
  Dependencies… → Add Local…*
- **SPM cache locations** (safe to wipe if the build is stuck):
  - `~/Library/Developer/Xcode/DerivedData/<AppName>-*/SourcePackages/`
  - `~/Library/Caches/org.swift.swiftpm/`
  - `EarendilKit/.build/`
- **The `AuraUI` sibling package** depends on `../EarendilKit`. If you
  rename anything in EarendilKit's public API, check `AuraUI`'s
  `Package.swift` and source files.
- **The main branch of the Xcode project** uses Xcode's synchronized
  file groups. Files added to `Sources/` are picked up automatically
  by SPM. Files added to `AuraAtomicDS/AuraAtomicDS/` are picked up
  automatically by the app target.

---

## 14. When in doubt

- Prefer **fewer targets**, not more. Only split when a clear tier boundary or reuse case emerges.
- Prefer **fewer public types**, not more. Every new public symbol is a maintenance promise.
- Prefer **explicit over clever**. This codebase is optimised for readability by a human maintainer six months from now.
- Prefer **saying "no, this doesn't fit the architecture"** to the user, over silently violating a rule.

If a proposed change would violate one of §10's rules AND the user
insists, do it — but flag the violation explicitly in your response so
the human can make an informed choice.

---

*Last verified against the codebase state at ~183 tests / 13 library
targets / 4 tiers. Update this file whenever architectural invariants
change.*

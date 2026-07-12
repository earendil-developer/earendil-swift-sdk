# SystemPermissionsFoundation

Concrete implementations of [`PermissionProvider`](README-PermissionsFoundation.md)
backed by the Apple system authorization APIs — camera, microphone,
location, push notifications, and photo library.

- **Tier**: Foundation
- **Depends on**: [`PermissionsFoundation`](README-PermissionsFoundation.md)
- **Rationale**: kept separate so a module that only *consults* a
  permission doesn't have to link `AVFoundation`, `CoreLocation`,
  `UserNotifications`, and `Photos`.

---

## The vocabulary

```swift
public enum SystemPermission: Hashable, Sendable {
    case camera                // NSCameraUsageDescription
    case microphone            // NSMicrophoneUsageDescription
    case locationWhenInUse     // NSLocationWhenInUseUsageDescription
    case pushNotifications
    case photoLibrary
    case health(read: Set<HKObjectType>, share: Set<HKSampleType>)
}
```

Each case wraps the corresponding native authorization API — the
mapping to `PermissionStatus` is normalized so callers never have to
handle five different enums.

---

## The provider

```swift
public struct SystemPermissionProvider: PermissionProvider {
    public typealias Kind = SystemPermission
    public init()
}
```

Stateless — the OS is the source of truth. All instances are
interchangeable and can be shared across the app.

### Reading a status

```swift
let provider = SystemPermissionProvider()
let status = await provider.status(of: .camera)

if status.isPromptable {
    _ = await provider.request(.camera)   // shows the system prompt
}
```

### Requesting

`request(_:)` is idempotent — terminal statuses (`granted`, `denied`,
`restricted`) are returned unchanged, so it's safe to call as
"ensure access":

```swift
let final = await provider.request(.camera)
guard final == .granted else {
    // offer a "grant in Settings" affordance
    return
}
```

---

## Info.plist requirements

This target does **not** register any usage descriptions — that is the
host app's responsibility. Ship these in your `Info.plist`:

| Capability | Key |
|---|---|
| `.camera` | `NSCameraUsageDescription` |
| `.microphone` | `NSMicrophoneUsageDescription` |
| `.locationWhenInUse` | `NSLocationWhenInUseUsageDescription` |
| `.photoLibrary` | `NSPhotoLibraryUsageDescription` (and `NSPhotoLibraryAddUsageDescription` if write-only) |
| `.pushNotifications` | *(no plist key — user consent is granted via `requestAuthorization`)* |
| `.health(read:share:)` | `NSHealthShareUsageDescription` (reads) **and** `NSHealthUpdateUsageDescription` (writes) — plus the **HealthKit** capability enabled on the target |

Requesting a capability whose description is missing crashes on first
invocation. Standard iOS behavior.

---

## Platform support

Capabilities the current platform structurally does not expose resolve
to `PermissionStatus.restricted` — treat as a terminal deny that no
UX can recover from.

| Capability | iOS | macOS | tvOS | watchOS | visionOS |
|---|---|---|---|---|---|
| `camera` | ✅ | ✅ | ❌ | ❌ | ✅ |
| `microphone` | ✅ | ✅ | ❌ | ❌ | ✅ |
| `locationWhenInUse` | ✅ | ✅ | ❌ | ✅ | ✅ |
| `pushNotifications` | ✅ | ✅ | ✅ | ✅ | ✅ |
| `photoLibrary` | ✅ | ✅ | ✅ | ❌ | ✅ |
| `health` | ✅ | ✅ | ❌ | ✅ | ✅ |

---

## Health — how it works under the hood

A sports app usually needs both directions — read heart rate / energy /
distance and write workouts back to the Health app — so pass both sets:

```swift
import HealthKit
import SystemPermissionsFoundation

let read: Set<HKObjectType> = [
    HKQuantityType(.heartRate),
    HKQuantityType(.activeEnergyBurned),
    HKQuantityType(.distanceWalkingRunning),
]
let share: Set<HKSampleType> = [
    HKWorkoutType.workoutType(),
    HKQuantityType(.activeEnergyBurned),
]

let provider = SystemPermissionProvider()
_ = await provider.request(.health(read: read, share: share))
```

Two HealthKit quirks the provider papers over:

- **Read grants are invisible.** To protect privacy, HealthKit never
  tells you whether the user allowed a *read* — a declined read just
  looks like "no data" at query time. So `status(of:)` can only report
  whether the OS has *asked* (via `statusForAuthorizationRequest`), not
  whether reads were granted. Once the sheet has been answered for every
  requested type, the status is `.granted`. Treat that as "we've asked",
  not "reads definitely succeed" — always be ready for empty query
  results.
- **`request` success ≠ granted.** `requestAuthorization` throwing means
  the request itself failed (usually a missing usage-description key);
  it succeeding does not mean the user said yes. The provider re-derives
  the status afterwards rather than trusting the throw.

`isHealthDataAvailable()` is checked first; on a device without HealthKit
(e.g. iPad) the capability resolves to `.restricted`.

---

## Location — how it works under the hood

`CLLocationManager` reports authorization changes through a delegate,
not an async return. The provider bridges that with a private
`LocationAuthorizationBridge`:

- If the current status is already terminal (`denied`, `restricted`,
  or `authorizedWhenInUse` / `authorizedAlways`), the call resolves
  synchronously — no prompt is triggered a second time.
- If `notDetermined`, a temporary `CLLocationManager` is created on
  the main actor, its delegate keeps a strong self-reference while
  in-flight, and the continuation resolves on the first delegate
  callback carrying a non-`notDetermined` status.

The bridge is fully internal — from the caller's perspective, it
behaves exactly like the async iOS system APIs.

---

## Composition with the router

```swift
import RouterFoundation
import SystemPermissionsFoundation
import RouterPermissions

Router<AppRoute>(middlewares: [
    PermissionGuardMiddleware(
        provider: SystemPermissionProvider(),
        requirement: { route in
            switch route {
            case .scanner:      .camera
            case .storeLocator: .locationWhenInUse
            default:            nil
            }
        },
        onDenied: { [weak router] route, kind, status in
            await router?.present(
                .permissionDenied(kind: kind, from: route, status: status),
                as: .sheet()
            )
        }
    )
])
```

Reading `status` in the callback lets the sheet differentiate a
`denied` (offer "Open Settings") from `restricted` (dead end — no user
recovery path).

---

## Testing

Never touch `SystemPermissionProvider` in unit tests — it hits the real
OS. Instead, inject an `InMemoryPermissionProvider<SystemPermission>`
from `PermissionsFoundation`:

```swift
let provider = InMemoryPermissionProvider<SystemPermission>(
    statuses: [.camera: .granted]
)
// hand `provider` to your SUT
```

For integration tests that DO want the real provider (e.g. UI tests
verifying the prompt fires once), reset the simulator's privacy state
with `xcrun simctl privacy … reset all` between runs.

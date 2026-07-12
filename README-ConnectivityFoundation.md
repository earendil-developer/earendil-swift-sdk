# ConnectivityFoundation

A backend-agnostic wrapper over `WatchConnectivity` (`WCSession`) for
iPhone ↔ Apple Watch communication — data transfer and live remote control.

- **Tier**: Foundation
- **Depends on**: nothing (pure Swift + a system framework)
- **Rationale**: `WCSession` is delegate-based and fires on a background
  thread. This target confines it behind an async, `Sendable` contract so
  the rest of the app never touches a delegate — mirroring how
  `SystemPermissionsFoundation` wraps `CLLocationManager`.

---

## The vocabulary

```swift
public protocol WatchConnector: Sendable {
    var events: AsyncStream<ConnectivityEvent> { get }        // everything inbound

    func activate() async
    func activationState() async -> ConnectivityActivationState
    func isReachable() async -> Bool

    func send(_ message: Data) async throws -> Data           // interactive, replies
    func enqueue(_ userInfo: Data) async throws               // guaranteed, background
    func updateContext(_ context: Data) async throws          // latest-state, overwrites
    func transferFile(_ fileURL: URL, metadata: Data?) async throws
}
```

Payloads are opaque `Data` — you own serialization (typically `Codable` via
`JSONEncoder`). That keeps the API `Sendable` and sidesteps `WCSession`'s
`[String: Any]` dictionaries.

### Which send path?

| Method | Delivery | Reachable required | Use for |
|---|---|---|---|
| `send` | immediate, with reply | ✅ | remote-controlling the counterpart live |
| `enqueue` | guaranteed, FIFO, background | ❌ | data that must arrive, eventually |
| `updateContext` | latest-only, background | ❌ | "current state" snapshots |
| `transferFile` | guaranteed, background | ❌ | workouts, exports, images |

---

## Connectors

| Type | Backed by | Use in |
|---|---|---|
| `SystemWatchConnector` | `WCSession.default` | the real app (iOS + watchOS) |
| `InMemoryWatchConnector` | in-memory actor | tests, previews, debug menus |

`WCSession` is a process-wide singleton — create **one** `SystemWatchConnector`
and share it. Call `activate()` once, early.

```swift
let connector = SystemWatchConnector()
await connector.activate()

// React to whatever the counterpart pushes.
Task {
    for await event in connector.events {
        switch event {
        case let .didReceiveMessage(data):  handleCommand(data)
        case let .didReceiveFile(url):      importWorkout(url)
        default:                            break
        }
    }
}

// Drive the counterpart live, falling back to guaranteed delivery.
do {
    let reply = try await connector.send(startWorkoutCommand)
} catch ConnectivityError.notReachable {
    try await connector.enqueue(startWorkoutCommand)
}
```

`events` is **single-consumer** — iterate it from exactly one long-lived task.

---

## Platform support

`WatchConnectivity` exists only on iOS and watchOS. `SystemWatchConnector`
is compiled in only under `#if canImport(WatchConnectivity)`; the protocol
and `InMemoryWatchConnector` are pure Swift and build everywhere. On a device
without pairing support, operations throw `ConnectivityError.unsupported`.

| | iOS | watchOS | macOS | tvOS | visionOS |
|---|---|---|---|---|---|
| `SystemWatchConnector` | ✅ | ✅ | ❌ | ❌ | ❌ |
| `InMemoryWatchConnector` | ✅ | ✅ | ✅ | ✅ | ✅ |

---

## Gotchas baked in

- **Reachability is required for `send`.** It throws
  `ConnectivityError.notReachable` when the counterpart is backgrounded —
  fall back to `enqueue`.
- **Received files are moved synchronously.** `WCSession` deletes the
  incoming file the moment its delegate returns; the connector moves it into
  a process-owned temp location before vending the URL on `events`.
- **The Simulator doesn't deliver `transferFile`** (or complication updates).
  Verify file transfers on paired devices.
- **Watch switching (iOS).** On `sessionDidDeactivate`, the connector
  re-activates automatically to follow the newly selected Apple Watch.

---

## Extension point: inbound request/reply

The scaffold delivers inbound interactive messages as
`ConnectivityEvent.didReceiveMessage` and immediately acknowledges the
`WCSession` reply handler with empty `Data`. Once your command vocabulary is
defined, wire real request→response handling into `SystemWatchConnector`'s
`session(_:didReceiveMessageData:replyHandler:)` delegate method.

---

## Testing

Never touch `SystemWatchConnector` in unit tests — it hits the real
`WCSession`. Inject `InMemoryWatchConnector`: assert on `sentMessages` /
`enqueuedUserInfo` / `contextUpdates` / `transferredFiles`, drive
`isReachable`, and replay inbound events with the `simulateIncoming*`
helpers.

```swift
let connector = InMemoryWatchConnector(isReachable: true, reply: { _ in ackData })
let reply = try await connector.send(command)
#expect(await connector.sentMessages == [command])

await connector.simulateIncomingMessage(pushData) // surfaces on `events`
```

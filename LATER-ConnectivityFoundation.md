# LATER — ConnectivityFoundation

Deferred work for `ConnectivityFoundation`. Pick up after the core scaffold.

## Inbound request/reply

The scaffold delivers inbound interactive messages as
`ConnectivityEvent.didReceiveMessage(Data)` and immediately acks the
`WCSession` reply handler with empty `Data`.

- [ ] Define a `Codable` command vocabulary (e.g. `WorkoutCommand`) so the
      watch can drive the phone and vice-versa with typed payloads.
- [ ] Wire real request → response handling into
      `SystemWatchConnector`'s `session(_:didReceiveMessageData:replyHandler:)`
      delegate method (decode command, produce a reply, call `replyHandler`).
      Likely needs a registered async handler on the connector.

## Possible follow-ups

- [ ] Multi-consumer `events` — today it's single-consumer. Add a broadcast
      layer only if more than one task needs to observe.
- [ ] Surface in-progress transfer handles (`WCSessionFileTransfer`,
      `WCSessionUserInfoTransfer`) if the app needs progress/cancel.
- [ ] Verify `transferFile` end-to-end on **paired devices** (the Simulator
      does not deliver it).

## Note (not this module)

- The Xcode test *runner* couldn't execute any test in this session — an
  unrelated existing test failed the same way. Re-check once the environment
  is healthy; the 5 `InMemoryWatchConnector` tests compile clean.

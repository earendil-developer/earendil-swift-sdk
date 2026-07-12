import Foundation
import Testing
@testable import ConnectivityFoundation

@Suite("InMemoryWatchConnector")
struct InMemoryWatchConnectorTests {

    @Test("activate flips the state to .activated")
    func activateFlipsState() async {
        let connector = InMemoryWatchConnector()
        #expect(await connector.activationState() == .notActivated)

        await connector.activate()
        #expect(await connector.activationState() == .activated)
    }

    @Test("send throws when the counterpart is unreachable")
    func sendThrowsWhenUnreachable() async {
        let connector = InMemoryWatchConnector(isReachable: false)
        await #expect(throws: ConnectivityError.notReachable) {
            _ = try await connector.send(Data([0x01]))
        }
        // The attempt is still recorded even though it failed.
        #expect(await connector.sentMessages == [Data([0x01])])
    }

    @Test("send returns the injected reply when reachable")
    func sendReturnsReply() async throws {
        let connector = InMemoryWatchConnector(
            isReachable: true,
            reply: { _ in Data([0xAA]) }
        )
        let reply = try await connector.send(Data([0x01]))
        #expect(reply == Data([0xAA]))
    }

    @Test("enqueue, context and file transfers are captured in order")
    func capturesOutboundTraffic() async throws {
        let connector = InMemoryWatchConnector(isReachable: true)
        try await connector.enqueue(Data([0x01]))
        try await connector.updateContext(Data([0x02]))
        try await connector.transferFile(URL(fileURLWithPath: "/tmp/run.gpx"), metadata: nil)

        #expect(await connector.enqueuedUserInfo == [Data([0x01])])
        #expect(await connector.contextUpdates == [Data([0x02])])
        #expect(await connector.transferredFiles == [URL(fileURLWithPath: "/tmp/run.gpx")])
    }

    @Test("simulated inbound events surface on the stream")
    func deliversInboundEvents() async {
        let connector = InMemoryWatchConnector()
        var iterator = connector.events.makeAsyncIterator()

        await connector.simulateIncomingMessage(Data([0x2A]))
        #expect(await iterator.next() == .didReceiveMessage(Data([0x2A])))

        await connector.setReachable(true)
        #expect(await iterator.next() == .reachabilityDidChange(true))
    }
}

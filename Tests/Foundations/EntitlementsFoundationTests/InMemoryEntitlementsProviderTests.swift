import Foundation
import Testing
@testable import EntitlementsFoundation

@Suite("InMemoryEntitlementsProvider")
struct InMemoryEntitlementsProviderTests {

    private enum Entitlement: String, EntitlementRepresentable {
        case pro
        case removeAds
        case earlyAccess
    }

    // MARK: - Reads

    @Test("unlisted entitlement reads as notEntitled")
    func unlistedReadsNotEntitled() async {
        let provider = InMemoryEntitlementsProvider<Entitlement>()
        #expect(await provider.status(of: .pro) == .notEntitled)
    }

    @Test("seeded entitlement reads back its stored status")
    func seededReadsBack() async {
        let expiry = Date(timeIntervalSince1970: 4_000_000_000)
        let provider = InMemoryEntitlementsProvider<Entitlement>(statuses: [
            .pro: .entitled(expiresAt: expiry),
            .removeAds: .entitled(expiresAt: nil)
        ])

        #expect(await provider.status(of: .pro) == .entitled(expiresAt: expiry))
        #expect(await provider.status(of: .removeAds) == .entitled(expiresAt: nil))
        #expect(await provider.status(of: .earlyAccess) == .notEntitled)
    }

    @Test("statuses(of:) batches reads and defaults unlisted to notEntitled")
    func batchReads() async {
        let provider = InMemoryEntitlementsProvider<Entitlement>(statuses: [
            .pro: .entitled(expiresAt: nil)
        ])

        let statuses = await provider.statuses(of: [.pro, .removeAds])
        #expect(statuses[.pro] == .entitled(expiresAt: nil))
        #expect(statuses[.removeAds] == .notEntitled)
        #expect(statuses.count == 2)
    }

    @Test("isActive convenience matches the status's flag")
    func isActiveConvenience() async {
        let provider = InMemoryEntitlementsProvider<Entitlement>(statuses: [
            .pro: .entitled(expiresAt: nil),
            .removeAds: .inGracePeriod(until: .now.addingTimeInterval(3600)),
            .earlyAccess: .notEntitled
        ])

        #expect(await provider.isActive(.pro))
        #expect(await provider.isActive(.removeAds))
        #expect(await provider.isActive(.earlyAccess) == false)
    }

    // MARK: - Mutation

    @Test("set overrides any current status")
    func setOverrides() async {
        let provider = InMemoryEntitlementsProvider<Entitlement>(statuses: [
            .pro: .notEntitled
        ])

        await provider.set(.entitled(expiresAt: nil), for: .pro)
        #expect(await provider.status(of: .pro) == .entitled(expiresAt: nil))
    }

    @Test("batch set applies every write")
    func batchSet() async {
        let provider = InMemoryEntitlementsProvider<Entitlement>()

        await provider.set([
            .pro: .entitled(expiresAt: nil),
            .removeAds: .inBillingRetry(until: .now.addingTimeInterval(86_400))
        ])

        #expect(await provider.status(of: .pro) == .entitled(expiresAt: nil))
        #expect(await provider.isActive(.removeAds))
    }

    @Test("clear resets one entitlement without touching others")
    func clearSingle() async {
        let provider = InMemoryEntitlementsProvider<Entitlement>(statuses: [
            .pro: .entitled(expiresAt: nil),
            .removeAds: .entitled(expiresAt: nil)
        ])

        await provider.clear(.pro)
        #expect(await provider.status(of: .pro) == .notEntitled)
        #expect(await provider.isActive(.removeAds))
    }

    // MARK: - Updates stream

    @Test("updates stream emits when set is called")
    func updatesEmitOnSet() async throws {
        let provider = InMemoryEntitlementsProvider<Entitlement>()
        let stream = provider.updates()

        // Give the actor a moment to register the continuation before we
        // fire the mutation — otherwise the first yield races registration.
        try await Task.sleep(nanoseconds: 10_000_000)

        await provider.set(.entitled(expiresAt: nil), for: .pro)

        var iterator = stream.makeAsyncIterator()
        let change = await iterator.next()
        #expect(change?.entitlement == .pro)
        #expect(change?.status == .entitled(expiresAt: nil))
    }

    @Test("updates stream emits when clear is called")
    func updatesEmitOnClear() async throws {
        let provider = InMemoryEntitlementsProvider<Entitlement>(statuses: [
            .pro: .entitled(expiresAt: nil)
        ])
        let stream = provider.updates()
        try await Task.sleep(nanoseconds: 10_000_000)

        await provider.clear(.pro)

        var iterator = stream.makeAsyncIterator()
        let change = await iterator.next()
        #expect(change?.entitlement == .pro)
        #expect(change?.status == .notEntitled)
    }
}

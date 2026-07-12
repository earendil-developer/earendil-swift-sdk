import Foundation
import Testing
@testable import EntitlementsFoundation

@Suite("EntitlementStatus")
struct EntitlementStatusTests {

    @Test("isActive is true for entitled, grace and retry")
    func isActive() {
        let inTheFuture = Date(timeIntervalSince1970: 4_000_000_000)

        #expect(EntitlementStatus.entitled(expiresAt: nil).isActive)
        #expect(EntitlementStatus.entitled(expiresAt: inTheFuture).isActive)
        #expect(EntitlementStatus.inGracePeriod(until: inTheFuture).isActive)
        #expect(EntitlementStatus.inBillingRetry(until: inTheFuture).isActive)

        #expect(EntitlementStatus.notEntitled.isActive == false)
    }

    @Test("expiresAt is exposed for time-boxed statuses only")
    func expiresAt() {
        let date = Date(timeIntervalSince1970: 4_000_000_000)

        #expect(EntitlementStatus.entitled(expiresAt: date).expiresAt == date)
        #expect(EntitlementStatus.entitled(expiresAt: nil).expiresAt == nil)
        #expect(EntitlementStatus.inGracePeriod(until: date).expiresAt == date)
        #expect(EntitlementStatus.inBillingRetry(until: date).expiresAt == date)
        #expect(EntitlementStatus.notEntitled.expiresAt == nil)
    }

    @Test("needsBillingAttention is true only for grace and retry")
    func needsBillingAttention() {
        let date = Date(timeIntervalSince1970: 4_000_000_000)

        #expect(EntitlementStatus.inGracePeriod(until: date).needsBillingAttention)
        #expect(EntitlementStatus.inBillingRetry(until: date).needsBillingAttention)

        #expect(EntitlementStatus.entitled(expiresAt: nil).needsBillingAttention == false)
        #expect(EntitlementStatus.notEntitled.needsBillingAttention == false)
    }

    @Test("Codable round-trips every case")
    func codableRoundtrip() throws {
        let date = Date(timeIntervalSince1970: 4_000_000_000)
        let cases: [EntitlementStatus] = [
            .notEntitled,
            .entitled(expiresAt: nil),
            .entitled(expiresAt: date),
            .inGracePeriod(until: date),
            .inBillingRetry(until: date)
        ]

        for status in cases {
            let data = try JSONEncoder().encode(status)
            let decoded = try JSONDecoder().decode(EntitlementStatus.self, from: data)
            #expect(decoded == status)
        }
    }
}

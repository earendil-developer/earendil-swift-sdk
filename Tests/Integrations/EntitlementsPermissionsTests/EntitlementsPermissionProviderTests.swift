import Foundation
import Testing
import EntitlementsFoundation
import PermissionsFoundation
@testable import EntitlementsPermissions

@Suite("EntitlementsPermissionProvider")
struct EntitlementsPermissionProviderTests {

    private enum Entitlement: String, EntitlementRepresentable {
        case pro
        case removeAds
    }

    @Test("active entitlement maps to granted")
    func activeMapsToGranted() async {
        let entitlements = InMemoryEntitlementsProvider<Entitlement>(statuses: [
            .pro: .entitled(expiresAt: nil)
        ])
        let adapter = EntitlementsPermissionProvider(entitlements)

        #expect(await adapter.status(of: .pro) == .granted)
    }

    @Test("grace and retry still map to granted — user retains access")
    func gracePeriodMapsToGranted() async {
        let future = Date.now.addingTimeInterval(3_600)
        let entitlements = InMemoryEntitlementsProvider<Entitlement>(statuses: [
            .pro: .inGracePeriod(until: future),
            .removeAds: .inBillingRetry(until: future)
        ])
        let adapter = EntitlementsPermissionProvider(entitlements)

        #expect(await adapter.status(of: .pro) == .granted)
        #expect(await adapter.status(of: .removeAds) == .granted)
    }

    @Test("missing entitlement maps to denied, not restricted")
    func missingMapsToDenied() async {
        let entitlements = InMemoryEntitlementsProvider<Entitlement>()
        let adapter = EntitlementsPermissionProvider(entitlements)

        #expect(await adapter.status(of: .pro) == .denied)
    }

    @Test("notEntitled maps to denied")
    func notEntitledMapsToDenied() async {
        let entitlements = InMemoryEntitlementsProvider<Entitlement>(statuses: [
            .pro: .notEntitled
        ])
        let adapter = EntitlementsPermissionProvider(entitlements)

        #expect(await adapter.status(of: .pro) == .denied)
    }

    @Test("request has no side effect — it just re-reads status")
    func requestIsPure() async {
        let entitlements = InMemoryEntitlementsProvider<Entitlement>()
        let adapter = EntitlementsPermissionProvider(entitlements)

        #expect(await adapter.request(.pro) == .denied)
        // Confirm nothing was mutated in the underlying store.
        #expect(await entitlements.status(of: .pro) == .notEntitled)
    }

    @Test("status reflects live changes to the underlying provider")
    func liveUpdates() async {
        let entitlements = InMemoryEntitlementsProvider<Entitlement>()
        let adapter = EntitlementsPermissionProvider(entitlements)

        #expect(await adapter.status(of: .pro) == .denied)

        await entitlements.set(.entitled(expiresAt: nil), for: .pro)
        #expect(await adapter.status(of: .pro) == .granted)

        await entitlements.clear(.pro)
        #expect(await adapter.status(of: .pro) == .denied)
    }
}

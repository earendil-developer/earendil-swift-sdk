import Foundation
import Testing
@testable import PermissionsFoundation

@Suite("InMemoryPermissionProvider")
struct InMemoryPermissionProviderTests {

    private enum Capability: Hashable, Sendable {
        case camera
        case mic
        case unknown
    }

    // MARK: - Reads

    @Test("unlisted kind reads as notDetermined")
    func unlistedIsNotDetermined() async {
        let provider = InMemoryPermissionProvider<Capability>()
        #expect(await provider.status(of: .unknown) == .notDetermined)
    }

    @Test("seeded kind reads back its stored status")
    func seededReadsBack() async {
        let provider = InMemoryPermissionProvider<Capability>(statuses: [
            .camera: .granted,
            .mic: .denied
        ])
        #expect(await provider.status(of: .camera) == .granted)
        #expect(await provider.status(of: .mic)    == .denied)
    }

    // MARK: - Request

    @Test("request on notDetermined applies the configured prompt result")
    func requestPromptsAndCommits() async {
        let provider = InMemoryPermissionProvider<Capability>(promptResult: .granted)

        let result = await provider.request(.camera)
        #expect(result == .granted)
        #expect(await provider.status(of: .camera) == .granted)
    }

    @Test("request on a terminal status returns unchanged")
    func requestPreservesTerminal() async {
        let provider = InMemoryPermissionProvider<Capability>(
            statuses: [.camera: .denied, .mic: .restricted],
            promptResult: .granted
        )

        #expect(await provider.request(.camera) == .denied)
        #expect(await provider.request(.mic)    == .restricted)
    }

    @Test("promptResult can be reconfigured at runtime")
    func promptResultIsMutable() async {
        let provider = InMemoryPermissionProvider<Capability>()
        await provider.setPromptResult(.denied)

        #expect(await provider.request(.camera) == .denied)
    }

    // MARK: - Mutation

    @Test("set overrides any current status, including terminal ones")
    func setOverrides() async {
        let provider = InMemoryPermissionProvider<Capability>(statuses: [.camera: .denied])
        await provider.set(.granted, for: .camera)

        #expect(await provider.status(of: .camera) == .granted)
    }

    @Test("reset clears every stored status")
    func resetClearsEverything() async {
        let provider = InMemoryPermissionProvider<Capability>(statuses: [
            .camera: .granted,
            .mic: .denied
        ])
        await provider.reset()

        #expect(await provider.status(of: .camera) == .notDetermined)
        #expect(await provider.status(of: .mic)    == .notDetermined)
    }
}

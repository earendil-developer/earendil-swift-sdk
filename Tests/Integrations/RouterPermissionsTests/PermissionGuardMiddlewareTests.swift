import Foundation
import Testing
import PermissionsFoundation
import RouterFoundation
@testable import RouterPermissions

@Suite("Permission guard middleware")
@MainActor
struct PermissionGuardMiddlewareTests {

    private enum TestRoute: RouteRepresentable {
        case home
        case scanner
        case storeLocator
    }

    private enum Capability: Hashable, Sendable {
        case camera
        case location
    }

    private struct Denial: Sendable, Equatable {
        let route: TestRoute
        let kind: Capability
        let status: PermissionStatus
    }

    private let requirement: @Sendable (TestRoute) -> Capability? = { route in
        switch route {
        case .home:         nil
        case .scanner:      .camera
        case .storeLocator: .location
        }
    }

    // MARK: - Blocked paths

    @Test("push of a gated route is blocked when the capability is denied")
    func blocksWhenDenied() async throws {
        let provider = InMemoryPermissionProvider<Capability>(statuses: [.camera: .denied])
        let denialRecorder = Recorder<Denial>()

        let middleware = PermissionGuardMiddleware<TestRoute, InMemoryPermissionProvider<Capability>>(
            provider: provider,
            requirement: requirement,
            onDenied: { route, kind, status in
                await denialRecorder.append(Denial(route: route, kind: kind, status: status))
            }
        )
        let router = Router<TestRoute>(middlewares: [middleware])

        await #expect(throws: RouterError.self) {
            try await router.push(.scanner)
        }

        #expect(router.stack.isEmpty)
        let denials = await denialRecorder.snapshot()
        #expect(denials.count == 1)
        #expect(denials.first?.route == .scanner)
        #expect(denials.first?.kind == .camera)
        #expect(denials.first?.status == .denied)
    }

    @Test("restricted capability blocks and preserves the status in the callback")
    func blocksWhenRestricted() async throws {
        let provider = InMemoryPermissionProvider<Capability>(statuses: [.camera: .restricted])
        let denialRecorder = Recorder<Denial>()

        let middleware = PermissionGuardMiddleware<TestRoute, InMemoryPermissionProvider<Capability>>(
            provider: provider,
            requirement: requirement,
            onDenied: { route, kind, status in
                await denialRecorder.append(Denial(route: route, kind: kind, status: status))
            }
        )
        let router = Router<TestRoute>(middlewares: [middleware])

        await #expect(throws: RouterError.self) {
            try await router.push(.scanner)
        }

        let denials = await denialRecorder.snapshot()
        #expect(denials.first?.status == .restricted)
    }

    // MARK: - Allowed paths

    @Test("push of a public route is never gated")
    func allowsPublicRoutes() async throws {
        let provider = InMemoryPermissionProvider<Capability>(promptResult: .denied)
        let middleware = PermissionGuardMiddleware<TestRoute, InMemoryPermissionProvider<Capability>>(
            provider: provider,
            requirement: requirement
        )
        let router = Router<TestRoute>(middlewares: [middleware])

        try await router.push(.home)
        #expect(router.stack == [.home])
    }

    @Test("granted capability lets the action through untouched")
    func allowsWhenGranted() async throws {
        let provider = InMemoryPermissionProvider<Capability>(statuses: [.camera: .granted])
        let middleware = PermissionGuardMiddleware<TestRoute, InMemoryPermissionProvider<Capability>>(
            provider: provider,
            requirement: requirement
        )
        let router = Router<TestRoute>(middlewares: [middleware])

        try await router.push(.scanner)
        #expect(router.stack == [.scanner])
    }

    // MARK: - Auto-request

    @Test("notDetermined prompts inline when autoRequest is true")
    func autoRequestPromptsInline() async throws {
        let provider = InMemoryPermissionProvider<Capability>(promptResult: .granted)
        let middleware = PermissionGuardMiddleware<TestRoute, InMemoryPermissionProvider<Capability>>(
            provider: provider,
            requirement: requirement,
            autoRequest: true
        )
        let router = Router<TestRoute>(middlewares: [middleware])

        try await router.push(.scanner)
        #expect(router.stack == [.scanner])
        #expect(await provider.status(of: .camera) == .granted)
    }

    @Test("notDetermined is treated as denial when autoRequest is false")
    func noAutoRequestBlocks() async throws {
        let provider = InMemoryPermissionProvider<Capability>(promptResult: .granted)
        let denialRecorder = Recorder<Denial>()

        let middleware = PermissionGuardMiddleware<TestRoute, InMemoryPermissionProvider<Capability>>(
            provider: provider,
            requirement: requirement,
            autoRequest: false,
            onDenied: { route, kind, status in
                await denialRecorder.append(Denial(route: route, kind: kind, status: status))
            }
        )
        let router = Router<TestRoute>(middlewares: [middleware])

        await #expect(throws: RouterError.self) {
            try await router.push(.scanner)
        }

        // Provider must NOT have been mutated — no prompt was issued.
        #expect(await provider.status(of: .camera) == .notDetermined)
        let denials = await denialRecorder.snapshot()
        #expect(denials.first?.status == .notDetermined)
    }

    // MARK: - Batch

    @Test("batch containing any gated route is blocked as a whole")
    func batchBlockedIfAnyGated() async throws {
        let provider = InMemoryPermissionProvider<Capability>(statuses: [.location: .denied])
        let middleware = PermissionGuardMiddleware<TestRoute, InMemoryPermissionProvider<Capability>>(
            provider: provider,
            requirement: requirement,
            autoRequest: false
        )
        let router = Router<TestRoute>(middlewares: [middleware])

        await #expect(throws: RouterError.self) {
            try await router.dispatch(.batch([.push(.home), .push(.storeLocator)]))
        }
        #expect(router.stack.isEmpty)
    }
}

// MARK: - Test helpers

private actor Recorder<Value: Sendable> {
    private var values: [Value] = []
    func append(_ value: Value) { values.append(value) }
    func snapshot() -> [Value] { values }
}

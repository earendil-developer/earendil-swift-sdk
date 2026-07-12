import Foundation
import Testing
@testable import ConcurrencyKernel

@Suite("Timeout")
struct TimeoutTests {

    @Test("returns the operation's result when it completes in time")
    func returnsResult() async throws {
        let result = try await withTimeout(.seconds(1)) {
            try await Task.sleep(for: .milliseconds(10))
            return "done"
        }
        #expect(result == "done")
    }

    @Test("throws TimeoutError when the deadline elapses first")
    func throwsOnDeadline() async throws {
        await #expect(throws: TimeoutError.self) {
            try await withTimeout(.milliseconds(30)) {
                try await Task.sleep(for: .seconds(2))
                return 0
            }
        }
    }

    @Test("propagates errors thrown by the operation")
    func propagatesErrors() async throws {
        struct Explosion: Error {}
        await #expect(throws: Explosion.self) {
            try await withTimeout(.seconds(1)) {
                throw Explosion()
            }
        }
    }
}

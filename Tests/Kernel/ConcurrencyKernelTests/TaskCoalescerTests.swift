import Foundation
import Testing
@testable import ConcurrencyKernel

@Suite("TaskCoalescer")
struct TaskCoalescerTests {

    @Test("N concurrent callers for the same key trigger the operation once")
    func coalescesConcurrentCallers() async throws {
        let coalescer = TaskCoalescer<String, Int>()
        let counter = ExecutionCounter()

        async let a = coalescer.value(for: "refresh") { await slowWork(counter: counter, returning: 1) }
        async let b = coalescer.value(for: "refresh") { await slowWork(counter: counter, returning: 2) }
        async let c = coalescer.value(for: "refresh") { await slowWork(counter: counter, returning: 3) }

        let results = try await [a, b, c]

        // All three saw the same value produced by the very first execution.
        #expect(Set(results).count == 1)
        #expect(await counter.count == 1)
    }

    @Test("different keys run independent operations")
    func differentKeysRunSeparately() async throws {
        let coalescer = TaskCoalescer<String, Int>()
        let counter = ExecutionCounter()

        async let a = coalescer.value(for: "a") { await slowWork(counter: counter, returning: 1) }
        async let b = coalescer.value(for: "b") { await slowWork(counter: counter, returning: 2) }

        _ = try await (a, b)
        #expect(await counter.count == 2)
    }

    @Test("a fresh call after completion re-runs the operation")
    func rerunsAfterCompletion() async throws {
        let coalescer = TaskCoalescer<String, Int>()
        let counter = ExecutionCounter()

        _ = try await coalescer.value(for: "k") { await slowWork(counter: counter, returning: 1) }
        _ = try await coalescer.value(for: "k") { await slowWork(counter: counter, returning: 2) }

        #expect(await counter.count == 2)
    }

    // MARK: - Helpers

    private func slowWork(counter: ExecutionCounter, returning value: Int) async -> Int {
        await counter.bump()
        try? await Task.sleep(for: .milliseconds(20))
        return value
    }
}

private actor ExecutionCounter {
    private(set) var count = 0
    func bump() { count += 1 }
}

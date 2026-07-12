import Foundation
import Testing
@testable import ConcurrencyKernel

@Suite("Retry")
struct RetryTests {

    private struct FakeError: Error, Equatable {}
    private struct NonRetriableError: Error, Equatable {}

    @Test("succeeds on the first attempt when the operation returns")
    func succeedsOnFirstAttempt() async throws {
        let counter = AttemptCounter()
        let result = try await retry(policy: .immediate(maxAttempts: 3)) {
            await counter.bump()
            return 42
        }
        #expect(result == 42)
        #expect(await counter.count == 1)
    }

    @Test("retries until the operation succeeds")
    func retriesUntilSuccess() async throws {
        let counter = AttemptCounter()
        let result = try await retry(policy: .immediate(maxAttempts: 5)) {
            let n = await counter.bump()
            if n < 3 { throw FakeError() }
            return n
        }
        #expect(result == 3)
        #expect(await counter.count == 3)
    }

    @Test("gives up after maxAttempts and rethrows the last error")
    func exhaustsAttempts() async throws {
        let counter = AttemptCounter()
        await #expect(throws: FakeError.self) {
            try await retry(policy: .immediate(maxAttempts: 3)) {
                await counter.bump()
                throw FakeError()
            }
        }
        #expect(await counter.count == 3)
    }

    @Test("shouldRetry predicate short-circuits non-retriable errors")
    func nonRetriableAborts() async throws {
        let counter = AttemptCounter()
        let policy = RetryPolicy(
            maxAttempts: 5,
            initialDelay: .zero,
            backoffMultiplier: 1.0,
            maxDelay: .zero,
            jitter: 0,
            shouldRetry: { !($0 is NonRetriableError) }
        )
        await #expect(throws: NonRetriableError.self) {
            try await retry(policy: policy) {
                await counter.bump()
                throw NonRetriableError()
            }
        }
        #expect(await counter.count == 1)
    }

    @Test("cancellation aborts immediately")
    func cancellationAborts() async throws {
        let task = Task {
            try await retry(policy: .exponential(maxAttempts: 5, initialDelay: .seconds(10))) {
                throw FakeError()
            }
        }
        task.cancel()
        await #expect(throws: (any Error).self) { try await task.value }
    }
}

// MARK: - Actor helper

private actor AttemptCounter {
    private(set) var count = 0
    @discardableResult func bump() -> Int {
        count += 1
        return count
    }
}

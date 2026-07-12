import Testing
@testable import DesignComponents

@Suite("AsyncContentTask.resolvedPhase")
struct AsyncContentTaskTests {

    private struct SampleError: Error {}

    // MARK: Success

    @Test("a succeeding operation resolves to .loaded with its value")
    func successResolvesToLoaded() async {
        let phase = await AsyncContentTask<[String], Never>.resolvedPhase {
            ["a", "b"]
        }
        #expect(phase?.value == ["a", "b"])
    }

    @Test("an empty result still resolves to .loaded, not a distinct phase")
    func emptyResultResolvesToLoaded() async {
        let phase = await AsyncContentTask<[String], Never>.resolvedPhase {
            []
        }
        #expect(phase?.value == [])
        #expect(phase?.error == nil)
    }

    // MARK: Failure

    @Test("a throwing operation resolves to .failed with its error")
    func throwResolvesToFailed() async {
        let phase = await AsyncContentTask<[String], Never>.resolvedPhase {
            throw SampleError()
        }
        #expect(phase?.error is SampleError)
    }

    // MARK: Cancellation

    @Test("a thrown CancellationError leaves the phase untouched (nil)")
    func cancellationErrorResolvesToNil() async {
        let phase = await AsyncContentTask<[String], Never>.resolvedPhase {
            throw CancellationError()
        }
        #expect(phase == nil)
    }

    @Test("a cancelled task produces no terminal phase")
    func cancelledTaskResolvesToNil() async {
        let task = Task {
            await AsyncContentTask<[String], Never>.resolvedPhase {
                try await Task.sleep(for: .seconds(10))
                return ["never"]
            }
        }
        task.cancel()
        let phase = await task.value
        #expect(phase == nil)
    }
}

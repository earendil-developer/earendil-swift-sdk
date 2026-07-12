import Testing
@testable import DesignComponents

@Suite("AsyncContentPhase")
struct AsyncContentPhaseTests {

    private struct SampleError: Error {}

    // MARK: isLoading

    @Test("isLoading is true only for .loading")
    func isLoadingOnlyForLoading() {
        #expect(AsyncContentPhase<[String]>.loading.isLoading)
        #expect(!AsyncContentPhase<[String]>.idle.isLoading)
        #expect(!AsyncContentPhase<[String]>.loaded(["x"]).isLoading)
        #expect(!AsyncContentPhase<[String]>.failed(SampleError()).isLoading)
    }

    // MARK: value

    @Test("value is non-nil only for .loaded")
    func valueOnlyForLoaded() {
        #expect(AsyncContentPhase.loaded(["x"]).value == ["x"])
        #expect(AsyncContentPhase<[String]>.idle.value == nil)
        #expect(AsyncContentPhase<[String]>.loading.value == nil)
        #expect(AsyncContentPhase<[String]>.failed(SampleError()).value == nil)
    }

    @Test("an empty loaded collection is still .loaded, not a distinct phase")
    func emptyCollectionStaysLoaded() {
        let phase = AsyncContentPhase<[String]>.loaded([])
        #expect(phase.value == [])
        #expect(!phase.isLoading)
        #expect(phase.error == nil)
    }

    // MARK: error

    @Test("error is non-nil only for .failed")
    func errorOnlyForFailed() {
        #expect(AsyncContentPhase<[String]>.failed(SampleError()).error is SampleError)
        #expect(AsyncContentPhase<[String]>.idle.error == nil)
        #expect(AsyncContentPhase<[String]>.loading.error == nil)
        #expect(AsyncContentPhase<[String]>.loaded(["x"]).error == nil)
    }
}

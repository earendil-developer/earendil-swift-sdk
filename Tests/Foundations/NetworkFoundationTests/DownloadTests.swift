import Foundation
import Testing
@testable import NetworkFoundation

struct DownloadProgressTests {

    @Test
    func fractionWithKnownTotal() {
        let progress = DownloadProgress(bytesReceived: 500, expectedBytes: 1000)
        #expect(progress.fraction == 0.5)
        #expect(progress.percentage == 50)
        #expect(progress.isDeterminate)
        #expect(!progress.isFinished)
    }

    @Test
    func fractionClampedTo1() {
        let progress = DownloadProgress(bytesReceived: 1200, expectedBytes: 1000)
        #expect(progress.fraction == 1.0)
        #expect(progress.percentage == 100)
        #expect(progress.isFinished)
    }

    @Test
    func nilTotalYieldsIndeterminate() {
        let progress = DownloadProgress(bytesReceived: 500, expectedBytes: nil)
        #expect(progress.fraction == nil)
        #expect(progress.percentage == nil)
        #expect(!progress.isDeterminate)
        #expect(!progress.isFinished)
    }

    @Test
    func zeroOrNegativeExpectedBytesAreNormalizedToNil() {
        let zero = DownloadProgress(bytesReceived: 100, expectedBytes: 0)
        #expect(zero.expectedBytes == nil)

        let negative = DownloadProgress(bytesReceived: 100, expectedBytes: -5)
        #expect(negative.expectedBytes == nil)
    }

    @Test
    func negativeBytesReceivedClampedToZero() {
        let progress = DownloadProgress(bytesReceived: -10, expectedBytes: 100)
        #expect(progress.bytesReceived == 0)
        #expect(progress.fraction == 0.0)
    }

    @Test
    func equalityHonorsBothFields() {
        let a = DownloadProgress(bytesReceived: 100, expectedBytes: 200)
        let b = DownloadProgress(bytesReceived: 100, expectedBytes: 200)
        let c = DownloadProgress(bytesReceived: 100, expectedBytes: nil)
        #expect(a == b)
        #expect(a != c)
    }
}

struct RESTClientDownloadTests {

    /// Streaming client that yields a preconfigured `NetworkResponse` and
    /// synthesises three progress events (0%, 50%, 100%).
    actor FakeStreamingClient: StreamingNetworkClient {

        let response: NetworkResponse
        private var seenRequest: URLRequest?

        init(response: NetworkResponse) {
            self.response = response
        }

        var lastRequest: URLRequest? { seenRequest }

        nonisolated func send(_ request: URLRequest) async throws -> NetworkResponse {
            try await record(request: request)
            return response
        }

        nonisolated func download(
            _ request: URLRequest,
            onProgress: @Sendable @escaping (DownloadProgress) -> Void
        ) async throws -> NetworkResponse {
            try await record(request: request)
            let total = Int64(response.data.count)
            onProgress(DownloadProgress(bytesReceived: 0, expectedBytes: total))
            onProgress(DownloadProgress(bytesReceived: total / 2, expectedBytes: total))
            onProgress(DownloadProgress(bytesReceived: total, expectedBytes: total))
            return response
        }

        nonisolated func downloadToFile(
            _ request: URLRequest,
            destination: URL,
            onProgress: @Sendable @escaping (DownloadProgress) -> Void
        ) async throws -> NetworkResponse {
            try await record(request: request)
            let total = Int64(response.data.count)
            try response.data.write(to: destination)
            onProgress(DownloadProgress(bytesReceived: total, expectedBytes: total))
            return NetworkResponse(
                data: Data(),
                statusCode: response.statusCode,
                headers: response.headers,
                url: response.url
            )
        }

        private func record(request: URLRequest) {
            seenRequest = request
        }
    }

    @Test
    func inMemoryDownloadEmitsProgressAndReturnsData() async throws {
        let payload = Data(repeating: 0xAB, count: 4096)
        let stub = FakeStreamingClient(
            response: NetworkResponse(data: payload, statusCode: 200)
        )
        let client = RESTClient(
            configuration: NetworkConfiguration(baseURL: URL(string: "https://cdn")!),
            networkClient: stub,
            logger: NoopNetworkLogger()
        )

        let updates = ThreadSafeBox<[DownloadProgress]>([])
        let received = try await client.download(
            Endpoint(path: "/big.bin"),
            onProgress: { progress in updates.mutate { $0.append(progress) } }
        )

        #expect(received == payload)
        let history = updates.value
        #expect(history.count == 3)
        #expect(history.last?.isFinished == true)
        #expect(history.last?.percentage == 100)
    }

    @Test
    func downloadToFileWritesToDisk() async throws {
        let payload = Data(repeating: 0xFF, count: 2048)
        let stub = FakeStreamingClient(
            response: NetworkResponse(data: payload, statusCode: 200)
        )
        let client = RESTClient(
            configuration: NetworkConfiguration(baseURL: URL(string: "https://cdn")!),
            networkClient: stub,
            logger: NoopNetworkLogger()
        )

        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("network-foundation-\(UUID().uuidString).bin")
        defer { try? FileManager.default.removeItem(at: destination) }

        try await client.downloadToFile(
            Endpoint(path: "/big.bin"),
            destination: destination,
            onProgress: { _ in }
        )

        let onDisk = try Data(contentsOf: destination)
        #expect(onDisk == payload)
    }

    @Test
    func downloadFailsGracefullyWhenClientDoesNotStream() async throws {
        let plain = PlainNetworkClient(response: NetworkResponse(data: Data(), statusCode: 200))
        let client = RESTClient(
            configuration: NetworkConfiguration(baseURL: URL(string: "https://cdn")!),
            networkClient: plain,
            logger: NoopNetworkLogger()
        )

        do {
            _ = try await client.download(
                Endpoint(path: "/big.bin"),
                onProgress: { _ in }
            )
            Issue.record("Expected invalidRequest error")
        } catch NetworkFoundationError.invalidRequest {
            // ok
        }
    }

    @Test
    func nonSuccessResponseIsMappedToAPIError() async throws {
        let errorPayload = Data("Not Found".utf8)
        let stub = FakeStreamingClient(
            response: NetworkResponse(data: errorPayload, statusCode: 404)
        )
        let client = RESTClient(
            configuration: NetworkConfiguration(baseURL: URL(string: "https://cdn")!),
            networkClient: stub,
            logger: NoopNetworkLogger()
        )

        do {
            _ = try await client.download(Endpoint(path: "/missing"), onProgress: { _ in })
            Issue.record("Expected .api error")
        } catch let error as NetworkFoundationError {
            #expect(error.apiError?.statusCode == 404)
        }
    }
}

// MARK: - Helpers

/// Plain non-streaming client used to verify the download extension refuses
/// to run without a `StreamingNetworkClient`.
private struct PlainNetworkClient: NetworkClient {
    let response: NetworkResponse
    func send(_ request: URLRequest) async throws -> NetworkResponse { response }
}

/// Minimal thread-safe box so tests can accumulate progress events from the
/// non-isolated progress callback.
final class ThreadSafeBox<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: Value

    init(_ value: Value) { self._value = value }

    var value: Value {
        lock.lock(); defer { lock.unlock() }
        return _value
    }

    func mutate(_ transform: (inout Value) -> Void) {
        lock.lock()
        transform(&_value)
        lock.unlock()
    }
}

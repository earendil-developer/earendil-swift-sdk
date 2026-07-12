import Foundation
import Testing
@testable import NetworkFoundation

struct UploadProgressTests {

    @Test
    func fractionWithKnownTotal() {
        let progress = UploadProgress(bytesSent: 250, expectedBytes: 1000)
        #expect(progress.fraction == 0.25)
        #expect(progress.percentage == 25)
        #expect(progress.isDeterminate)
        #expect(!progress.isFinished)
    }

    @Test
    func percentageReaches100OnCompletion() {
        let progress = UploadProgress(bytesSent: 1000, expectedBytes: 1000)
        #expect(progress.percentage == 100)
        #expect(progress.isFinished)
    }

    @Test
    func nilTotalYieldsIndeterminate() {
        let progress = UploadProgress(bytesSent: 500, expectedBytes: nil)
        #expect(progress.fraction == nil)
        #expect(progress.percentage == nil)
    }

    @Test
    func normalizesInvalidExpectedBytesToNil() {
        #expect(UploadProgress(bytesSent: 100, expectedBytes: 0).expectedBytes == nil)
        #expect(UploadProgress(bytesSent: 100, expectedBytes: -10).expectedBytes == nil)
    }
}

struct MultipartFormDataTests {

    @Test
    func contentTypeIncludesBoundary() {
        let form = MultipartFormData(boundary: "TESTBOUNDARY")
        #expect(form.contentType == "multipart/form-data; boundary=TESTBOUNDARY")
    }

    @Test
    func encodesSingleField() throws {
        var form = MultipartFormData(boundary: "BND")
        form.addField(name: "title", value: "Hello")
        let expected = "--BND\r\nContent-Disposition: form-data; name=\"title\"\r\n\r\nHello\r\n--BND--\r\n"
        let encoded = try #require(String(data: form.encoded(), encoding: .utf8))
        #expect(encoded == expected)
    }

    @Test
    func encodesFilePart() throws {
        var form = MultipartFormData(boundary: "BND")
        form.addFile(
            name: "avatar",
            filename: "me.png",
            contentType: "image/png",
            data: Data([0x89, 0x50])
        )
        let raw = form.encoded()
        // Use ISO Latin-1 so the binary payload doesn't fail UTF-8 decoding.
        let string = try #require(String(data: raw, encoding: .isoLatin1))
        #expect(string.contains("--BND"))
        #expect(string.contains("Content-Disposition: form-data; name=\"avatar\"; filename=\"me.png\""))
        #expect(string.contains("Content-Type: image/png"))
        #expect(string.hasSuffix("--BND--\r\n"))
    }

    @Test
    func multipleFieldsInsertionOrder() throws {
        var form = MultipartFormData(boundary: "BND")
        form.addField(name: "a", value: "1")
        form.addField(name: "b", value: "2")
        form.addField(name: "c", value: "3")
        let string = try #require(String(data: form.encoded(), encoding: .utf8))
        // fields should appear in insertion order
        let aRange = string.range(of: "name=\"a\"")!
        let bRange = string.range(of: "name=\"b\"")!
        let cRange = string.range(of: "name=\"c\"")!
        #expect(aRange.lowerBound < bRange.lowerBound)
        #expect(bRange.lowerBound < cRange.lowerBound)
    }

    @Test
    func requestBodyMultipartCarriesContentType() {
        let form = MultipartFormData(boundary: "BND")
        let body = RequestBody.multipart(form)
        #expect(body.contentType == "multipart/form-data; boundary=BND")
    }
}

struct RESTClientUploadTests {

    /// Fake uploading client that records the request + payload and returns
    /// a preconfigured response, synthesising two progress events.
    actor FakeUploadingClient: UploadingNetworkClient {

        let response: NetworkResponse
        private(set) var lastRequest: URLRequest?
        private(set) var lastPayload: Data?
        private(set) var lastFileURL: URL?

        init(response: NetworkResponse) { self.response = response }

        nonisolated func send(_ request: URLRequest) async throws -> NetworkResponse {
            try await store(request: request, payload: nil, fileURL: nil)
            return response
        }

        nonisolated func upload(
            _ request: URLRequest,
            from data: Data,
            onProgress: @Sendable @escaping (UploadProgress) -> Void
        ) async throws -> NetworkResponse {
            try await store(request: request, payload: data, fileURL: nil)
            let total = Int64(data.count)
            onProgress(UploadProgress(bytesSent: 0, expectedBytes: total))
            onProgress(UploadProgress(bytesSent: total, expectedBytes: total))
            return response
        }

        nonisolated func upload(
            _ request: URLRequest,
            fromFile fileURL: URL,
            onProgress: @Sendable @escaping (UploadProgress) -> Void
        ) async throws -> NetworkResponse {
            try await store(request: request, payload: nil, fileURL: fileURL)
            let total = try? Int64(Data(contentsOf: fileURL).count)
            onProgress(UploadProgress(bytesSent: total ?? 0, expectedBytes: total))
            return response
        }

        private func store(request: URLRequest, payload: Data?, fileURL: URL?) {
            lastRequest = request
            lastPayload = payload
            lastFileURL = fileURL
        }
    }

    struct EchoResponse: Codable, Sendable, Equatable { let ok: Bool }

    private func makeClient(_ stub: FakeUploadingClient) -> RESTClient {
        RESTClient(
            configuration: NetworkConfiguration(baseURL: URL(string: "https://api")!),
            networkClient: stub,
            logger: NoopNetworkLogger()
        )
    }

    @Test
    func encodableUploadEmitsProgressAndDecodes() async throws {
        struct Body: Codable, Sendable { let title: String }

        let stub = FakeUploadingClient(
            response: NetworkResponse(
                data: try JSONEncoder().encode(EchoResponse(ok: true)),
                statusCode: 200
            )
        )
        let client = makeClient(stub)

        let updates = ProgressBox<UploadProgress>()
        let result: EchoResponse = try await client.upload(
            Endpoint(path: "/photos", method: .post),
            body: Body(title: "hello"),
            onProgress: { updates.append($0) }
        )
        #expect(result.ok)

        let request = try #require(await stub.lastRequest)
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        #expect(updates.value.last?.isFinished == true)
    }

    @Test
    func multipartUploadCarriesFormBody() async throws {
        let stub = FakeUploadingClient(
            response: NetworkResponse(
                data: try JSONEncoder().encode(EchoResponse(ok: true)),
                statusCode: 200
            )
        )
        let client = makeClient(stub)

        var form = MultipartFormData(boundary: "BND")
        form.addField(name: "title", value: "Ada")
        form.addFile(name: "avatar", filename: "a.bin", contentType: "application/octet-stream", data: Data([0x00, 0x01]))

        let result: EchoResponse = try await client.upload(
            Endpoint(path: "/photos", method: .post),
            multipart: form,
            onProgress: { _ in }
        )
        #expect(result.ok)

        let request = try #require(await stub.lastRequest)
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "multipart/form-data; boundary=BND")

        let payload = try #require(await stub.lastPayload)
        let string = try #require(String(data: payload, encoding: .utf8))
        #expect(string.contains("name=\"title\""))
        #expect(string.contains("name=\"avatar\""))
    }

    @Test
    func fileUploadPassesFileURLDown() async throws {
        // Write a small file to the tmp directory and upload from there.
        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("upload-\(UUID().uuidString).bin")
        try Data(repeating: 0x42, count: 128).write(to: fileURL)
        defer { try? FileManager.default.removeItem(at: fileURL) }

        let stub = FakeUploadingClient(
            response: NetworkResponse(
                data: try JSONEncoder().encode(EchoResponse(ok: true)),
                statusCode: 201
            )
        )
        let client = makeClient(stub)

        _ = try await client.upload(
            Endpoint(path: "/blobs", method: .put),
            fromFile: fileURL,
            contentType: "application/octet-stream",
            as: EchoResponse.self
        )

        let seenFile = try #require(await stub.lastFileURL)
        #expect(seenFile == fileURL)

        let request = try #require(await stub.lastRequest)
        #expect(request.httpMethod == "PUT")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/octet-stream")
    }

    @Test
    func failsGracefullyWhenClientDoesNotUpload() async throws {
        // Provide a plain client that doesn't conform to UploadingNetworkClient.
        struct Plain: NetworkClient {
            func send(_ request: URLRequest) async throws -> NetworkResponse {
                NetworkResponse(data: Data(), statusCode: 200)
            }
        }
        let client = RESTClient(
            configuration: NetworkConfiguration(baseURL: URL(string: "https://api")!),
            networkClient: Plain(),
            logger: NoopNetworkLogger()
        )

        do {
            _ = try await client.upload(
                Endpoint(path: "/x", method: .post),
                multipart: MultipartFormData(),
                onProgress: { _ in },
                as: EchoResponse.self
            )
            Issue.record("Expected invalidRequest error")
        } catch NetworkFoundationError.invalidRequest {
            // ok
        }
    }

    @Test
    func nonSuccessResponseMapsToAPIError() async throws {
        let stub = FakeUploadingClient(
            response: NetworkResponse(data: Data("boom".utf8), statusCode: 400)
        )
        let client = makeClient(stub)

        do {
            let _: EchoResponse = try await client.upload(
                Endpoint(path: "/x", method: .post),
                multipart: MultipartFormData(),
                onProgress: { _ in }
            )
            Issue.record("Expected .api error")
        } catch let error as NetworkFoundationError {
            #expect(error.apiError?.statusCode == 400)
        }
    }
}

/// Non-generic-constrained box for tests — mirrors ThreadSafeBox but with an
/// array-specific convenience.
final class ProgressBox<Element: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var items: [Element] = []

    func append(_ item: Element) {
        lock.lock(); defer { lock.unlock() }
        items.append(item)
    }

    var value: [Element] {
        lock.lock(); defer { lock.unlock() }
        return items
    }
}

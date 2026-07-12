import Foundation
import Testing
@testable import NetworkFoundation

struct APIErrorTests {

    @Test
    func statusHelpers() {
        let notFound = APIError(statusCode: 404)
        #expect(notFound.isNotFound)
        #expect(notFound.isClientError)
        #expect(!notFound.isServerError)

        let unauthorized = APIError(statusCode: 401)
        #expect(unauthorized.isUnauthorized)

        let forbidden = APIError(statusCode: 403)
        #expect(forbidden.isForbidden)

        let boom = APIError(statusCode: 502)
        #expect(boom.isServerError)
    }

    @Test
    func decodeThrowsWhenNoBody() throws {
        let error = APIError(statusCode: 500, data: nil)
        struct Body: Decodable {}
        do {
            _ = try error.decode(as: Body.self)
            Issue.record("Expected decoding failure")
        } catch NetworkFoundationError.decoding {
            // ok
        }
    }

    @Test
    func decodeReturnsTypedBody() throws {
        struct Body: Codable, Equatable { let code: String }
        let payload = try JSONEncoder().encode(Body(code: "boom"))
        let error = APIError(statusCode: 400, data: payload)
        let decoded = try error.decode(as: Body.self)
        #expect(decoded == Body(code: "boom"))
    }

    @Test
    func networkFoundationErrorConvenienceAccessors() {
        let apiError = APIError(statusCode: 418, message: "teapot")
        let wrapped = NetworkFoundationError.api(apiError)
        #expect(wrapped.apiError?.statusCode == 418)
        #expect(wrapped.statusCode == 418)

        let transport = NetworkFoundationError.transport(underlying: URLError(.notConnectedToInternet))
        #expect(transport.apiError == nil)
        #expect(transport.statusCode == nil)
    }
}

struct HTTPMethodTests {

    @Test
    func stringLiteralUppercases() {
        let method: HTTPMethod = "post"
        #expect(method.rawValue == "POST")
        #expect(method == .post)
    }

    @Test
    func idempotencyAndSafety() {
        #expect(HTTPMethod.get.isIdempotent)
        #expect(HTTPMethod.get.isSafe)
        #expect(HTTPMethod.put.isIdempotent)
        #expect(!HTTPMethod.put.isSafe)
        #expect(!HTTPMethod.post.isIdempotent)
        #expect(!HTTPMethod.patch.isIdempotent)
    }
}

struct RequestBodyTests {

    struct Payload: Encodable { let hello: String }

    @Test
    func jsonBodyEncodesAndAdvertisesContentType() throws {
        let body = try RequestBody.json(Payload(hello: "world"))
        #expect(body.contentType == "application/json")
        let json = try #require(String(data: body.data, encoding: .utf8))
        #expect(json.contains("hello"))
    }

    @Test
    func urlEncodedBody() throws {
        let body = try RequestBody.urlEncoded(["a": "1", "b": "hello world"])
        #expect(body.contentType.hasPrefix("application/x-www-form-urlencoded"))
        let string = try #require(String(data: body.data, encoding: .utf8))
        #expect(string.contains("hello%20world") || string.contains("hello+world"))
    }

    @Test
    func textBody() {
        let body = RequestBody.text("plain")
        #expect(body.contentType.hasPrefix("text/plain"))
        #expect(body.data == Data("plain".utf8))
    }
}

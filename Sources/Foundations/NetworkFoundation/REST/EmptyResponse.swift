import Foundation

/// Placeholder response type for endpoints that return no body (e.g. `204 No
/// Content`).
///
/// ```swift
/// _ = try await client.send(
///     Endpoint(path: "/sessions/\(id)", method: .delete),
///     as: EmptyResponse.self
/// )
/// ```
public struct EmptyResponse: Decodable, Sendable, Equatable {
    public init() {}

    public init(from decoder: Decoder) throws {
        // Accept any input: empty data, empty JSON object, or `null`.
        self.init()
    }
}

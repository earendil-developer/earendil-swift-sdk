import Foundation

/// A credential describes **how** a request should be authenticated and
/// carries the secret material required to apply it.
///
/// Six conventional schemes are supported out of the box:
///
/// | Case | Applied as |
/// |------|-----------|
/// | ``bearer(_:)`` | `Authorization: Bearer <token>` |
/// | ``token(_:)`` | `Authorization: Token <token>` |
/// | ``basic(username:password:)`` | `Authorization: Basic <base64(user:pass)>` |
/// | ``custom(scheme:token:)`` | `Authorization: <scheme> <token>` — for `OAuth`, `SSWS`, `Hawk`, … |
/// | ``apiKeyHeader(field:value:)`` | `<field>: <value>` — custom header |
/// | ``apiKeyQuery(name:value:)`` | `?<name>=<value>` — query parameter |
///
/// Use the factories rather than raw enum construction — they document
/// intent at call sites and keep the type stable if the internals evolve.
public enum Credential: Sendable, Equatable {

    /// `Authorization: Bearer <token>` — most common with JWT / OAuth 2.0.
    case bearer(String)

    /// `Authorization: Token <token>` — used by GitHub, Django REST framework,
    /// and other "old style" APIs.
    case token(String)

    /// `Authorization: Basic <base64(username:password)>` — RFC 7617.
    case basic(username: String, password: String)

    /// `Authorization: <scheme> <token>` for any non-standard scheme label
    /// (e.g. `SSWS` for Okta, `OAuth` for legacy OAuth 1.0a header injection,
    /// `Hawk`, `AWS4-HMAC-SHA256`, …).
    case custom(scheme: String, token: String)

    /// A custom header carrying the credential — `<field>: <value>`. Typical
    /// examples: `X-API-Key`, `X-Auth-Token`, `apikey`.
    case apiKeyHeader(field: String, value: String)

    /// A query-string API key — `?<name>=<value>`. Rare, but some public APIs
    /// (e.g. Google Maps) require it.
    case apiKeyQuery(name: String, value: String)

    /// Apply the credential to the given request. Returns a mutated copy.
    ///
    /// Header-carrying variants overwrite any previously-set value at that
    /// field. The query variant appends to the existing query string.
    public func apply(to request: URLRequest) -> URLRequest {
        var request = request
        switch self {
        case .bearer(let token):
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        case .token(let token):
            request.setValue("Token \(token)", forHTTPHeaderField: "Authorization")

        case .basic(let username, let password):
            let joined = "\(username):\(password)"
            let encoded = Data(joined.utf8).base64EncodedString()
            request.setValue("Basic \(encoded)", forHTTPHeaderField: "Authorization")

        case .custom(let scheme, let token):
            request.setValue("\(scheme) \(token)", forHTTPHeaderField: "Authorization")

        case .apiKeyHeader(let field, let value):
            request.setValue(value, forHTTPHeaderField: field)

        case .apiKeyQuery(let name, let value):
            guard let url = request.url,
                  var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
                return request
            }
            var items = components.queryItems ?? []
            items.append(URLQueryItem(name: name, value: value))
            components.queryItems = items
            if let updated = components.url {
                request.url = updated
            }
        }
        return request
    }
}

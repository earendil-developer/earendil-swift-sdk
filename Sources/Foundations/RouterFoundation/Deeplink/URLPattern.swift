import Foundation

/// A minimal path pattern matcher for deep-link resolvers.
///
/// Patterns use `:name` placeholders for capture groups and `*` as a wildcard.
/// Query parameters are exposed alongside path captures. This is intentionally
/// lightweight — apps needing richer routing (regex, optional segments) should
/// implement their own ``DeeplinkResolver``.
///
/// ```swift
/// let pattern = URLPattern("/profile/:userID/photos/:photoID")
/// if let match = pattern.match(url) {
///     let userID = match.parameter("userID")     // "42"
///     let photoID = match.parameter("photoID")   // "abc"
///     let filter  = match.query("filter")        // ?filter=favorites
/// }
/// ```
public struct URLPattern: Sendable, Hashable {

    public let template: String
    private let segments: [Segment]

    public init(_ template: String) {
        self.template = template
        self.segments = Self.parse(template)
    }

    public func match(_ url: URL) -> Match? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return nil
        }

        let pathSegments = components.path
            .split(separator: "/", omittingEmptySubsequences: true)
            .map(String.init)

        guard pathSegments.count == segments.count else { return nil }

        var parameters: [String: String] = [:]
        for (segment, actual) in zip(segments, pathSegments) {
            switch segment {
            case .literal(let value):
                guard value == actual else { return nil }
            case .parameter(let name):
                parameters[name] = actual
            case .wildcard:
                continue
            }
        }

        var query: [String: String] = [:]
        for item in components.queryItems ?? [] {
            query[item.name] = item.value ?? ""
        }

        return Match(host: components.host, parameters: parameters, query: query)
    }

    /// A successful pattern resolution.
    public struct Match: Sendable, Hashable {
        public let host: String?
        public let parameters: [String: String]
        public let query: [String: String]

        public func parameter(_ name: String) -> String? { parameters[name] }
        public func query(_ name: String) -> String? { query[name] }
    }

    // MARK: - Parsing

    private enum Segment: Sendable, Hashable {
        case literal(String)
        case parameter(String)
        case wildcard
    }

    private static func parse(_ template: String) -> [Segment] {
        template
            .split(separator: "/", omittingEmptySubsequences: true)
            .map { chunk in
                if chunk == "*" {
                    return .wildcard
                } else if chunk.hasPrefix(":") {
                    return .parameter(String(chunk.dropFirst()))
                } else {
                    return .literal(String(chunk))
                }
            }
    }
}

import Foundation
import LoggingKernel

/// Parses a design-foundation JSON payload into a strongly-typed
/// ``DesignThemeCollection``.
///
/// Each JSON file describes **one** theme family with one or more color-scheme
/// variants:
///
/// ```json
/// {
///   "schemaVersion": 1,
///   "id": "aura",
///   "name": "Aura",
///   "variants": {
///     "light": { ... },
///     "dark":  { ... }
///   }
/// }
/// ```
///
/// Every token section is optional: a variant that omits `spacing` (or omits
/// individual keys within it) falls back to that section's ``DesignTokenSection/default``.
/// This lets a client ship a partial theme — only the tokens their designers
/// actually provided — without the parse failing.
///
/// Typical usage from a client app:
///
/// ```swift
/// let url = Bundle.main.url(forResource: "AppTheme", withExtension: "json")!
/// let collection = try ThemeParser().parse(url: url)
/// let theme = collection.theme(for: .light)
/// ```
public struct ThemeParser: Sendable {

    private let decoder: JSONDecoder
    private let logger: Logger

    public init(decoder: JSONDecoder = JSONDecoder(), logger: Logger = Logger(label: "DesignFoundation")) {
        self.decoder = decoder
        self.logger = logger
    }

    /// Parse a JSON payload from raw `Data`. Any `{path.to.primitive}` string
    /// references are resolved against the file's `primitives` block before
    /// decoding.
    public func parse(data: Data) throws -> DesignThemeCollection {
        let resolved = try AliasResolver.resolve(data)

        let file: ThemeFile
        do {
            file = try decoder.decode(ThemeFile.self, from: resolved)
        } catch let error as DesignFoundationError {
            // Token-level errors (invalid hex, bad neutral key…) already carry
            // a precise diagnostic — surface them unchanged.
            throw error
        } catch let error as DecodingError {
            logger.error("failed to decode theme JSON", metadata: ["error": String(describing: error)])
            throw DesignFoundationError.invalidJSON(reason: describe(error))
        } catch {
            logger.error("failed to decode theme JSON", metadata: ["error": String(describing: error)])
            throw DesignFoundationError.invalidJSON(reason: error.localizedDescription)
        }

        let light = file.variants.light?.stamping(id: "\(file.id).light", name: file.name, colorScheme: .light)
        let dark = file.variants.dark?.stamping(id: "\(file.id).dark", name: file.name, colorScheme: .dark)

        guard light != nil || dark != nil else {
            throw DesignFoundationError.missingToken(path: "variants")
        }

        let collection = DesignThemeCollection(
            id: file.id,
            name: file.name,
            description: file.description,
            previewSwatches: file.previewSwatches ?? [],
            light: light,
            dark: dark
        )
        try ThemeValidator().validate(collection)
        return collection
    }

    /// Parse a JSON payload from an on-disk URL.
    public func parse(url: URL) throws -> DesignThemeCollection {
        do {
            let data = try Data(contentsOf: url)
            return try parse(data: data)
        } catch let error as DesignFoundationError {
            throw error
        } catch {
            throw DesignFoundationError.resourceNotFound(name: url.lastPathComponent)
        }
    }

    /// Parse a JSON payload from a UTF-8 string.
    public func parse(jsonString: String) throws -> DesignThemeCollection {
        guard let data = jsonString.data(using: .utf8) else {
            throw DesignFoundationError.invalidJSON(reason: "Payload is not valid UTF-8.")
        }
        return try parse(data: data)
    }

    /// Parse a JSON payload located inside a specific `Bundle`. Use this to
    /// load a theme shipped by the client app.
    public func parse(resource name: String, extension ext: String = "json", in bundle: Bundle) throws -> DesignThemeCollection {
        guard let url = bundle.url(forResource: name, withExtension: ext) else {
            throw DesignFoundationError.resourceNotFound(name: "\(name).\(ext)")
        }
        return try parse(url: url)
    }

    /// Parse the ``default-theme.json`` shipped with `DesignFoundation`.
    ///
    /// Useful as a bootstrap or fallback when a client hasn't yet supplied its
    /// own theme file.
    public func parseBundledDefault() throws -> DesignThemeCollection {
        guard let url = Bundle.module.url(forResource: "default-theme", withExtension: "json") else {
            throw DesignFoundationError.resourceNotFound(name: "default-theme.json")
        }
        return try parse(url: url)
    }

    private func describe(_ error: DecodingError) -> String {
        switch error {
        case .keyNotFound(let key, let ctx):
            return "Missing key '\(key.stringValue)' at \(pathString(ctx.codingPath))."
        case .typeMismatch(let type, let ctx):
            return "Type mismatch — expected \(type) at \(pathString(ctx.codingPath))."
        case .valueNotFound(let type, let ctx):
            return "Missing value of type \(type) at \(pathString(ctx.codingPath))."
        case .dataCorrupted(let ctx):
            return "Corrupted data at \(pathString(ctx.codingPath)): \(ctx.debugDescription)"
        @unknown default:
            return error.localizedDescription
        }
    }

    private func pathString(_ path: [CodingKey]) -> String {
        path.map(\.stringValue).joined(separator: ".")
    }
}

// MARK: - File envelope

/// The top-level shape of a design-foundation JSON payload: theme identity plus
/// one or more color-scheme variants. Each variant decodes straight into a
/// ``DesignTheme`` (with per-section fallback); identity is stamped in by the
/// parser afterwards.
private struct ThemeFile: Decodable {
    let id: String
    let name: String
    let description: String?
    let previewSwatches: [ColorToken]?
    let variants: Variants

    struct Variants: Decodable {
        let light: DesignTheme?
        let dark: DesignTheme?
    }
}

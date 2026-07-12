import Foundation

/// Resolves DTCG-style `{path.to.token}` references before decoding.
///
/// A JSON file may declare a top-level `primitives` block with raw values that
/// downstream fields can reference by string alias. This decouples primitive
/// values (raw hex, raw scalars) from semantic tokens (roles, spacing scale).
/// Change a primitive once and every referring token updates.
///
/// ```json
/// {
///   "schemaVersion": 1,
///   "id": "my-theme",
///   "name": "My Theme",
///   "primitives": {
///     "colors": { "brand-500": "#0066FF" },
///     "spacing": { "step-4": 16 }
///   },
///   "variants": {
///     "light": {
///       "colors": { "brand": { "solid": "{colors.brand-500}" } },
///       "spacing": { "md": "{spacing.step-4}" }
///     }
///   }
/// }
/// ```
///
/// Aliases may chain (a primitive may itself alias another). Cycles are
/// detected during resolution and surface as ``DesignFoundationError/invalidValue``.
enum AliasResolver {

    /// Walks `data` (a JSON payload), substitutes any `{path}` strings with
    /// the primitive they reference, strips the `primitives` key, and returns
    /// the rewritten payload. Non-alias values pass through unchanged.
    ///
    /// An alias is always resolved when encountered — if the target is
    /// missing (or forms a cycle), an ``DesignFoundationError/invalidValue``
    /// is thrown so the caller sees a clear diagnostic rather than a
    /// downstream decoding failure.
    static func resolve(_ data: Data) throws -> Data {
        let anyValue: Any
        do {
            anyValue = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        } catch {
            // Not JSON — let downstream parsing surface the real error.
            return data
        }

        guard var root = anyValue as? [String: Any] else {
            return data
        }

        let primitives = (root["primitives"] as? [String: Any]) ?? [:]

        // Resolve every top-level key except the primitives block itself.
        for key in root.keys where key != "primitives" {
            root[key] = try walk(root[key]!, primitives: primitives, visiting: [])
        }
        root.removeValue(forKey: "primitives")
        return try JSONSerialization.data(withJSONObject: root, options: [])
    }

    private static func walk(_ value: Any, primitives: [String: Any], visiting: Set<String>) throws -> Any {
        if let dict = value as? [String: Any] {
            var out: [String: Any] = [:]
            for (k, v) in dict {
                out[k] = try walk(v, primitives: primitives, visiting: visiting)
            }
            return out
        }
        if let arr = value as? [Any] {
            return try arr.map { try walk($0, primitives: primitives, visiting: visiting) }
        }
        if let str = value as? String, isAlias(str) {
            let path = String(str.dropFirst().dropLast())
            if visiting.contains(path) {
                let chain = (visiting.sorted() + [path]).joined(separator: " → ")
                throw DesignFoundationError.invalidValue(
                    path: "primitives.\(path)",
                    reason: "Alias cycle detected: \(chain)."
                )
            }
            guard let resolved = lookup(path, in: primitives) else {
                throw DesignFoundationError.invalidValue(
                    path: "primitives.\(path)",
                    reason: "Unresolved alias '\(str)'."
                )
            }
            var nextVisiting = visiting
            nextVisiting.insert(path)
            return try walk(resolved, primitives: primitives, visiting: nextVisiting)
        }
        return value
    }

    private static func isAlias(_ str: String) -> Bool {
        str.count >= 2 && str.first == "{" && str.last == "}"
    }

    private static func lookup(_ path: String, in dict: [String: Any]) -> Any? {
        var current: Any = dict
        for segment in path.split(separator: ".") {
            guard let d = current as? [String: Any], let next = d[String(segment)] else {
                return nil
            }
            current = next
        }
        return current
    }
}

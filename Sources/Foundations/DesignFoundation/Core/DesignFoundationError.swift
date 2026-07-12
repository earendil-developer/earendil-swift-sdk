import Foundation

/// Errors thrown by the DesignFoundation package while decoding, validating,
/// or resolving design tokens.
public enum DesignFoundationError: Error, LocalizedError, Sendable, Equatable {
    /// The provided data could not be decoded as a valid theme JSON payload.
    case invalidJSON(reason: String)
    /// The requested theme name does not exist in the parsed collection.
    case missingTheme(name: String)
    /// A required token is missing from the JSON payload.
    case missingToken(path: String)
    /// A hex color string could not be parsed.
    case invalidColor(value: String, path: String)
    /// A numeric or enumerated value was invalid at the given key path.
    case invalidValue(path: String, reason: String)
    /// The requested resource file could not be located.
    case resourceNotFound(name: String)

    public var errorDescription: String? {
        switch self {
        case .invalidJSON(let reason):
            return "Invalid design theme JSON: \(reason)"
        case .missingTheme(let name):
            return "Theme '\(name)' was not found in the theme collection."
        case .missingToken(let path):
            return "Missing required token at '\(path)'."
        case .invalidColor(let value, let path):
            return "Invalid color '\(value)' at '\(path)'. Expected #RGB, #RGBA, #RRGGBB, or #RRGGBBAA."
        case .invalidValue(let path, let reason):
            return "Invalid value at '\(path)': \(reason)"
        case .resourceNotFound(let name):
            return "Resource '\(name)' could not be located in the module bundle."
        }
    }
}

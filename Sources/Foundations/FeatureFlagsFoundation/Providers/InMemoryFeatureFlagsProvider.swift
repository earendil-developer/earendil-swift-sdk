import Foundation
import LoggingKernel

/// An actor-backed provider with mutable key-value state.
///
/// Ideal for tests (seed values, assert reads), previews (dial a flag on
/// per view), and debug menus (toggle live in the running app). Values
/// are stored as JSON-encoded ``Data`` under the hood so all four scalar
/// accessors + JSON decoding are covered by a single storage layer.
public actor InMemoryFeatureFlagsProvider: FeatureFlagsProvider {

    private var boolValues: [String: Bool] = [:]
    private var stringValues: [String: String] = [:]
    private var intValues: [String: Int] = [:]
    private var doubleValues: [String: Double] = [:]
    private var jsonValues: [String: Data] = [:]

    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    private let logger: Logger

    public init(
        bools: [String: Bool] = [:],
        strings: [String: String] = [:],
        ints: [String: Int] = [:],
        doubles: [String: Double] = [:],
        logger: Logger = Logger(label: "FeatureFlagsFoundation")
    ) {
        self.boolValues = bools
        self.stringValues = strings
        self.intValues = ints
        self.doubleValues = doubles
        self.decoder = JSONDecoder()
        self.encoder = JSONEncoder()
        self.logger = logger
    }

    // MARK: - Reads

    public func bool(_ key: String) async -> Bool? { boolValues[key] }
    public func string(_ key: String) async -> String? { stringValues[key] }
    public func int(_ key: String) async -> Int? { intValues[key] }
    public func double(_ key: String) async -> Double? { doubleValues[key] }

    public func json<T: Decodable & Sendable>(_ key: String, as type: T.Type) async -> T? {
        guard let data = jsonValues[key] else { return nil }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            logger.warning(
                "failed to decode feature flag; falling back",
                metadata: ["error": String(describing: error), "key": key]
            )
            return nil
        }
    }

    // MARK: - Writes

    public func set(_ value: Bool, for key: String) {
        boolValues[key] = value
    }

    public func set(_ value: String, for key: String) {
        stringValues[key] = value
    }

    public func set(_ value: Int, for key: String) {
        intValues[key] = value
    }

    public func set(_ value: Double, for key: String) {
        doubleValues[key] = value
    }

    public func setJSON<T: Encodable & Sendable>(_ value: T, for key: String) throws {
        jsonValues[key] = try encoder.encode(value)
    }

    /// Remove every stored value across every type.
    public func reset() {
        boolValues.removeAll()
        stringValues.removeAll()
        intValues.removeAll()
        doubleValues.removeAll()
        jsonValues.removeAll()
    }
}

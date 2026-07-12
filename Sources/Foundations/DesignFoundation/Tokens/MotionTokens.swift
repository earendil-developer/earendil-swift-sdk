import SwiftUI

/// Motion tokens: durations and animation curves that can be materialised into
/// SwiftUI `Animation` values.
public struct MotionTokens: Sendable, DesignTokenSection {
    public struct Durations: Sendable, Hashable {
        public let instant: Double
        public let fast: Double
        public let standard: Double
        public let slow: Double
        public let custom: [String: Double]

        public init(instant: Double, fast: Double, standard: Double, slow: Double, custom: [String: Double] = [:]) {
            self.instant = instant
            self.fast = fast
            self.standard = standard
            self.slow = slow
            self.custom = custom
        }

        public subscript(name: String) -> Double? { custom[name] }
    }

    public struct Easings: Sendable {
        public let linear: Animation
        public let easeIn: Animation
        public let easeOut: Animation
        public let easeInOut: Animation
        /// A general-purpose decorative spring — natural feel, moderate bounce.
        /// Prefer ``interactiveSpring`` for animations that follow a user
        /// gesture (drawers, sliders, drag-to-dismiss).
        public let spring: Animation
        /// A snappy, low-bounce spring tuned for interactive contexts: short
        /// response so the motion doesn't lag behind the finger, and minimal
        /// overshoot so the settled state reads as decisive rather than
        /// playful. Used by components that respond to live gestures.
        public let interactiveSpring: Animation
        public let custom: [String: Animation]

        public init(
            linear: Animation,
            easeIn: Animation,
            easeOut: Animation,
            easeInOut: Animation,
            spring: Animation,
            interactiveSpring: Animation = .interactiveSpring(duration: 0.2, extraBounce: 0.02),
            custom: [String: Animation] = [:]
        ) {
            self.linear = linear
            self.easeIn = easeIn
            self.easeOut = easeOut
            self.easeInOut = easeInOut
            self.spring = spring
            self.interactiveSpring = interactiveSpring
            self.custom = custom
        }

        public subscript(name: String) -> Animation? { custom[name] }
    }

    public let durations: Durations
    public let easings: Easings

    public init(durations: Durations, easings: Easings) {
        self.durations = durations
        self.easings = easings
    }

    // MARK: Decoding

    private enum CodingKeys: String, CodingKey {
        case durations, easings
    }

    /// The raw shape of a single easing entry in JSON.
    private struct RawEasing: Decodable {
        let type: String
        let duration: Double?
        let response: Double?
        let dampingFraction: Double?
        let blendDuration: Double?
        let extraBounce: Double?
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let d = Self.default

        // Durations
        let rawDurations = try container.decodeIfPresent([String: Double].self, forKey: .durations) ?? [:]
        let dd = d.durations
        let knownDurations: Set<String> = ["instant", "fast", "standard", "slow"]
        let durations = Durations(
            instant:  rawDurations.value("instant",  or: dd.instant),
            fast:     rawDurations.value("fast",     or: dd.fast),
            standard: rawDurations.value("standard", or: dd.standard),
            slow:     rawDurations.value("slow",     or: dd.slow),
            custom: rawDurations.customKeys(excluding: knownDurations)
        )

        // Easings
        let rawEasings = try container.decodeIfPresent([String: RawEasing].self, forKey: .easings) ?? [:]
        let fallbackDuration = durations.standard
        let de = d.easings
        let knownEasings: Set<String> = ["linear", "easeIn", "easeOut", "easeInOut", "spring", "interactiveSpring"]

        func resolve(_ key: String, or fallback: Animation) -> Animation {
            guard let raw = rawEasings[key] else { return fallback }
            return Self.animation(from: raw, fallbackDuration: fallbackDuration)
        }

        var customEasings: [String: Animation] = [:]
        for (key, raw) in rawEasings where !knownEasings.contains(key) {
            customEasings[key] = Self.animation(from: raw, fallbackDuration: fallbackDuration)
        }

        let easings = Easings(
            linear:            resolve("linear",            or: de.linear),
            easeIn:            resolve("easeIn",            or: de.easeIn),
            easeOut:           resolve("easeOut",           or: de.easeOut),
            easeInOut:         resolve("easeInOut",         or: de.easeInOut),
            spring:            resolve("spring",            or: de.spring),
            interactiveSpring: resolve("interactiveSpring", or: de.interactiveSpring),
            custom: customEasings
        )

        self.init(durations: durations, easings: easings)
    }

    private static func animation(from raw: RawEasing, fallbackDuration: Double) -> Animation {
        let duration = raw.duration ?? fallbackDuration
        switch raw.type.lowercased() {
        case "linear":                    return .linear(duration: duration)
        case "easein", "ease-in":         return .easeIn(duration: duration)
        case "easeout", "ease-out":       return .easeOut(duration: duration)
        case "easeinout", "ease-in-out":  return .easeInOut(duration: duration)
        case "spring":
            return .spring(
                response: raw.response ?? 0.4,
                dampingFraction: raw.dampingFraction ?? 0.8,
                blendDuration: raw.blendDuration ?? 0
            )
        case "interactivespring", "interactive-spring":
            return .interactiveSpring(
                duration: raw.duration ?? 0.2,
                extraBounce: raw.extraBounce ?? 0.02,
                blendDuration: raw.blendDuration ?? 0.25
            )
        default:
            return .easeInOut(duration: duration)
        }
    }

    public static let `default` = MotionTokens(
        durations: .init(instant: 0, fast: 0.15, standard: 0.3, slow: 0.5),
        easings: .init(
            linear: .linear(duration: 0.3),
            easeIn: .easeIn(duration: 0.3),
            easeOut: .easeOut(duration: 0.3),
            easeInOut: .easeInOut(duration: 0.3),
            spring: .spring(response: 0.4, dampingFraction: 0.8, blendDuration: 0)
        )
    )
}

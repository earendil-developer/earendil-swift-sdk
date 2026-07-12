import Foundation

/// A tracker that discards every call.
///
/// Use as:
/// - the default value for an environment injection (SwiftUI previews),
/// - a stand-in in unit tests where analytics behaviour is not being asserted,
/// - the concrete instance provided to opted-out users when the app does
///   not want to instantiate any real provider SDK.
public struct NoOpAnalyticsTracker: AnalyticsTracker {

    public init() {}

    public func track(_ event: AnalyticsEvent) async {}
    public func screen(_ name: String, properties: AnalyticsProperties) async {}
    public func identify(userID: String, traits: AnalyticsProperties) async {}
    public func reset() async {}
    public func setConsent(_ consent: AnalyticsConsent) async {}
}

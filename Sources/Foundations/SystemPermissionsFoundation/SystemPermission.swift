import Foundation

#if canImport(HealthKit)
import HealthKit
#endif

/// The set of iOS system capabilities ``SystemPermissionProvider`` knows how
/// to probe and request.
///
/// Not every case is supported on every Apple platform (e.g. `camera` is
/// unavailable on watchOS, `photoLibrary` requires iOS/macOS/visionOS).
/// Calling ``SystemPermissionProvider/status(of:)`` on an unsupported
/// platform returns ``PermissionStatus/restricted`` — treat as
/// "capability structurally unavailable".
public enum SystemPermission: Hashable, Sendable {

    /// Access to the camera hardware — gated by `NSCameraUsageDescription`.
    case camera

    /// Access to the microphone — gated by `NSMicrophoneUsageDescription`.
    case microphone

    /// Foreground location updates — gated by
    /// `NSLocationWhenInUseUsageDescription`.
    case locationWhenInUse

    /// Ability to deliver alert/badge/sound notifications — gated by the
    /// user's response to `UNUserNotificationCenter.requestAuthorization`.
    case pushNotifications

    /// Access to the user's photo library. Add-only vs full is controlled
    /// via ``photoLibraryAccess`` if you need to differentiate.
    case photoLibrary

    #if canImport(HealthKit)
    /// Access to HealthKit data — reading the `read` types
    /// (`NSHealthShareUsageDescription`) and writing the `share` types
    /// (`NSHealthUpdateUsageDescription`). At least one set must be
    /// non-empty; both usage-description keys must ship in the host app's
    /// `Info.plist` or the first request crashes.
    ///
    /// - Important: HealthKit deliberately never reveals read-authorization
    ///   state to protect privacy. ``SystemPermissionProvider/status(of:)``
    ///   therefore reports ``PermissionStatus/granted`` once the user has
    ///   answered the sheet for these types — it *cannot* tell whether a
    ///   read was silently declined. Only the *absence* of data, at query
    ///   time, reveals a denied read.
    ///
    /// Build the sets with the modern typed initializers, e.g.
    /// `HKQuantityType(.heartRate)`, `HKQuantityType(.activeEnergyBurned)`,
    /// or `HKWorkoutType.workoutType()`.
    case health(read: Set<HKObjectType>, share: Set<HKSampleType>)
    #endif
}

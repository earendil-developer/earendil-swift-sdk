import Foundation
import LoggingKernel
import PermissionsFoundation

#if canImport(AVFoundation)
import AVFoundation
#endif

#if canImport(UserNotifications)
import UserNotifications
#endif

#if canImport(Photos)
import Photos
#endif

#if canImport(CoreLocation)
import CoreLocation
#endif

#if canImport(HealthKit)
import HealthKit
#endif

/// A ``PermissionProvider`` backed by the Apple system authorization APIs.
///
/// Every operation runs asynchronously — some system APIs are already async
/// (`AVCaptureDevice.requestAccess`, `UNUserNotificationCenter`), others
/// (photos add-only, location) are bridged via `withCheckedContinuation`.
///
/// Capabilities the current platform structurally does not expose (e.g.
/// `photoLibrary` on watchOS) resolve to ``PermissionStatus/restricted`` —
/// callers can react to that the same way they'd react to a hardware-level
/// restriction.
///
/// ```swift
/// let provider = SystemPermissionProvider()
///
/// let status = await provider.status(of: .camera)
/// if status.isPromptable {
///     _ = await provider.request(.camera)
/// }
/// ```
///
/// The provider itself is stateless — the underlying system frameworks
/// hold the authoritative status. All instances are interchangeable; the
/// same object can be shared across the app.
public struct SystemPermissionProvider: PermissionProvider, Sendable {

    private let logger: Logger

    public init(logger: Logger = Logger(label: "SystemPermissionsFoundation")) {
        self.logger = logger
    }

    // MARK: - PermissionProvider

    public func status(of kind: SystemPermission) async -> PermissionStatus {
        switch kind {
        case .camera:              return await cameraStatus()
        case .microphone:          return await microphoneStatus()
        case .locationWhenInUse:   return await locationWhenInUseStatus()
        case .pushNotifications:   return await pushNotificationsStatus()
        case .photoLibrary:        return await photoLibraryStatus()
        #if canImport(HealthKit)
        case let .health(read, share):
            return await healthStatus(read: read, share: share)
        #endif
        }
    }

    public func request(_ kind: SystemPermission) async -> PermissionStatus {
        switch kind {
        case .camera:              return await requestCamera()
        case .microphone:          return await requestMicrophone()
        case .locationWhenInUse:   return await requestLocationWhenInUse()
        case .pushNotifications:   return await requestPushNotifications()
        case .photoLibrary:        return await requestPhotoLibrary()
        #if canImport(HealthKit)
        case let .health(read, share):
            return await requestHealth(read: read, share: share)
        #endif
        }
    }

    // MARK: - Camera

    private func cameraStatus() async -> PermissionStatus {
        #if canImport(AVFoundation) && !os(watchOS)
        return Self.map(AVCaptureDevice.authorizationStatus(for: .video))
        #else
        return .restricted
        #endif
    }

    private func requestCamera() async -> PermissionStatus {
        #if canImport(AVFoundation) && !os(watchOS)
        if AVCaptureDevice.authorizationStatus(for: .video) != .notDetermined {
            return Self.map(AVCaptureDevice.authorizationStatus(for: .video))
        }
        let granted = await AVCaptureDevice.requestAccess(for: .video)
        return granted ? .granted : .denied
        #else
        return .restricted
        #endif
    }

    // MARK: - Microphone

    private func microphoneStatus() async -> PermissionStatus {
        #if canImport(AVFoundation) && !os(watchOS)
        return Self.map(AVCaptureDevice.authorizationStatus(for: .audio))
        #else
        return .restricted
        #endif
    }

    private func requestMicrophone() async -> PermissionStatus {
        #if canImport(AVFoundation) && !os(watchOS)
        if AVCaptureDevice.authorizationStatus(for: .audio) != .notDetermined {
            return Self.map(AVCaptureDevice.authorizationStatus(for: .audio))
        }
        let granted = await AVCaptureDevice.requestAccess(for: .audio)
        return granted ? .granted : .denied
        #else
        return .restricted
        #endif
    }

    // MARK: - Push notifications

    private func pushNotificationsStatus() async -> PermissionStatus {
        #if canImport(UserNotifications)
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return Self.map(settings.authorizationStatus)
        #else
        return .restricted
        #endif
    }

    private func requestPushNotifications() async -> PermissionStatus {
        #if canImport(UserNotifications)
        let center = UNUserNotificationCenter.current()
        let current = await center.notificationSettings().authorizationStatus
        if current != .notDetermined {
            return Self.map(current)
        }
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .badge, .sound])
            return granted ? .granted : .denied
        } catch {
            logger.warning(
                "Push notification authorization request failed; treating as denied",
                metadata: ["error": String(describing: error), "permission": "pushNotifications"]
            )
            return .denied
        }
        #else
        return .restricted
        #endif
    }

    // MARK: - Photo library

    private func photoLibraryStatus() async -> PermissionStatus {
        #if canImport(Photos) && (os(iOS) || os(macOS) || os(visionOS) || os(tvOS))
        return Self.map(PHPhotoLibrary.authorizationStatus(for: .readWrite))
        #else
        return .restricted
        #endif
    }

    private func requestPhotoLibrary() async -> PermissionStatus {
        #if canImport(Photos) && (os(iOS) || os(macOS) || os(visionOS) || os(tvOS))
        let current = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if current != .notDetermined {
            return Self.map(current)
        }
        let raw = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return Self.map(raw)
        #else
        return .restricted
        #endif
    }

    // MARK: - Location

    private func locationWhenInUseStatus() async -> PermissionStatus {
        #if canImport(CoreLocation)
        let status = await MainActor.run { CLLocationManager().authorizationStatus }
        return Self.map(status, whenInUseWanted: true)
        #else
        return .restricted
        #endif
    }

    private func requestLocationWhenInUse() async -> PermissionStatus {
        #if canImport(CoreLocation)
        return await LocationAuthorizationBridge.requestWhenInUse()
        #else
        return .restricted
        #endif
    }

    // MARK: - Health

    #if canImport(HealthKit)

    /// Probe HealthKit authorization for the given types.
    ///
    /// HealthKit never exposes read grants, so the best available signal is
    /// `statusForAuthorizationRequest` — it tells us whether the OS would
    /// *still* present a sheet. `.unnecessary` means the user already
    /// answered for every requested type, which we normalize to `granted`
    /// (see ``SystemPermission/health(read:share:)`` for why a declined read
    /// is indistinguishable from `granted` here).
    private func healthStatus(
        read: Set<HKObjectType>,
        share: Set<HKSampleType>
    ) async -> PermissionStatus {
        guard HKHealthStore.isHealthDataAvailable() else { return .restricted }
        let store = HKHealthStore()
        do {
            let request = try await store.statusForAuthorizationRequest(toShare: share, read: read)
            switch request {
            case .shouldRequest: return .notDetermined
            case .unnecessary:   return .granted
            case .unknown:       return .notDetermined
            @unknown default:    return .notDetermined
            }
        } catch {
            logger.warning(
                "HealthKit authorization status query failed; treating as restricted",
                metadata: ["error": String(describing: error), "permission": "health"]
            )
            return .restricted
        }
    }

    private func requestHealth(
        read: Set<HKObjectType>,
        share: Set<HKSampleType>
    ) async -> PermissionStatus {
        guard HKHealthStore.isHealthDataAvailable() else { return .restricted }
        let store = HKHealthStore()
        do {
            // Presents the sheet only for types the user hasn't answered yet;
            // resolves immediately otherwise. Success does NOT imply the user
            // granted anything — re-derive the status afterwards.
            try await store.requestAuthorization(toShare: share, read: read)
        } catch {
            logger.warning(
                "HealthKit authorization request failed; treating as denied",
                metadata: ["error": String(describing: error), "permission": "health"]
            )
            return .denied
        }
        return await healthStatus(read: read, share: share)
    }

    #endif

    // MARK: - Mapping

    #if canImport(AVFoundation)
    static func map(_ status: AVAuthorizationStatus) -> PermissionStatus {
        switch status {
        case .notDetermined: .notDetermined
        case .authorized:    .granted
        case .denied:        .denied
        case .restricted:    .restricted
        @unknown default:    .denied
        }
    }
    #endif

    #if canImport(UserNotifications)
    static func map(_ status: UNAuthorizationStatus) -> PermissionStatus {
        switch status {
        case .notDetermined:            .notDetermined
        case .authorized, .provisional, .ephemeral:
            .granted
        case .denied:                    .denied
        @unknown default:                .denied
        }
    }
    #endif

    #if canImport(Photos)
    static func map(_ status: PHAuthorizationStatus) -> PermissionStatus {
        switch status {
        case .notDetermined:  .notDetermined
        case .authorized, .limited:
            .granted
        case .denied:         .denied
        case .restricted:     .restricted
        @unknown default:     .denied
        }
    }
    #endif

    #if canImport(CoreLocation)
    static func map(_ status: CLAuthorizationStatus, whenInUseWanted: Bool) -> PermissionStatus {
        switch status {
        case .notDetermined:               .notDetermined
        case .restricted:                  .restricted
        case .denied:                      .denied
        case .authorizedAlways:            .granted
        case .authorizedWhenInUse:         whenInUseWanted ? .granted : .denied
        #if os(macOS)
        case .authorized:                  .granted
        #endif
        @unknown default:                  .denied
        }
    }
    #endif
}

// MARK: - Location bridge

#if canImport(CoreLocation)

/// Bridges `CLLocationManager`'s delegate-based authorization callback into
/// an async `PermissionStatus`.
///
/// The bridge holds a strong reference to itself while the request is
/// in-flight so the manager's delegate stays alive; it releases after the
/// continuation resumes.
private final class LocationAuthorizationBridge: NSObject, CLLocationManagerDelegate, @unchecked Sendable {

    /// Kick off a "when in use" authorization request and return the
    /// resulting status.
    ///
    /// If the current status is already terminal, we skip the delegate
    /// dance and return synchronously — matches the ``PermissionProvider``
    /// contract that terminal statuses are never re-prompted.
    static func requestWhenInUse() async -> PermissionStatus {
        let currentIfTerminal: PermissionStatus? = await MainActor.run {
            let status = CLLocationManager().authorizationStatus
            guard status != .notDetermined else { return nil }
            return SystemPermissionProvider.map(status, whenInUseWanted: true)
        }
        if let currentIfTerminal { return currentIfTerminal }

        return await withCheckedContinuation { continuation in
            Task { @MainActor in
                let bridge = LocationAuthorizationBridge(continuation: continuation)
                bridge.start()
            }
        }
    }

    private let manager: CLLocationManager
    private var continuation: CheckedContinuation<PermissionStatus, Never>?
    private var strongSelf: LocationAuthorizationBridge?

    @MainActor
    init(continuation: CheckedContinuation<PermissionStatus, Never>) {
        self.manager = CLLocationManager()
        self.continuation = continuation
        super.init()
        self.manager.delegate = self
        self.strongSelf = self
    }

    @MainActor
    func start() {
        manager.requestWhenInUseAuthorization()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        // First callback fires with `.notDetermined` on some OS versions —
        // ignore it and wait for the real answer.
        guard status != .notDetermined else { return }

        let mapped = SystemPermissionProvider.map(status, whenInUseWanted: true)
        continuation?.resume(returning: mapped)
        continuation = nil
        strongSelf = nil
    }
}

#endif

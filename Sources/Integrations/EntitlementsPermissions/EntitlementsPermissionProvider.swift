import Foundation
import EntitlementsFoundation
import PermissionsFoundation

/// Exposes any ``EntitlementsProvider`` as a ``PermissionProvider`` so an
/// app's entitlement vocabulary can be plugged straight into the
/// `PermissionGuardMiddleware` shipped by `RouterPermissions`.
///
/// ### Usage
///
/// ```swift
/// enum AppEntitlement: String, EntitlementRepresentable {
///     case pro, removeAds
/// }
///
/// let entitlements = InMemoryEntitlementsProvider<AppEntitlement>(
///     statuses: [.pro: .entitled(expiresAt: nil)]
/// )
///
/// let router = Router<AppRoute>(middlewares: [
///     PermissionGuardMiddleware(
///         provider: EntitlementsPermissionProvider(entitlements),
///         requirement: { route in
///             switch route {
///             case .exportPDF:  .pro
///             case .adFreeView: .removeAds
///             default:          nil
///             }
///         },
///         autoRequest: false, // entitlements have no system prompt
///         onDenied: { route, entitlement, _ in
///             await router.present(
///                 .paywall(unlocking: entitlement, from: route),
///                 as: .sheet()
///             )
///         }
///     )
/// ])
/// ```
///
/// ### Why `autoRequest: false` is the right default here
///
/// The permissions middleware auto-prompts on
/// ``PermissionStatus/notDetermined`` — that maps to "OS hasn't decided
/// yet", which makes sense for a camera permission but not for an
/// entitlement. Entitlements are never "undecided": the user either has
/// them or doesn't. Auto-requesting would be a no-op that still counts
/// as denial, so it's clearer to leave the prompt off and let the
/// paywall handle acquisition.
public struct EntitlementsPermissionProvider<
    Provider: EntitlementsProvider
>: PermissionProvider {

    public typealias Kind = Provider.Entitlement

    private let underlying: Provider

    public init(_ underlying: Provider) {
        self.underlying = underlying
    }

    public func status(of kind: Provider.Entitlement) async -> PermissionStatus {
        let entitlementStatus = await underlying.status(of: kind)
        return entitlementStatus.isActive ? .granted : .denied
    }

    /// Returns the current permission status without side effects.
    ///
    /// Entitlements have no notion of "prompting" the user in place — the
    /// paywall is where acquisition happens, and it is the middleware's
    /// `onDenied` callback that surfaces it. This method exists only to
    /// satisfy the ``PermissionProvider`` contract.
    public func request(_ kind: Provider.Entitlement) async -> PermissionStatus {
        await status(of: kind)
    }
}

import CoreGraphics
import CoreText
import Foundation

/// Registers custom fonts (`.ttf` / `.otf`) with the process at runtime so the
/// theme's typography can resolve them.
///
/// `TypographyToken.font` maps any non-`system*` family to
/// `Font.custom(family, …)`, which only renders once the font is registered
/// with the system. Traditionally that means listing fonts under `UIAppFonts`
/// in the host app's `Info.plist`; that doesn't work for a package. This
/// registrar registers via Core Text's `CTFontManager` instead — no
/// `Info.plist` entry required — so `DesignFoundation` is self-sufficient.
///
/// Registration is process-scoped (in-memory, for this run) and **idempotent**:
/// re-registering an already-registered font reports
/// ``FontRegistrationResult/Outcome/alreadyRegistered`` rather than failing.
///
/// Call it once, early (e.g. at launch), before the first `Font.custom` render:
///
/// ```swift
/// // Fonts shipped in a bundle:
/// FontRegistrar.registerFonts(inBundle: .main)
///
/// // A single file, then verify the name the theme must reference:
/// let result = FontRegistrar.register(fontAt: url)
/// print(result.postScriptName)   // ← use THIS as `family` in your theme JSON
///
/// // A downloaded font:
/// FontRegistrar.register(fontData: downloadedData)
/// ```
///
/// - Important: `Font.custom` matches a font's **PostScript name**, not its
///   file name. Feed ``FontRegistrationResult/postScriptName`` back into your
///   theme's `family` — a mismatch silently falls back to the system font.
public enum FontRegistrar {

    /// Register every `.ttf` / `.otf` (by default) found at the top level of a
    /// bundle's resources.
    @discardableResult
    public static func registerFonts(
        inBundle bundle: Bundle,
        withExtensions extensions: Set<String> = ["ttf", "otf"]
    ) -> [FontRegistrationResult] {
        let urls = extensions.flatMap { ext in
            bundle.urls(forResourcesWithExtension: ext, subdirectory: nil) ?? []
        }
        return register(fontsAt: urls)
    }

    /// Register the fonts at the given file URLs.
    @discardableResult
    public static func register(fontsAt urls: [URL]) -> [FontRegistrationResult] {
        urls.map { register(fontAt: $0) }
    }

    /// Register the font at a file URL (e.g. from `Bundle.url(forResource:…)`).
    @discardableResult
    public static func register(fontAt url: URL) -> FontRegistrationResult {
        let name = postScriptName(atURL: url)
        var errorRef: Unmanaged<CFError>?
        let ok = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &errorRef)
        let outcome: FontRegistrationResult.Outcome = ok
            ? .registered
            : classify(errorRef?.takeRetainedValue())
        return FontRegistrationResult(postScriptName: name, outcome: outcome)
    }

    /// Register a font from raw bytes (e.g. a downloaded `.ttf` / `.otf`).
    @discardableResult
    public static func register(fontData data: Data) -> FontRegistrationResult {
        guard let provider = CGDataProvider(data: data as CFData),
              let cgFont = CGFont(provider) else {
            return FontRegistrationResult(
                postScriptName: nil,
                outcome: .failed("data is not a valid font")
            )
        }
        let name = cgFont.postScriptName as String?
        var errorRef: Unmanaged<CFError>?
        let ok = CTFontManagerRegisterGraphicsFont(cgFont, &errorRef)
        let outcome: FontRegistrationResult.Outcome = ok
            ? .registered
            : classify(errorRef?.takeRetainedValue())
        return FontRegistrationResult(postScriptName: name, outcome: outcome)
    }

    // MARK: - Helpers

    /// The PostScript name of the first font in a file, used to tell callers
    /// which name their theme must reference.
    private static func postScriptName(atURL url: URL) -> String? {
        guard let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let descriptor = descriptors.first else {
            return nil
        }
        return CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String
    }

    /// Map a Core Text registration failure to an outcome, treating the
    /// "already registered" case as benign.
    private static func classify(_ error: CFError?) -> FontRegistrationResult.Outcome {
        guard let error else { return .failed("unknown font registration error") }
        if CFErrorGetCode(error) == CTFontManagerError.alreadyRegistered.rawValue {
            return .alreadyRegistered
        }
        return .failed(CFErrorCopyDescription(error) as String)
    }
}

/// The outcome of registering a single font.
public struct FontRegistrationResult: Sendable, Hashable {

    public enum Outcome: Sendable, Hashable {
        /// Newly registered and usable this run.
        case registered
        /// Was already registered — usable, nothing to do.
        case alreadyRegistered
        /// Registration failed; the associated value describes why.
        case failed(String)
    }

    /// The font's PostScript name — the value to use as `family` in the theme.
    /// `nil` when it couldn't be determined (e.g. invalid font data).
    public let postScriptName: String?

    /// What happened.
    public let outcome: Outcome

    public init(postScriptName: String?, outcome: Outcome) {
        self.postScriptName = postScriptName
        self.outcome = outcome
    }

    /// `true` when the font is usable after this call (freshly registered or
    /// already present).
    public var isUsable: Bool {
        switch outcome {
        case .registered, .alreadyRegistered: true
        case .failed: false
        }
    }
}

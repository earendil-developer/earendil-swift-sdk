import SwiftUI
import FeatureFlagsFoundation

/// A debug panel that lists a catalog of declared feature flags and lets you
/// override each one live against an ``InMemoryFeatureFlagsProvider``.
///
/// Flags can't be *discovered* from a provider — the provider only answers
/// per-key reads — so the app hands the panel the typed ``FeatureFlag`` keys
/// it wants exposed (usually the same static keys it reads at call sites).
/// This reuses the existing mutable provider rather than inventing a second
/// override store.
///
/// Ships in the standalone `FeatureFlagsFoundationDebug` product so it links
/// only in Debug configurations of a client app.
///
/// ```swift
/// let flags = InMemoryFeatureFlagsProvider()
///
/// content.featureFlagOverrideSheet(
///     isPresented: $showsFlags,
///     provider: flags,
///     bools: [.newCheckout, .betaBanner],
///     strings: [.paywallVariant]
/// )
/// ```
public struct FeatureFlagOverridePanel: View {

    @Environment(\.dismiss) private var dismiss

    private let provider: InMemoryFeatureFlagsProvider
    private let bools: [FeatureFlag<Bool>]
    private let strings: [FeatureFlag<String>]
    private let ints: [FeatureFlag<Int>]
    private let doubles: [FeatureFlag<Double>]

    @State private var boolValues: [String: Bool] = [:]
    @State private var stringValues: [String: String] = [:]
    // Numeric fields are edited as text and written through only when they
    // parse — so a half-typed "1." doesn't clobber the stored value.
    @State private var intValues: [String: String] = [:]
    @State private var doubleValues: [String: String] = [:]

    public init(
        provider: InMemoryFeatureFlagsProvider,
        bools: [FeatureFlag<Bool>] = [],
        strings: [FeatureFlag<String>] = [],
        ints: [FeatureFlag<Int>] = [],
        doubles: [FeatureFlag<Double>] = []
    ) {
        self.provider = provider
        self.bools = bools
        self.strings = strings
        self.ints = ints
        self.doubles = doubles
    }

    private var isEmpty: Bool {
        bools.isEmpty && strings.isEmpty && ints.isEmpty && doubles.isEmpty
    }

    public var body: some View {
        NavigationStack {
            Form {
                if isEmpty {
                    ContentUnavailableView(
                        "No flags declared",
                        systemImage: "flag.slash",
                        description: Text("Pass the FeatureFlag keys you want to override.")
                    )
                }

                if !bools.isEmpty {
                    Section("Bool") {
                        ForEach(bools, id: \.name) { flag in
                            Toggle(flag.name, isOn: Binding(
                                get: { boolValues[flag.name] ?? flag.defaultValue },
                                set: { newValue in
                                    boolValues[flag.name] = newValue
                                    Task { await provider.set(newValue, for: flag.name) }
                                }
                            ))
                            .font(.footnote.monospaced())
                        }
                    }
                }

                if !strings.isEmpty {
                    Section("String") {
                        ForEach(strings, id: \.name) { flag in
                            LabeledContent(flag.name) {
                                TextField(flag.defaultValue, text: Binding(
                                    get: { stringValues[flag.name] ?? flag.defaultValue },
                                    set: { newValue in
                                        stringValues[flag.name] = newValue
                                        Task { await provider.set(newValue, for: flag.name) }
                                    }
                                ))
                                .multilineTextAlignment(.trailing)
                            }
                            .font(.footnote.monospaced())
                        }
                    }
                }

                if !ints.isEmpty {
                    Section("Int") {
                        ForEach(ints, id: \.name) { flag in
                            numericRow(flag.name, store: $intValues) { text in
                                guard let value = Int(text) else { return }
                                await provider.set(value, for: flag.name)
                            }
                        }
                    }
                }

                if !doubles.isEmpty {
                    Section("Double") {
                        ForEach(doubles, id: \.name) { flag in
                            numericRow(flag.name, store: $doubleValues) { text in
                                guard let value = Double(text) else { return }
                                await provider.set(value, for: flag.name)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Feature Flags")
            #if os(iOS) || os(visionOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Reset", role: .destructive) {
                        Task {
                            await provider.reset()
                            await reload()
                        }
                    }
                }
            }
            .task { await reload() }
        }
    }

    // MARK: - Rows

    /// A numeric field that keeps the raw text locally and writes through via
    /// `commit`, which parses and no-ops on invalid input — so a half-typed
    /// "1." doesn't clobber the stored value.
    private func numericRow(
        _ key: String,
        store: Binding<[String: String]>,
        commit: @escaping @Sendable (String) async -> Void
    ) -> some View {
        LabeledContent(key) {
            TextField("value", text: Binding(
                get: { store.wrappedValue[key] ?? "" },
                set: { newValue in
                    store.wrappedValue[key] = newValue
                    Task { await commit(newValue) }
                }
            ))
            .multilineTextAlignment(.trailing)
            #if os(iOS)
            .keyboardType(.numbersAndPunctuation)
            #endif
        }
        .font(.footnote.monospaced())
    }

    // MARK: - Loading

    /// `@MainActor` so the `@State` writes after each provider `await` land
    /// back on the main actor rather than a generic executor.
    @MainActor
    private func reload() async {
        for flag in bools { boolValues[flag.name] = await provider.value(for: flag) }
        for flag in strings { stringValues[flag.name] = await provider.value(for: flag) }
        for flag in ints { intValues[flag.name] = String(await provider.value(for: flag)) }
        for flag in doubles { doubleValues[flag.name] = String(await provider.value(for: flag)) }
    }
}

// MARK: - Sheet modifier

public extension View {
    /// Presents the debug ``FeatureFlagOverridePanel`` as a modal sheet.
    /// Available only in Debug builds.
    func featureFlagOverrideSheet(
        isPresented: Binding<Bool>,
        provider: InMemoryFeatureFlagsProvider,
        bools: [FeatureFlag<Bool>] = [],
        strings: [FeatureFlag<String>] = [],
        ints: [FeatureFlag<Int>] = [],
        doubles: [FeatureFlag<Double>] = []
    ) -> some View {
        sheet(isPresented: isPresented) {
            FeatureFlagOverridePanel(
                provider: provider,
                bools: bools,
                strings: strings,
                ints: ints,
                doubles: doubles
            )
        }
    }
}

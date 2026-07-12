/// A `@resultBuilder` that collects rules over a common `Value` into a list.
///
/// You rarely name this type directly — it powers the trailing closure of
/// ``Validation`` and ``AnyOf``, letting rules read as a declarative block:
///
/// ```swift
/// Validation<String> {
///     MinLength(8)
///     ContainsDigit()
///     if requireSymbol {          // `if` is supported…
///         ContainsSpecialCharacter()
///     }
/// }
/// ```
///
/// Concrete rules are promoted to `any Validator<Value>` automatically, so a
/// block can mix rule types freely as long as they share `Value`.
@resultBuilder
public enum ValidationBuilder<Value> {

    public static func buildExpression(_ expression: any Validator<Value>) -> [any Validator<Value>] {
        [expression]
    }

    public static func buildBlock(_ components: [any Validator<Value>]...) -> [any Validator<Value>] {
        components.flatMap { $0 }
    }

    public static func buildOptional(_ component: [any Validator<Value>]?) -> [any Validator<Value>] {
        component ?? []
    }

    public static func buildEither(first component: [any Validator<Value>]) -> [any Validator<Value>] {
        component
    }

    public static func buildEither(second component: [any Validator<Value>]) -> [any Validator<Value>] {
        component
    }

    public static func buildArray(_ components: [[any Validator<Value>]]) -> [any Validator<Value>] {
        components.flatMap { $0 }
    }
}

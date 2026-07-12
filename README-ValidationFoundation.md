# ValidationFoundation

A tiny, UI-agnostic engine for validating values by **composing rules**.
Pure and synchronous — a validator is a *calculation*, never an effect.

- **Tier**: Foundation
- **Depends on**: Nothing
- **Key trait**: results **accumulate** — a failing value reports *every*
  broken rule at once, exactly what a password checklist UI needs.

---

## What's inside

| Piece | Purpose |
|---|---|
| `Validator<Value>` | The one-method contract every rule satisfies |
| `Validation<Value>` | Composite entry point — passes only if *all* child rules pass |
| `ValidationResult` | `.valid` or `.invalid([ValidationFailure])`, combinable with `&` |
| `ValidationFailure` | A stable `code` + a localized `message` (`LocalizedStringResource`) |
| `ValidationBuilder` | The `@resultBuilder` powering the declarative block |

Ready-made rules: string (`NotEmpty`, `MinLength`, `LengthRange`,
`ContainsDigit`, `ContainsUppercase`, `ContainsLowercase`,
`ContainsSpecialCharacter`, `Email`, `IsURL`, `NoWhitespace`, `Regex`,
affix/character rules), collection (`Each`, count rules), comparable
(min/max/range), date, plus generic escape hatches `Predicate`, `AnyOf`,
`Not`, `Required`, `Membership`, `Matches`.

---

## Usage

```swift
let password = Validation<String> {
    NotEmpty()
    MinLength(8)
    ContainsUppercase()
    ContainsLowercase()
    ContainsDigit()
    ContainsSpecialCharacter()
}

switch password.validate(input) {
case .valid:
    submit()
case .invalid(let failures):
    // `failures` lists *all* unmet rules — drive the checklist from them.
    show(failures)   // each has a stable `.code` + localized `.message`
}
```

Compound rules compose — a `Validation` is itself a `Validator`, so it
drops straight into another block. The builder supports `if` / `else`:

```swift
Validation<String> {
    MinLength(8)
    if requireSymbol { ContainsSpecialCharacter() }
}
```

Only care *whether* it passes? `rule.isValid(value)`.

---

## Semantic failures, localized copy

Every `ValidationFailure` carries a stable `code` (e.g. `"min_length"`)
plus a `message` typed as `LocalizedStringResource`. For built-in rules
the catalog key *is* the `code`, and the resource's `defaultValue` holds
the English fallback (including plurals — "1 character" vs
"8 caractères"). So `Text(failure.message)` is localized out of the box,
and a missing translation degrades to real English, never the raw key.

The `code` is the identity and override point: it never changes across
locales, drives per-rule checklists, and lets an app that wants bespoke
copy ignore `message` and switch on `code` instead.

> Note: the localized catalog (`Validation.xcstrings`) resolves in
> Xcode/Tuist builds; `swift test` sees only the English `defaultValue`.

---

## Custom rules

```swift
struct NoLeadingSpace: Validator {
    func validate(_ value: String) -> ValidationResult {
        value.hasPrefix(" ")
            ? .invalid([ValidationFailure(code: "no_leading_space",
                                          message: "Must not start with a space")])
            : .valid
    }
}
```

For work that needs an effect (e.g. server-side username uniqueness),
keep it out of the `Validator` graph and run it separately — this
foundation stays deliberately synchronous.

---

## Testing

Rules are pure values, so tests are direct:

```swift
@Test("password requires a digit")
func requiresDigit() {
    let result = Validation<String> { ContainsDigit() }.validate("abcdef")
    #expect(result.failures.map(\.code) == ["contains_digit"])
}
```

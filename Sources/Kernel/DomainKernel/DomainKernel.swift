// DomainKernel — tiny, dependency-free building blocks for domain modeling:
// phantom-typed entity identifiers and cursor-based pagination primitives.
//
// Kernel tier: MUST NOT depend on any other target. No business logic —
// apps declare their own aggregates and specialize these types
// (`Identifier<Workout>`, `Page<Workout>`).

# Spec Delta

## ADDED Requirements

### Requirement: Assumed words become proved theorems
The system SHALL convert `@by-axiom` / `@assume` / `-effect` words to proved theorems, one word at a time, in dependency order (core before math before seq), where each conversion replaces the asserting clause with a proof and the word's TAP goes from assumed to `ok`.

#### Scenario: A well-founded induction word proved
- **WHEN** `gcd`'s effect states `A B == gcd(A,B)` and the induction skeleton gains the well-founded induction pattern remainder-decrease needs
- **THEN** `gcd` proves via that pattern, and its TAP is `ok` rather than assumed

#### Scenario: A conditional proof stays visible
- **WHEN** a word proves against a callee whose contract is still assumed
- **THEN** the per-file run reports it in the assumed count (`# proven N, assumed M`), so the conditionality is visible rather than hidden

### Requirement: Parked -effect words resolved
The system SHALL resolve each parked `-effect` word (`__closer`, `nfrac`) either by a full proof when the generic path closes the park, or by `@by-shape` with `requires`/`ensures` dropped, with the decision and reason recorded in the effect.

#### Scenario: A park closed by the generic path
- **WHEN** `__closer`'s macro form no longer times out at `isDefEq`
- **THEN** `__closer` carries a full proof, and its callers (`__loop`, `__cbrtn`, `icbrt`) follow

#### Scenario: A park resolved as shape-only
- **WHEN** the generic path cannot close a park
- **THEN** the word goes to `@by-shape` with `requires`/`ensures` dropped and the decision recorded, rather than staying silently parked

### Requirement: Transcendental words prove against real definitions
The system SHALL prove `@by-axiom` words naming transcendental spec functions against the real definitions from the `real-definitions` change (dependency: that change lands first for the function named), rather than asserting them.

#### Scenario: A transcendental word proved against its definition
- **WHEN** `Fbm.exp` is a real definition and `nexp`'s effect states `N X == ⌊10^N * exp(X)⌋₀`
- **THEN** `nexp` proves against the real definition, and its TAP is `ok` rather than assumed

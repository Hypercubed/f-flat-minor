# Spec Delta

## ADDED Requirements

### Requirement: Nested-times composition in the composer
The system SHALL handle the nested-`times` shape in the composer: when a word's body contains a `times` applied to a quotation that itself contains a `times`, the composer SHALL apply the inner `times`'s effect (`iterates(F,N,A)`) as a lemma inside the outer `times`'s induction, with fuel accounting that covers the nested loop (the outer fuel bound accounts for the inner iterations). The work SHALL reuse the existing `iterates` statement shape and the existing `_loop` induction skeleton; no new `Spec` shapes or clause kinds.

#### Scenario: A word applying a quotation twice-nested via times
- **WHEN** a word applies a quotation twice-nested via `times` (a `times` inside a `times` body)
- **THEN** the composer applies the inner `times` effect as a lemma inside the outer induction and `fbm_verify` closes the word's theorem

#### Scenario: Fuel bound covers the nested loop
- **WHEN** the nested-`times` word is verified
- **THEN** the fuel bound accounts for the inner iterations within each outer step (not the outer count alone), and the bound is stated in the effect's `requires` or recorded in the composer docs

### Requirement: Clean failure outside the nested-times shape preserved
The system SHALL still report a clean problem for composition shapes outside the nested-`times` path (general n-eval composition beyond `times` nesting), rather than silently mis-applying the nested-`times` composer.

#### Scenario: A non-times nested composition
- **WHEN** a word nests a non-`times` composition shape the composer does not cover
- **THEN** the generator reports a clean problem naming the shape, instead of applying the nested-`times` path

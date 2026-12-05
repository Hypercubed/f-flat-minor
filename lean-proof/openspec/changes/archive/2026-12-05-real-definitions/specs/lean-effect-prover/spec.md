# Spec Delta

## ADDED Requirements

### Requirement: Real definitions replace opaque spec functions
The system SHALL provide a real (non-opaque) definition in Lean for each transcendental spec function currently declared `opaque` in `Fbm/Arith.lean` (`exp`, `cosh`, `sinh`, `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`, `cbrt`), where each definition comes from known-good mathematics independent of the ff code and the effect that names it, and the effects naming the function keep their stated form.

#### Scenario: A word stated against a real definition
- **WHEN** `icosh`'s effect states `X == ⌊cosh(X)⌋₀` and `Fbm.cosh` is a real definition rather than an `opaque` declaration
- **THEN** the generated Lean names the real definition, and the effect statement is unchanged in form

#### Scenario: Anti-circularity gate
- **WHEN** a proposed definition is derived from the ff word's behaviour or from the effect that names it
- **THEN** the definition is rejected — it must come from known-good mathematics independent of both, or the proof proves nothing and cannot catch a bad ff definition

### Requirement: π representation and the 5 π words' effects
The system SHALL provide a representation for π as a real constant in Lean, and the 5 π words (`npi`, `tau`, `half_pi`, `__den_zero`, `__quarter_pi`) SHALL state their effects against that representation instead of carrying `@by-axiom` reasons saying "π has no Lean spec".

#### Scenario: A π word stated against the π representation
- **WHEN** `npi`'s effect states `N == M` with value `⌊10ⁿ*π⌋`
- **THEN** the generated Lean names the π representation, and the "π has no Lean spec" reason is gone

### Requirement: Property axioms proved from real definitions
The system SHALL prove, from each real definition, every property axiom that was accumulated lazily against the opaque function it replaces, so no assumed property survives the replacement.

#### Scenario: A property axiom discharged by its definition
- **WHEN** a property axiom was added against opaque `Fbm.exp` because a proof needed it, and `Fbm.exp` is replaced by a real definition
- **THEN** the real definition proves that property axiom, and the axiom is removed rather than carried forward

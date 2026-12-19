# Spec Delta

## MODIFIED Requirements

### Requirement: Real definitions replace opaque spec functions
The system SHALL provide a real (non-opaque) definition in Lean for each transcendental spec function currently declared `opaque` in `Fbm/Arith.lean` (`exp`, `cosh`, `sinh`, `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`) plus the new sibling `log2` (`Real.log x / Real.log 2`, same change-of-base pattern as `log10`), where each definition comes from known-good mathematics independent of the ff code and the effect that names it, and the effects naming the function keep their stated form. (`Fbm.cbrt` is already a real definition and is out of scope.)

#### Scenario: A word stated against a real definition
- **WHEN** `icosh`'s effect states `X == ⌊cosh(X)⌋₀` and `Fbm.cosh` is a real definition rather than an `opaque` declaration
- **THEN** the generated Lean names the real definition, and the effect statement is unchanged in form

#### Scenario: Anti-circularity gate
- **WHEN** a proposed definition is derived from the ff word's behaviour or from the effect that names it
- **THEN** the definition is rejected — it must come from known-good mathematics independent of both, or the proof proves nothing and cannot catch a bad ff definition

#### Scenario: A log2 word stated against the real definition
- **WHEN** `ilb`'s effect states `N == ⌊log2(N)⌋₀` and `Fbm.log2` is a real definition in `Fbm/Arith.lean`
- **THEN** the generated Lean names the real definition, and the countdown helpers (`ilbNat`/`ilog2`) remain as the proof engine behind the bridge lemma

## ADDED Requirements

### Requirement: Integer-log effects state the real floor
The system SHALL state the `ilb` and `iln` effects against the real floor spelling (`ilb: N == ⌊log2(N)⌋₀ requires 0 <= N`; `iln: X == ⌊log2(X)⌋₀*69314718055994530941/100000000000000000000 requires 0 <= X`), keeping the word bodies unchanged.

#### Scenario: ilb names the real floor
- **WHEN** `ilb` is emitted with the rewritten effect
- **THEN** the statement names `Fbm.log2` under `⌊·⌋₀` and the proof goes through the `ilog2 = ⌊log2⌋₀` bridge plus the existing `N >> 1` induction

#### Scenario: iln names the real floor
- **WHEN** `iln` is emitted with the rewritten effect
- **THEN** the statement names `⌊log2(X)⌋₀` scaled by the `__ln2` literal over `10^20`, with the scaling assumption recorded in its `@by-axiom` justification

### Requirement: Constant literal pins the real floor value
The system SHALL state the `__ln2` effect as `__ln2 == ⌊10^20 * ln(2)⌋₀` while keeping the literal body `69314718055994530941`, with the literal-equals-floor claim recorded as an assumption and the runtime pin `20 nln2` equals the literal.

#### Scenario: Literal restated without body change
- **WHEN** `__ln2` is emitted with the floor effect
- **THEN** the body still pushes the literal in one step, the suite stays green via the recorded assumption, and `log.test.ffp` still pins `20 nln2` to the literal

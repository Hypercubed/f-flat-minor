# Spec Delta

## ADDED Requirements

### Requirement: Value-level seq notation in the effect expression language
The system SHALL provide value-level spellings for sequence operations in the effect expression language — `map([A -- B], ..R)` for elementwise mapping, `filter([A -- B], ..R)` for selective filtering, `reverse(..R)` for list reversal, `head`/`tail` for projection onto the first element / remaining list, and a list-equality spelling for `__seq=`/`seq=` — with translator mappings in `emitter.py` following the fold-notation pattern (one-line spelling → helper/list-operation application). The spellings SHALL name the element list as a value argument, so the one-bare-rest limit is never hit.

#### Scenario: Mapping over a stack segment
- **WHEN** `map!` carries the effect `..A [A -- B] == ..B` written as `map([A -- B], ..A)` in the new notation
- **THEN** the emitter translates it to a `Fbm.mapFn` application over the input list, and the generated Lean elaborates

#### Scenario: Reversing a list
- **WHEN** `reverse!` carries the effect `..F ..E == ..F ..V` written as `reverse(..E)` in the new notation
- **THEN** the emitter translates it to the existing list-reversal operation, and the generated Lean elaborates

### Requirement: mapFn / filterFn helpers in Fbm/Prover.lean
The system SHALL provide `mapFn` and `filterFn` helpers in `Fbm/Prover.lean`, mirroring `reduceFn`/`foldrFn`: each is a `noncomputable def` over the quotation's `List Tok`, the `Defs`, and the input list, returning the output list, with an `_eq_of_spec` theorem tying the helper to its `Spec`.

#### Scenario: Filtering with a predicate quotation
- **WHEN** `filter!` carries the effect `..F [A -- B] == ..G` written as `filter([A -- B], ..F)` in the new notation
- **THEN** the emitter translates it to a `Fbm.filterFn` application, and the `filterFn_eq_of_spec` theorem connects the helper to its `Spec`

### Requirement: Parked seq words become real @effect annotations
The system SHALL rewrite the nine parked words in `ff/lib/seq/seq.ffp` — `__map`, `map!`, `head!`, `tail!`, `reverse!`, `__filter`, `filter!`, `__seq=`, `seq=` — from `-effect` comments to real `@effect` annotations in the new notation, so they emit and elaborate. The `requires` domains (non-emptiness for `head!`/`tail!`, equal lengths for `__seq=`/`seq=`) SHALL be stated explicitly in the effects.

#### Scenario: A parked word emits
- **WHEN** `head!` carries a real `@effect` annotation in the new notation with its `requires` domain stated
- **THEN** the emitter generates its theorem and `lake env lean` accepts the generated file

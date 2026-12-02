# Spec Delta

## ADDED Requirements

### Requirement: Flag-free emission from effect plus definition
The system SHALL provide a minimal emitter (the only generator — `generate.py` was deleted in Task 3) that takes an `@effect` plus word definitions and emits a `Prog` def plus one `fbm_effect` declaration — with no flags, no routing, no shape predicates, no proof search. It SHALL special-case primitives only (fixed `Tok` semantics from `Interp.lean`); it SHALL NOT special-case any lib defined word by name, shape, or family.

#### Scenario: Fresh word with known shape emits without any gate edit
- **WHEN** a word `mychoose` with body `rot [ swap ] ? drop` and effect `F A B == X ensures X = if F != 0 then A else B` is added
- **THEN** it is emitted as an `fbm_effect` declaration with zero framework edits (no name added, no shape predicate consulted) and `check.py` reports `ok`

#### Scenario: Redefined word with new shape emits without any gate edit
- **WHEN** `choose` is redefined with a different implementation meeting the same effect (e.g. via `branch`, a helper word, or direct `eval` — no top-level `?` token)
- **THEN** it is emitted as an `fbm_effect` declaration with zero framework edits and `check.py` reports `ok` — this is the test the withdrawn shape-routing plan fails

### Requirement: Generic token-by-token verification in Lean
The system SHALL verify an emitted declaration by peeling the `Prog` token by token in Lean: primitive `Tok` → that primitive's `Spec` lemma; `Tok.call` → the callee's proven effect theorem; `Tok.eval` / `Tok.cond` / `Tok.cons` → the quotation rules for those primitives (fuel/frame/dispatch handled generically). No pre-classification of the word by name or implementation shape SHALL occur in Python or in the macro.

#### Scenario: Prototype words verify from scratch
- **WHEN** `choose`, redefined-`choose`, `bi2`, and `loop` are passed through the new checker
- **THEN** all four are GREEN via the generic path with zero per-word Python, and the old 162-theorem suite stays green alongside (parsed-equal TAP)

### Requirement: No silent parks — every parsed effect emits or explains
The system SHALL NOT silently decline a word whose `@effect` parses: it either emits an `fbm_effect` declaration or records a word-naming clean problem. No new Python proof emitter SHALL be added to cover a word the generic checker cannot close.

#### Scenario: Unclosable word fails clean, not malformed
- **WHEN** a word outside the generic checker's reach (e.g. needing unbuilt induction/arithmetic reasoning) is processed
- **THEN** a clean problem names the word with terminal `needs @by-proof` where applicable — never a Lean parse error from a malformed theorem, never a new Python emitter

### Requirement: Caught-false contracts fail with the falsehood
The system SHALL reject a well-formed but false contract with the residual false equation as the stuck goal (W3a: `GOAL: B = A`), proving the checker verifies the written contract against the actual body.

#### Scenario: Strengthened-to-false nip
- **WHEN** `nip`'s effect is changed to `A B == C ensures C = A` with body fixed
- **THEN** `check.py` reports `not ok` with the stuck goal `B = A`

### Requirement: Sugar-explicit effect equivalence
The system SHALL prove both the coercion-sugar spelling (`N=0`) and the explicit-ensures spelling (`F ensures F = if N = 0 then 1 else 0`) of the same contract (W3b). Both spellings SHALL stay GREEN as a regression gate.

#### Scenario: zero? restated explicitly
- **WHEN** `zero?`'s effect is restated from `N == N=0` to `N == F ensures F = if N = 0 then 1 else 0` with body `0 =` fixed
- **THEN** `check.py` reports `ok`

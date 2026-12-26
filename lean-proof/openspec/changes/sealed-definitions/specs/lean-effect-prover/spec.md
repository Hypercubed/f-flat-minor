# Spec Delta

## ADDED Requirements

### Requirement: Public definitions sealed outside their defining proof

The system SHALL treat a public word's `Prog` definition and a model function definition as sealed to every proof except that word's or model's own defining proof, A caller proof SHALL compose the callee's `@effect` theorem instead of unfolding the callee body, whether the callee is defined in another file or in the same file. Same-file `_`-private helpers SHALL remain unfoldable inline, except that a recursive helper is composed through its effect contract or induction hypothesis at the recursive call. Primitives, `Spec` combinators, and Mathlib definitions SHALL NOT be sealed by this rule. Eval-free shuffle words SHALL be sealed like every other public word, with no transparent-vocabulary exemption.

#### Scenario: Caller composes a public callee through its effect

- **WHEN** a word calls a public callee whose `@effect` states the fact the caller needs
- **THEN** the caller proof applies the callee's effect theorem and does not unfold the callee's `Prog` definition

#### Scenario: Callee body change preserving its effect

- **WHEN** a public callee's body is rewritten without changing its `@effect` text
- **THEN** every sealed caller proof still passes without modification

#### Scenario: Shuffle composed through its effect

- **WHEN** a caller body contains an eval-free shuffle such as `swapd` or `over` inline in an append chain
- **THEN** the caller proof composes the shuffle through its `@effect` theorem mid-chain and does not unfold its `Prog` definition

#### Scenario: Own body and private helpers still unfold

- **WHEN** a word's own proof runs, or a same-file proof uses a non-recursive `_`-private helper
- **THEN** the proof may unfold that body or helper inline without any declaration

### Requirement: Inferred per-theorem unfolding allowance

The system SHALL compute each theorem's allowance by inference: the word's own `Prog`, reachable same-file private helpers under the recursive-call exception, the `@effect` theorems of direct callees, and the default ruleset. Authors SHALL NOT maintain dependency lists by hand; annotations name only exceptions beyond the inferred allowance. The allowance SHALL be emitted with the theorem so the prover and the audit consume the same set the emitter computed, and generated theorem statements SHALL be unchanged by sealing.

#### Scenario: Ordinary effect needs no annotation

- **WHEN** an `@effect` proof uses only its own body, private helpers, direct callees' effect theorems, and default rewriting
- **THEN** the proof passes under enforcement with no `@ruleset` clause on the effect

#### Scenario: Unknown ruleset reference

- **WHEN** a `@ruleset` clause names a ruleset that does not resolve in exactly one owning file
- **THEN** the emitter reports a clean problem naming the effect and line

### Requirement: No unfolding-exception clause in the initial introduction

The system SHALL NOT accept an `@unfolding` clause or any other per-proof declaration that admits a sealed definition into a proof's allowance in the initial introduction of sealing. Contract debt SHALL be the measured audit violations per file and theorem, reported by the checker with a per-file count in gate output and per-theorem detail in the full report, never declared annotations. A file whose audit is not empty SHALL remain in audit mode rather than enforcing with exceptions. An exception clause may be designed later only on audit evidence of legitimate exceptions that resist effect-strengthening after mid-chain callee composition has landed (design D8).

#### Scenario: Leaking file stays in audit mode

- **WHEN** a file's audit report lists sealed traversals that composition and effect-strengthening have not yet removed
- **THEN** the file remains in audit mode with its violations counted as debt, and no annotation in the source can make those proofs pass under enforcement

#### Scenario: Clean file enforces with no exceptions

- **WHEN** a file's audit report is empty, as `pi.ffp` and `primitives.test.ffp` are in the 2026-12-19 baseline
- **THEN** the file enforces sealing with no exception declarations of any kind

### Requirement: Named rulesets replace ambient simplification

The system SHALL draw simplification and rewriting lemmas from named rulesets declared beside the lemmas they contain, with one default ruleset in every allowance, sized from measured simp-lemma consumption, and additional rulesets admitted per effect by `@ruleset NAME`. Simplification SHALL NOT consume ambient `@[simp]` or equation lemmas outside the allowance's rulesets and the segment's own equations. Ruleset contents SHALL be enumerable for dependency recording, each ruleset SHALL resolve in exactly one owning file, and an unknown ruleset reference SHALL be a clean problem.

#### Scenario: Proof declares the rewriting it needs

- **WHEN** a proof only closes with lemmas from a non-default ruleset and the effect declares `@ruleset NAME`
- **THEN** the proof passes and the ruleset is recorded in the theorem's dependencies

#### Scenario: Ambient lemma no longer fires silently

- **WHEN** a proof previously closed only because an ambient `@[simp]` lemma outside every declared ruleset rewrote the goal
- **THEN** the proof fails under enforcement and the diagnostic names the ruleset admission or lemma publication that would fix it

### Requirement: Prover enforcement and `@by-proof` audit

The system SHALL restrict `fbm_verify` to the theorem's allowance for candidate callee lemmas, `Prog` unfolding, and simplification, while leaving arithmetic closers unchanged. The system SHALL audit `@by-proof` clause text and proof-macro bodies for direct unfolding forms naming a sealed definition and report an undeclared use as a clean problem naming the definition. The system SHALL compose direct callees through their effect theorems at their position inside append chains (mid-chain composition) rather than unfolding them token-by-token, as the prerequisite for enforcing files beyond those already audit-clean. Sealing SHALL be documented as proof policy enforced by the automation and audit, not as a kernel guarantee that unfolding is impossible.

#### Scenario: Undeclared unfolding in automation

- **WHEN** `fbm_verify` would need to unfold a sealed public callee to close a caller goal
- **THEN** the proof fails under enforcement instead of passing by looking through the callee body

#### Scenario: Undeclared unfolding in a hand proof

- **WHEN** a `@by-proof` body contains `unfold clampProg` or `simp [clampProg]`
- **THEN** the checker reports a clean problem naming the sealed definition

### Requirement: Trial diagnostics name the missing contract fact

When a proof fails under its allowance, the system SHALL be able to run bounded single-admission trials over candidates named in the goal or the segment's direct calls, admitting one sealed unfolding or one ruleset at a time under a step budget. A trial that closes the goal SHALL be reported as a diagnostic naming the admission and the preferred durable fix, and SHALL NOT contribute to the verdict. When no single admission closes the goal, the diagnostic SHALL say so and show the residual goal in contract terms.

#### Scenario: Missing bound diagnosed

- **WHEN** a caller proof fails sealed but closes in a trial that unfolds `clamp`
- **THEN** the report names the missing output bound on `clamp`'s effect as the preferred fix and the proof remains `not ok` until the author applies a fix

#### Scenario: No single admission suffices

- **WHEN** every bounded trial still fails to close the goal
- **THEN** the diagnostic states that no single unfolding or ruleset admission suffices and shows the residual goal

### Requirement: Audit mode, per-file enforcement, and dependency recording

The system SHALL provide an audit mode that proves with prior behaviour while recording, per theorem, sealed definitions unfolded, callee theorems applied, and rulesets consumed, reporting would-be violations without failing the file. Enforcement SHALL be selectable per file, SHALL turn on first for audit-clean files, and SHALL become the default for a file once its audit is empty; mid-chain callee composition SHALL land before enforcement is required of files whose leakage is append-chain peeling. Recorded dependencies SHALL be sufficient for a future receipt cache to invalidate a caller on callee interface changes plus its recorded dependencies and declared rulesets, without hashing callee bodies into sealed callers.

#### Scenario: Audit before enforcement

- **WHEN** a file runs in audit mode with proofs that unfold public callees
- **THEN** the file's verdict is unchanged and the report lists each would-be violation as measured debt

#### Scenario: Enforcement after migration

- **WHEN** a migrated file runs with enforcement as the default and a new proof unfolds a public callee
- **THEN** that proof fails and the failure names the sealed definition

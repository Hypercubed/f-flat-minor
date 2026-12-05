# Design: real-definitions-transcendental

## Context

`real-definitions` landed `Fbm.cbrt` as a real `Int → Int` spec and parked
the rest. Reference — do not duplicate:

- `Fbm.cbrt` work: `real-definitions` design.md §1.2 (textbook integer cube
  root, toward-zero, `floor_cbrt`, runtime cross-checked). `cbrt` is NOT in
  this change.
- π A–D analysis: `real-definitions` design.md §1.1 (options A `opaque pi :
  Rat`, B scaled `⌊10ⁿ*π⌋` family, C Machin integer computation
  (circular — re-implements `npi`'s own algorithm through
  `_atan__core_scaled`), D Real foundation; A–C rejected, only D works).
  This change carries §1.1 over by reference and decides the foundation D
  left open.

Remaining scope: 9 opaque transcendental functions (`Arith.lean` 110–118:
`exp`, `cosh`, `sinh`, `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`,
`log10`, all `Int → Rat`, ratio forms two-arg; zero property axioms
accumulated as of 2026-12-05) and 5 π words (`npi`, `tau`, `half_pi`,
`__den_zero`, `__quarter_pi`, all `@by-axiom` with "π has no Lean spec").

## Goals / Non-Goals

**Goals:** Real foundation decided; 9 functions really defined from
textbook mathematics; π represented and 5 π words stated; every accumulated
property axiom proved from its definition; parsed-equal TAP throughout.
**Non-Goals:** redefining `cbrt`/`gcd`/`sqrt`/`floor` (already real);
proving assumed contracts (separate `prove-assumed-contracts` change);
new notation; release/publish steps.

## Decisions

### 1. Real foundation (task 1 — THE GATE, decision not made here)

No function definition starts until the foundation is decided. Options:

- **(a) Import Mathlib (Real + what it needs).** Fastest path to a proven
  `Real` with `Real.exp`/`Real.log`/`Real.arctan` already defined.
  Tradeoff: large dependency reversing the "no Mathlib" decision; slower
  builds; `Arith.lean`'s "when Mathlib arrives" import-line plan activates.
- **(b) Define Real in-project as Cauchy completion of ℚ.** Full control,
  no dependency. Tradeoff: weeks of delicate work; the "big custom library
  that could be incorrect" risk the project already rejected once.
- **(c) Axiomatize Real** (declare the type with field + `exp`/`ln`/`atan`
  axioms, don't construct it). Lighter than (b), usable sooner. Tradeoff:
  still assuming rather than defining — moves the trust assumption instead
  of discharging it.
- **(d) Rational error bounds, no Real** (specify each function via
  rational bounds, e.g. `|result − true_value| < ε` in `Rat`). Provable in
  core Lean. Tradeoff: delicate per-function analysis, not the textbook
  definition; PLAN.md Phase 8 notes this form needs real analysis.
- **(e) Stay with opaque + property axioms (status quo).** No Real needed;
  axioms added lazily only when a proof needs one. Tradeoff: the words are
  never proven against a real definition — the middle ground becomes
  permanent.

Decision criteria: (i) does the foundation let each of the 9 state the
textbook definition (not a re-implementation of the ff word)? (ii) can the
accumulated property axioms be proved from it (task 4 gate)? (iii) build
cost and review burden acceptable? (iv) does it preserve the binding
anti-circularity rule below? Record the decision and rationale here when
made; options (b)–(d) each need their own definition-shape note before any
function work starts.

### 2. Function definitions (task 2, gated on §1)

One function at a time, in the order the proofs need them (expected:
`exp` first — `nexp`/`ncosh`/`nsinh` chain; then `atan`/`atan_ratio`,
`atanh`/`atanh_ratio`, `ln`/`log10` for the atan/log chains — but the
proving need, not this list, sets the order). Each lands in
`Fbm/Arith.lean` (or the file-local `@lean` block if word-local wins, same
decision rule as `fact`); effects keep their form. Each definition records
its known-good source (textbook/series name, domain, convergence facts
relied on). If the chosen foundation is (d), each function additionally
records its error-bound statement and why that bound states the true value.

### 3. π representation (task 3, gated on §1 + representation decision)

Carry over §1.1 A–D by reference (do not redo it): only the Real
foundation works. Against the decided foundation, choose how π is named
(e.g. under (a): `Real.pi` with `Fbm.floor` applied at the effect boundary
for the `⌊10ⁿ*π⌋`-style values; under (b)/(c)/(d): the foundation's own
analogue, recorded with the same boundary rule) and rewrite the 5 π words
against it.

### 4. Anti-circularity (binding, all tasks)

A spec definition MUST come from known-good mathematics independent of the
ff code and the effect — never copy the effect or the ff word's behaviour.
Dependency: math → spec → effect → word, never word → spec. A candidate
definition derived from the word (e.g. re-implementing Machin for π,
re-implementing the series term count for `exp`) is rejected even if it
typechecks.

### 5. Property axioms do not survive replacement (task 4)

A real definition lands only with proofs of every property axiom
accumulated against the opaque function it replaces. If a property cannot
be proved from the candidate definition, the definition is wrong — revisit
task 2 for that function, do not weaken the property.

## Risks / Trade-offs

- **Risk:** a real definition subtly wrong (wrong convergence domain) and
  proofs "prove" a false spec. → **Mitigation:** named textbook source per
  function; concrete runtime cross-check before trusting (the `cbrt`
  discipline: Lean `#eval` vs `ff-run` on concrete inputs).
- **Risk:** correct but unusable definition (tactic ladder cannot
  manipulate it). → **Mitigation:** per-function choice with the needing
  proof as acceptance test; pick a different formulation of the same
  mathematics if blocked.
- **Risk:** foundation decision re-opens the Mathlib debate without
  closure. → **Mitigation:** task 1 records decision + criteria + rejected
  alternatives explicitly; function work cannot start until it is recorded.

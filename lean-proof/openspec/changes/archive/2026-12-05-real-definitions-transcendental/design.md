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

### 1.1 Foundation decision (recorded 2026-12-05, housekeeping)

Decision: **(a) Mathlib import.** Implemented by the archived
`2026-12-05-mathlib-import` change (see its `design.md`, carried here by
reference, not duplicated): Mathlib v4.36.0 in `lean-proof/lakefile.toml`
(require, git, rev v4.36.0, exact toolchain match), `lake-manifest.json`
resolved, `.lake/` gitignored, and 5 Real-module imports in
`lean-proof/Fbm/Arith.lean` after `import Fbm.Interp`:
`Mathlib.Basic.Real.Basic`, `Mathlib.Analysis.Complex.Exponential`,
`Mathlib.Analysis.SpecialFunctions.Log.Basic`,
`Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic`,
`Mathlib.Analysis.SpecialFunctions.Trigonometric.Arctan` (dependency-only;
no definitions use them yet). Rejected: (b) in-project Cauchy Real (weeks
of delicate work, the "big custom library that could be incorrect" risk);
(c) axiomatized Real (still assuming, no better than opaque); (d) rational
error bounds (labor-intensive per-function, not the textbook definition);
(e) status quo (does not unblock the transcendental program). Measured
cost: one-time 73s + 7.4GB disk; gate +12s. Tasks 2–4 are unblocked by
this decision subject to the type-shape finding in §2.1 below.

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

### 2.1 Definition attempt (2026-12-05) — STOP: type-shape mismatch

**Arctan state:** already imported (`Trigonometric.Arctan` in
`Fbm/Arith.lean` via the mathlib-import change); the `Order.lt_two_iff`
insulation (`attribute [-simp] Order.lt_two_iff` in `LEAN_HEADER`,
`emitter.py`) is in place. Verified 2026-12-05: `lake build Fbm` green
(4160 jobs), single-file `prove --exec ./check-file.sh
../ff/lib/math/log.ffp` → `Files=1, Tests=99, Result: PASS` (log.ffp test
97 `ilb` passes; the `shr _ ≤ 1` divergence does not occur).

**atanh / log10 module check:** `Real.artanh` lives in
`Mathlib.Analysis.SpecialFunctions.Artanh` — NOT among the 5 current
imports, so atanh/atanh_ratio definitions WILL need that 6th import (not
added: no definition uses it yet; adding an unused import would widen the
simp set for no benefit). `Real.logb` (the `log10` source, `Real.logb 10`)
lives in `Mathlib.Analysis.SpecialFunctions.Log.Base` — also NOT currently
imported (verified `Unknown constant Real.logb` under current imports); the
`log10` definition WILL need that import or, equivalently, `Real.log x /
Real.log 10`. `Real.exp`/`Real.cosh`/`Real.sinh`/`Real.arctan`/`Real.log`/
`Real.pi` are covered by the 5 current imports (verified `#check`).

**Type-shape finding (binding):** the 9 opaque decls are `Int → Rat`
(ratio forms `Int → Int → Rat`) and the 23 effects apply the `⌊...⌋₀`
boundary via `Fbm.floor : Rat → Int`. A real definition from Mathlib is
`Real`-valued (`Real.exp x : ℝ`, etc.), and there is NO `Real → Rat`
coercion — verified: `def tryExp (x : Int) : Rat := Real.exp x` fails with
`Type mismatch: ℝ but expected ℚ`. The textbook values are irrational
(`exp 1`, `cosh 1`, …), so no exact `Rat` exists; any `Real → Rat`
truncation would bake in a floor/rounding choice that is not the textbook
definition (circularity, same rejection as foundation option (d)).
Real-valued specs typecheck only as `noncomputable def` (`Real.exp` is
noncomputable), and the scaled effects (`⌊10^N * exp(X)⌋₀`, currently
`Rat` arithmetic under `Fbm.floor`) would then be `Real` arithmetic
needing a Real-capable floor. That changes the spec functions' types AND
the `⌊...⌋₀` boundary — exactly the condition the prompt's CONSTRAINTS
list as STOP. So per the constraint ("If a definition cannot be written in
terms of Real without changing the spec function's type or the effects'
inline outputs, STOP … do not force a type change"), **no opaque decl was
replaced and `Fbm/Arith.lean` is untouched by this change.**

**Options for the type-shape decision (user review needed):**
(A) Real-valued specs (`noncomputable def exp (x : Int) : Real :=
Real.exp x`, ratio forms `Real.arctan (u / v)` etc. with `((u : Real) /
(v : Real))`, `log10 := Real.logb 10`) + a Real floor
(e.g. `Fbm.floorReal : Real → Int` via `Int.ofReal`/`Floor`) with the `⌊...⌋₀`
notation generalized — effect TEXT unchanged, boundary elaboration changed;
(B) keep `Rat` specs and accept they cannot state the true values (rejected
by the anti-circularity gate — a truncated-series `Rat` re-implements the
word); (C) hybrid `Real` specs with `Rat` error-bound wrappers per effect
(foundation option (d) per-function analysis). Recommendation is (A): it is
the only form in which "effects keep their stated form" (same text) while
the specs name true known-good mathematics. `atanh`/`atanh_ratio` map to
`Real.artanh` (domain `|x| < 1` — matches the `|u| < |v|` range-reduction
precondition already in the effects); `atan`/`atan_ratio` map to
`Real.arctan`; `ln` maps to `Real.log`; `log10` maps to `Real.logb 10`;
`cosh`/`sinh` map to `Real.cosh`/`Real.sinh` (with `ncosh`/`nsinh` staying
stated as averages/differences of the floored `nexp` terms, unchanged).

### 3. π representation (task 3, gated on §1 + representation decision)

Carry over §1.1 A–D by reference (do not redo it): only the Real
foundation works. Against the decided foundation, choose how π is named
(e.g. under (a): `Real.pi` with `Fbm.floor` applied at the effect boundary
for the `⌊10ⁿ*π⌋`-style values; under (b)/(c)/(d): the foundation's own
analogue, recorded with the same boundary rule) and rewrite the 5 π words
against it.

### 3.1 π recommendation (recorded 2026-12-05; NOT implemented)

Recommended: **`Real.pi`** (`Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic`,
already imported; `scoped notation "π" => Real.pi` lives there) with a
**Real floor at the effect boundary**. The 5 π words map to the single
constant by scaling, values unchanged:

- `npi` (N == ⌊10^N*π⌋, Machin via `_atan__core_scaled`) →
  `⌊(10^N : Real) * Real.pi⌋_ℝ`;
- `tau` (⌊10^N*2*π⌋) → `⌊(10^N : Real) * (2 * Real.pi)⌋_ℝ`;
- `half_pi` (⌊10^N*π/2⌋) → `⌊(10^N : Real) * (Real.pi / 2)⌋_ℝ`;
- `__den_zero` (sign(u)*⌊π/2*10^N⌋) → `sign * ⌊(10^N : Real) * (Real.pi / 2)⌋_ℝ`;
- `__quarter_pi` (⌊10^N*π/4⌋) → `⌊(10^N : Real) * (Real.pi / 4)⌋_ℝ`.

No new import needed for π itself. The blocker is the same as §2.1: the
`⌋₀` boundary (`Fbm.floor : Rat → Int`) must become Real-capable before any
of the 5 effects can name `Real.pi`. Implementation waits on the user's
review of this representation AND the §2.1 type-shape decision.

### 3.2 π implementation (2026-12-05, option A approved)

Spec side landed: `noncomputable def Fbm.pi : Real := Real.pi` in
`Fbm/Arith.lean` (the single constant; scaling happens at each use
site per the §3.1 mappings). What remains is a follow-up step OUTSIDE
this prompt's constraints (no `.ffp` edits, no `emitter.py` edits):
rewriting the 5 `@by-axiom` effects against `Fbm.pi` (replacing the "π
has no Lean spec" reasons) and wiring `pi` into the emitter's
`_FBM_SPECS` table (it is not yet an emitter spec name, so no effect can
reference it yet). Gate unaffected: no effect text changed, so TAP is
parsed-equal.

### 3.3 π effect rewrites (2026-12-05, follow-up landed)

- **Emitter:** `pi` added to `_FBM_SPECS` as `("Fbm.pi", 0)` — the
  first zero-arity spec entry. `_emit_expr` maps both the bare variable
  `pi` and the call `pi()` to `(Fbm.pi)` (a new arity-0 branch beside
  the existing `if not ast[2]: return ast[1]` early-return); all other
  arities behave exactly as before. Effects spell the constant bare:
  `⌊10^N*pi⌋₀` elaborates to `⌊(10 ^ N.toNat) * Fbm.pi⌋₀`.
- **5 effects rewritten** (`npi`/`tau`/`half_pi` in `ff/lib/math/pi.ffp`;
  `__den_zero`/`__quarter_pi` in `ff/lib/math/atan.ffp` — the prompt's
  "in pi.ffp" shorthand notwithstanding, the latter two live in
  `atan.ffp` per tasks.md 3.2). `@by-axiom` kept (words still unproven);
  stack shapes and requires untouched; reasons name `Fbm.pi`, no longer
  "π has no Lean spec", containing no `@` or the word "axiom":
  `npi: N == ⌊10^N*pi⌋₀`; `tau: N == ⌊10^N*(2*pi)⌋₀`;
  `half_pi: N == ⌊10^N*pi⌋₀/2`;
  `__den_zero: N U V == (if 0<U then 1 else if U<0 then -1 else 0)*(⌊10^N*pi⌋₀/2)`;
  `__quarter_pi: N == ⌊10^N*pi⌋₀/4`.
- **Halving deviation from §3.1 (deliberate, recorded):** the §3.1 map
  writes `Real.pi / 2` / `Real.pi / 4` INSIDE the floor, but effect `/`
  unconditionally emits integer `tdiv` (`_emit_expr`), which cannot divide
  `Real`s — `⌊10^N*(pi/2)⌋₀` does not elaborate. So the halvings sit
  OUTSIDE the floor as integer ops on the floored value (`/2`, `/4`),
  matching each word's computed body (`half_pi` is `npi 1 >>`, i.e. halve
  the integer floor; `__quarter_pi` is `half_pi 2 /`; `__den_zero`
  multiplies `sgn(U)` — inlined as `if 0<U then 1 else if U<0 then -1
  else 0` since there is no `Fbm.sgn` spec — by the halved floor). The
  statements name `Fbm.pi` with the word's computed integer value (exact
  for `npi`/`tau`, within 1 of the real-halved floor for the rest); the
  reasons say so. No new spec helper was added (only the `pi` entry).
- **HELP.md:** the deferred update landed with this step — the trailing
  "Real definitions" paragraph now records option A (Mathlib `Real`
  definitions, `Real → Int` floor), the `Fbm.pi` constant with its bare
  `pi` effect spelling, and the integer-halving rule.
- **Verification:** `lake build Fbm` green; single-file `pi.ffp` (90
  tests) and `atan.ffp` (100 tests) PASS with the 5 new statements
  elaborating (all `ok` + `# ASSUMED`); full gate Files=21, Tests=1603,
  PASS; pins PINS OK (2026-12-05).

### 2.2 Implementation record (2026-12-05, option A approved)

- **6th import added:** `Mathlib.Analysis.SpecialFunctions.Artanh`
  (provides `Real.artanh`; its chain sits inside the already-imported
  closure — `Artanh.lean` imports only `Log.Basic` — so no new simp-set
  risk, verified by the green gate below). No `Log.Base` import:
  `log10` is defined by change-of-base `Real.log x / Real.log 10`
  (textbook identity, `Log.Basic`-only), recorded here per the prompt.
- **9 real definitions** in `Fbm/Arith.lean` (names preserved, so all 23
  effect texts elaborate unchanged): `exp`/`cosh`/`sinh` →
  `Real.exp`/`Real.cosh`/`Real.sinh`; `atan`/`atan_ratio` → `Real.arctan`
  (ratio forms divide in `Real`: `(u : Real) / (v : Real)`; Real division
  by zero is the junk value `0`, and zero/denominator dispatch stays at
  the effect level); `atanh`/`atanh_ratio` → `Real.artanh` (same ratio
  rule); `ln` → `Real.log`; `log10` → `Real.log x / Real.log 10`.
  All `noncomputable def`, all `Int → Real` (ratios `Int → Int → Real`).
- **Floor generalized, no emitter change needed:** `Fbm.floor` is now
  `Real → Int` (toward-zero: `if 0 ≤ r then Int.floor r else
  -Int.floor (-r)`); the `⌊...⌋₀` notation is untouched, so the boundary
  elaboration changed with ZERO `.ffp`/emitter edits (effect TEXT
  unchanged — the prompt's `emitter.py`-STOP condition never fired).
  `Int`/`Rat` uses coerce to `Real`: `floor_intCast` is now
  `Fbm.floor (n : Real) = n` (`@[simp]`), so `floor_cbrt` (Arith) and
  `floor_sqrt` (sqrt.ffp, proof text unchanged: `simp [Fbm.sqrt]`)
  still close — verified by the green gate.
- **Verification:** `lake build Fbm` green; full gate Files=21,
  Tests=1603, PASS; pins PINS OK (2026-12-05).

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

## Archive sync note (2026-12-05)

Applied the spec delta to `openspec/specs/lean-effect-prover/spec.md`:
added `Requirement: Real foundation decision gates all definitions` (with
its `Function work attempted before the decision` scenario) immediately
before `Requirement: Real definitions replace opaque spec functions`. The
delta's other three requirements (real definitions for the 9, π
representation + 5 π words, property axioms proved) were already present in
the main spec with equivalent wording (committed via the archived
`2026-12-05-real-definitions` change: `icosh` scenario + anti-circularity
gate; π `⌊10ⁿ*π⌋` scenario; property-axiom discharge scenario) — no
duplication added, no conflict.

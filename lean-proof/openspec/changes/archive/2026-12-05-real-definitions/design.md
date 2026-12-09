# Design

## Context

`lean-proof/Fbm/Arith.lean` lines 96–105 declare the 10 opaque transcendental spec functions (`exp`, `cosh`, `sinh`, `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`, `cbrt`, all `Int → Rat`, ratio forms two-arg). `Fbm.floor` (line 54, `Int.tdiv r.num r.den`) is already a real definition and is unchanged. PR #59 rewrote 23 `@by-axiom` effects to inline outputs naming these functions (e.g. `icosh: X == ⌊cosh(X)⌋₀` in `ff/lib/math/exp.ffp`). The file header (lines 68–89) already states the rule this change executes: opaque is a placeholder, and when a real definition lands it MUST come from known-good mathematics, never from the ff code or the effect.

The 5 π words still state values they cannot name: `npi` (`⌊10ⁿ*π⌋`), `tau` (`⌊10ⁿ*2*π⌋`), `half_pi` (`⌊10ⁿ*π/2⌋`) in `pi.ffp`, and `__den_zero` (`sign(u)*⌊π/2*10ⁿ⌋`), `__quarter_pi` (`⌊10ⁿ*π/4⌋`) in `atan.ffp` — all `@by-axiom` with "π has no Lean spec" reasons. π is a real constant, not an `Int`, so it cannot take the `Int → Rat` opaque form the other 10 functions took; it needs its own representation decision before any of the 5 words can be stated.

Property axioms are added lazily against the opaque functions only when a proof needs one (the Dec 2 decision). Each such axiom is a liability: an assumed property of a function with no definition. This change discharges them by replacing the placeholder with a definition that proves them.

## Goals / Non-Goals

**Goals:** every opaque function replaced by a real definition from known-good mathematics; the π representation decided and the 5 π words stated against it; every accumulated property axiom proved from its real definition; parsed-equal TAP throughout.
**Non-Goals:** proving the assumed contracts (task 10, separate change); new notation; the fixed-point error-bound form (only if a definition genuinely needs it); touching `Fbm.floor`.

## Decisions

- **One function at a time, driven by proofs**: replace the opaque functions in the order the proofs need them, starting with the atan/log/`nexp` chains. A function is replaced when a proof needs its definition, not on a fixed schedule.
- **Per-function definition choice**: the exact definition (e.g. power series, or a construction from existing Lean material) is chosen per function when that function is tackled, and recorded in `design.md` with the known-good source it comes from. No single definition shape is prescribed for all 10.
- **Anti-circularity is the gate**: a proposed definition is rejected if it is derived from the ff word's behaviour or from the effect that names it. The definition must be independently checkable mathematics.
- **π is decided inside this change**: the π representation (what π is in Lean, and how the `⌊10ⁿ*π⌋`-style values are stated) is chosen before any of the 5 π words is rewritten, and the choice is recorded with its rationale.
- **Property axioms do not survive replacement**: a real definition lands only with proofs of every property axiom accumulated against the opaque function it replaces. If a property axiom cannot be proved from the candidate definition, the definition is wrong, not the axiom.

## 1.1 π representation analysis (2026-12-04, implementation pass — decision recorded, change BLOCKED)

**Status**: no viable core-Lean π representation satisfies the spec's ADDED requirements simultaneously. Recorded here so 1.2 cannot proceed until the foundation direction is chosen.

**Alternatives considered**:
- **A. `opaque pi : Rat`**: fails — π is irrational; a `Rat` placeholder misstates the value and keeps the `@by-axiom` liability under a new name. Does not satisfy "real (non-opaque) definition".
- **B. `opaque piScaled (n : Int) : Rat` (scaled `⌊10ⁿ*π⌋` family)**: still `opaque`; same objection as A. Renames the gap instead of closing it.
- **C. `def` π via Machin integer computation (`16*atan(1/5) - 4*atan(1/239)` in `Int`/`Rat`)**: circular — `npi` itself computes via Machin through `_atan__core_scaled` (`ff/lib/math/pi.ffp`). A spec that re-implements the word's own algorithm violates this design's anti-circularity gate (math → spec → effect → word, never word → spec) and cannot catch a bad ff definition.
- **D. Real-number foundation (Mathlib `Real.pi` or a custom Cauchy/Q-sequence construction) with `Fbm.floor` applied at the effect boundary**: the only form in which `⌊10ⁿ*π⌋`-style values and the 10 `Int → Rat` spec functions (`exp`, `cosh`, `sinh`, `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`, `cbrt`) can name true known-good mathematics. Blocked: proposal explicitly rules out Mathlib (too large) and a big custom library (could be incorrect); core Lean (4.36.0, `Fbm/*` imports core only) has no `Real`, no limits, no power series.

**Rationale**: the `Int → Rat` opaque shape was chosen (PR #59) precisely because `Rat`-valued specs can state scaled effects (`⌊10^N * exp(X)⌋₀`). But a *real definition* of a transcendental over `Rat` alone cannot state the true value (e.g. `cbrt 2`, `exp 1` are irrational — no exact `Rat`); any truncated-series `Rat` definition bakes in the implementation's term count/scaling and reintroduces circularity. The same foundation gap blocks 2.x: Taylor/power-series definitions need limits over `Real`, and convergence is unstatable in core Lean.

**Consequences observed 2026-12-04**:
- 1.2 cannot proceed: no representation to rewrite the 5 π words (`npi`, `tau`, `half_pi`, `__den_zero`, `__quarter_pi`) against.
- 2.1/2.2 cannot proceed: no per-function real-definition form exists in core Lean without the Real foundation; picking a `Rat` truncated series would violate the anti-circularity gate.
- 3.1 is currently vacuous: `grep` shows zero property axioms accumulated against the opaque placeholders — all transcendental words are `@by-axiom` at the *effect* level (unproven words), not property axioms about the spec functions. Nothing to discharge until 2.x lands.
- 4.1 cannot proceed beyond the current green baseline.

**Needs decision**: (i) admit Mathlib (or a scoped `Real` axiomatization) as the foundation, (ii) narrow this change to documenting the gate + keeping `opaque` placeholders, or (iii) close this change as blocked and let `prove-assumed-contracts` 3.x wait. See Implementation Paused report.

## 1.2 Implementation pass (2026-12-05 — algebraic cbrt lands, rest parked)

**`Fbm.cbrt` is real** (`Fbm/Arith.lean`): `cbrtNatAux`/`cbrtNat` bounded upward
search on `Nat` plus toward-zero `Fbm.cbrt : Int → Int` (`if 0 ≤ x then
cbrtNat x.toNat else -cbrtNat x.natAbs`) with `@[simp] floor_cbrt`. Source:
textbook integer cube root (greatest `r` with `r^3 ≤ n`), independent of
`cbrt.ffp`/`icbrt` effect (anti-circularity gate holds). Concrete-checked:
Lean `#eval` gives `(1,-1,-2,-2,2,2,3,2,0,1,-1)` for
`(2,-2,-8,-9,8,9,27,26,0,1,-1)`, matching `ff-run` runtime output bit for bit
(toward-zero: `icbrt(-2) = -1`, `icbrt(-8) = -2`). Effect form unchanged
(`icbrt: X == ⌊cbrt(X)⌋₀`); `Int` coerces to `Rat` under `⌊·⌋₀` and
`floor_cbrt` (mirror of `floor_sqrt`) rewrites it — same pattern as sqrt.
No inequality-`where` machinery needed: the defined-function form satisfies
the task's "pick the cleanest form" without the general `where` extension
(separate `inequality-where` proposal untouched).

**`icbrt` stays `@by-axiom`** (`ff/lib/math/cbrt.ffp` line 12): reason now names
the exact gap — real `Fbm.cbrt` spec in place, Newton convergence via parked
`__closer` (line 8, `isDefEq` timeout) through `__loop`/`__cbrtn` unproven.
NOT unparked here; owned by `prove-assumed-contracts` 2.1. Never weakened:
statement still `X == ⌊cbrt(X)⌋₀` naming the real spec.

**Nine transcendental stay opaque** (`Fbm/Arith.lean`, per-decl notes): `exp`,
`cosh`, `sinh`, `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`.
Each notes (a) blocked on Real foundation (core Lean 4.36.0, no Mathlib per
proposal) and (b) zero property axioms accumulated as of 2026-12-05 — only
effect-level `@by-axiom`s name them (`nexp` via unproven `__parts`;
`ncosh`/`nsinh` via `nexp`; `_atan__scaled` family range-reduction;
`atanh`/`nln2` series callees; `ilog`-based `log` approximation). No
speculative axioms invented, per task constraint.

**Five π words parked**: `npi`, `tau`, `half_pi` (`pi.ffp`), `__den_zero`,
`__quarter_pi` (`atan.ffp`) keep "π has no Lean spec" `@by-axiom`s. §1.1
decision (A–D rejected except Real foundation) still stands; π needs the
same Real foundation as the nine, so no representation chosen here.

**`gcd`/`sqrt` verified already real, untouched**: `Fbm.gcd` (`Arith.lean`:
`Nat.gcd` on magnitudes), `Fbm.sqrt`/`isqrt`/`floor_sqrt`
(`sqrt.ffp` `@lean`: `Nat.sqrt` on `toNat`). No change needed.

## Risks / Trade-offs

- **Risk**: a real definition that is subtly wrong (e.g. a series with the wrong convergence domain) — and the proofs then "prove" a false specification. → **Mitigation**: definitions come from known-good mathematics with a named source; each is checked against the ff word's runtime values on concrete inputs before it is trusted (the same concrete-check discipline as the inequality-`where` work).
- **Risk**: a definition that is correct but unusable in proofs (e.g. a series the tactic ladder cannot manipulate). → **Mitigation**: per-function choice, made when the function is tackled, with the proof that needs it as the acceptance test; if the definition blocks the proof, pick a different formulation of the same mathematics.
- **Risk**: the π representation choice locks in a `Rat` vs real-number split that later words regret. → **Mitigation**: decide π before rewriting any of the 5 words, and record the alternatives considered; the 5 words are the only π consumers, so the blast radius is bounded.

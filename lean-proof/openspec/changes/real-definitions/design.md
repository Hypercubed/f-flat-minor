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

## Risks / Trade-offs

- **Risk**: a real definition that is subtly wrong (e.g. a series with the wrong convergence domain) — and the proofs then "prove" a false specification. → **Mitigation**: definitions come from known-good mathematics with a named source; each is checked against the ff word's runtime values on concrete inputs before it is trusted (the same concrete-check discipline as the inequality-`where` work).
- **Risk**: a definition that is correct but unusable in proofs (e.g. a series the tactic ladder cannot manipulate). → **Mitigation**: per-function choice, made when the function is tackled, with the proof that needs it as the acceptance test; if the definition blocks the proof, pick a different formulation of the same mathematics.
- **Risk**: the π representation choice locks in a `Rat` vs real-number split that later words regret. → **Mitigation**: decide π before rewriting any of the 5 words, and record the alternatives considered; the 5 words are the only π consumers, so the blast radius is bounded.

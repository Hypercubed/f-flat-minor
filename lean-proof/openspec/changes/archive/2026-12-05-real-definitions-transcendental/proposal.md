# Proposal: real-definitions-transcendental

## Why

The `real-definitions` change landed one real spec definition: `Fbm.cbrt`
is now a real `Int → Int` spec (toward-zero integer cube root, verified
against the `ff-run` runtime). That work is done and closed.

What remains is explicitly parked: the 9 opaque transcendental spec
functions in `lean-proof/Fbm/Arith.lean` lines 110–118 (`exp`, `cosh`,
`sinh`, `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`, each
annotated "blocked on Real; no property axioms yet") plus the 5 π words
(`npi`, `tau`, `half_pi` in `ff/lib/math/pi.ffp`; `__den_zero`,
`__quarter_pi` in `ff/lib/math/atan.ffp`, all `@by-axiom` with "π has no
Lean spec" reasons).

A true real definition of any of these needs a `Real` type. Core Lean
(4.36.0, which `Fbm/*` imports exclusively) has no `Real`, no limits, no
power series — `Real` lives in Mathlib, which this project decided not to
use. The `real-definitions` design.md §1.1 A–D analysis concluded that only
a Real foundation works for π, and the §1.2 implementation pass confirmed
the same foundation gap blocks all nine transcendental functions: a
`Rat`-truncated-series definition would bake in the implementation's term
count and scaling and violate the anti-circularity gate. So the decision
itself — what the Real foundation is — is the work. This change proposes
that decision plus the definitions, π representation, proofs, and
regression gated on it.

`gcd` and `sqrt`/`isqrt` are already real definitions (`Nat.gcd`,
`Nat.sqrt`) and are NOT part of this change.

## What Changes

1. **Decide the Real foundation (task 1, the gate).** Record the options,
   tradeoffs, and decision criteria in `design.md`; make the decision. No
   function definition starts until this is decided.
2. **Define the 9 transcendental functions** against the chosen foundation,
   one at a time, from known-good mathematics (textbook definitions), in
   the order the proofs need them. Effects naming each function keep their
   form; only the function stops being opaque.
3. **Decide the π representation and state the 5 π words** against the
   chosen Real foundation (carry over the `real-definitions` design.md
   §1.1 A–D analysis by reference; do not redo it). Gated on both the Real
   foundation and the π representation decision.
4. **Prove every property axiom** accumulated against each opaque
   placeholder from its real definition. If a property cannot be proved
   from the candidate definition, the definition is wrong.
5. **Regression:** full suite green, TAP unchanged except the newly stated
   effects. No release/publish steps.

## Capabilities

### Modified Capabilities

- `lean-effect-prover`: Real foundation decision; real (non-opaque)
  definitions for the 9 transcendental spec functions; π representation and
  the 5 π words' effects; property axioms proved from the real definitions.

## Impact

- `lean-proof/Fbm/Arith.lean` (each of the 9 opaque `decl`s replaced by a
  real definition; `Fbm.cbrt`, `Fbm.floor`, `Fbm.gcd`, `Fbm.sqrt` untouched).
- `ff/lib/math/*.ffp` (effects keep their form; the 5 π words' effects
  rewritten against the π representation).
- `lean-proof/HELP.md` (Real foundation rule, π representation).
- Out of scope: `Fbm.cbrt` (done, referenced not duplicated);
  `prove-assumed-contracts` (proves contracts against these definitions,
  separate change); inequality-`where` machinery (separate proposal).

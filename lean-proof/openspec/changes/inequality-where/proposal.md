# Proposal

## Why

The equational `where` case is DONE (generator v11, Nov 18, 2026): `where` clauses that are conjunctions of equations `var = expr` become existentials with the expression as witness, proved by `refine ⟨witnesses, rfl, ?_⟩` plus the tactic ladder. What remains is the INEQUALITY case, and it is the Phase 3 remainder: `isqrt`'s `r^2 <= n ∧ n < (r+1)^2` and `gcd`'s divisibility form (`g ∣ a ∧ g ∣ b ∧ ∀ d, d ∣ a → d ∣ b → d ≤ g`, an `∃ g`, same shape as `isqrt`). There is no witness to supply, so the proof cannot be the equational `refine`.

The one exception already proved is `rand`'s range (generator v16): `where 0 <= n ∧ n < max`, witness `o % max`, `Int.emod` lemmas. That works because the witness is determined by the oracle, not by solving — `isqrt`/`gcd` have no such witness, so they still need the general inequality machinery.

Note: `isqrt` and `gcd` currently sidestep the inequality form via opaque specs (`Fbm.sqrt`/`isqrt` under `⌊...⌋₀`, `gcd(A,B)` as a function in `Fbm.gcd`). The inequality `where` would let them be stated directly as specifications — `r` is the integer root because it satisfies the bounds, `g` is the gcd because it divides both and is greatest — instead of naming a function that computes them.

## What Changes

- Parse inequality `where` clauses in `emitter.py`: conjunctions of inequalities (`<=`, `<`) over output variables become existentials with the property after a `∧`, the same statement shape as the equational case but with no witness to supply. Misuse stays a clean problem (a `where` on an input variable or a non-output variable, an unconstrained output variable, a `where` with `ERROR`, `when` after `where` — same misuse rules as the equational case).
- Emit the existential + property form for `isqrt` (`r^2 <= n ∧ n < (r+1)^2`) and `gcd` (`g ∣ a ∧ g ∣ b ∧ ∀ d, d ∣ a → d ∣ b → d ≤ g`) as the statement-generation step.
- The proof approach follows the PLAN.md Phase 3 rule: the proof is NOT attempted automatically beyond the existing tactic ladder; if the ladder fails, `emitter.py` emits the statement in a clearly-marked template file (not as a checked theorem — never emit `sorry` as if it were a proof) and reports "statement generated, proof needs a human".
- Concrete check for an existential: run the program on concrete inputs, take the actual output value as `r`, and check the property holds for it. The generator does not have to solve for `r`; the program does.
- Acceptance: the `isqrt` and `gcd` statements generated in inequality form and concrete-checked — `isqrt` on the TAP test values (0, 1, 2, 3, 4, 25, 125348), and the template file clearly separated from checked theorems.

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: inequality `where` clauses parsed and emitted as existential + property statements; statement-generation + human-proof-template flow for proofs the ladder cannot close.

## Impact

- `lean-proof/emitter.py` (inequality `where` parsing + existential/property emission + template-file flow).
- `ff/lib/math/sqrt.ffp`, `ff/lib/math/gcd.ffp` (the `isqrt` / `gcd` effects rewritten in inequality `where` form; the opaque-spec forms remain as the computed-value statements they already are).
- `lean-proof/HELP.md` (inequality `where` docs: statement shape, no-witness rule, template-file flow).
- Out of scope (not in this change): proving `isqrt`/`gcd` themselves (`prove-assumed-contracts` change); the `where` on `@snapshot` strong form (snapshot change, separate).

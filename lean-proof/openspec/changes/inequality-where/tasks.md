# Tasks

## 1. Inequality `where` parsing + emission

- [ ] 1.1 Parse inequality `where` clauses in `emitter.py`: conjunctions of inequalities (`<=`, `<`) over output variables become existentials with the property after a `∧`, the same statement shape as the equational case but with no witness. Misuse stays a clean problem (input/non-output variable, unconstrained output, `ERROR`, `when` after `where`).
- [ ] 1.2 Emit the `isqrt` statement in inequality form (`r^2 <= n ∧ n < (r+1)^2`) and concrete-check it on the TAP test values (0, 1, 2, 3, 4, 25, 125348): run the program, take the actual output as `r`, check the property holds.
- [ ] 1.3 Emit the `gcd` statement in divisibility form (`g ∣ a ∧ g ∣ b ∧ ∀ d, d ∣ a → d ∣ b → d ≤ g`) and concrete-check it. If the universal quantifier cannot be expressed in the effect language, report it as a clean problem with the missing piece named rather than emitting a weakened statement.

## 2. Template-file flow for unclosable proofs

- [ ] 2.1 Implement the PLAN.md Phase 3 rule in `emitter.py`: if the tactic ladder cannot close the proof, emit the statement in a clearly-marked template file (not as a checked theorem — never `sorry` as if it were a proof) and report "statement generated, proof needs a human". The template file is clearly separated from checked theorems.

## 3. Regression

- [ ] 3.1 Full suite green, parsed-equal TAP except the two new inequality statements. Document inequality `where` (statement shape, no-witness rule, template-file flow) in `lean-proof/HELP.md`.

# Design

## Context

PLAN.md Phase 3 (`where` + output variables, specification form) is the source spec. The equational case landed in generator v11 (Nov 18, 2026): `where` clauses that are conjunctions of equations `var = expr` are parsed, each variable becomes an existential, its expression is the witness, and the theorem is `∃ vars, (where-prop) ∧ exec ... = some (...)`, proved by `refine ⟨witnesses, rfl, ?_⟩` (or `⟨rfl, rfl⟩` for several equations) plus the ladder. Misuse is a clean problem, not a theorem: inequalities (`r^2 <= n`), a `where` on an input variable or a non-output variable, an unconstrained output variable, a witness mentioning another existential, a `where` with `ERROR`, or `when` after `where`.

The inequality case is the remainder. `isqrt`'s specification is `r^2 <= n ∧ n < (r+1)^2`; `gcd`'s is `g ∣ a ∧ g ∣ b ∧ ∀ d, d ∣ a → d ∣ b → d ≤ g` (PLAN.md §3, "an `∃ g`, same shape as `isqrt`"). Neither has a witness: `r` is not a formula in the inputs, and `g` is not determined by a computation the generator can inline. So the proof cannot be the equational `refine` — there is nothing to `refine` with.

The `rand` exception (generator v16) proves the shape is emittable: `max rand == N when 0 < max where 0 <= N ∧ N < max` proves with witness `o % max` and `Int.emod` lemmas, because the witness is determined by the oracle. `isqrt`/`gcd` have no oracle and no such witness, so they need the general machinery: statement generation first, human proof second.

Today both words sidestep the form via opaque specs: `isqrt`'s effect states `X == ⌊sqrt(X)⌋₀` naming `Fbm.sqrt`/`isqrt`, and `gcd`'s states `A B == gcd(A,B)` naming `Fbm.gcd`. Those are computed-value statements, not specifications. The inequality `where` adds the specification form alongside them; it does not replace the computed-value statements.

## Goals / Non-Goals

**Goals:** inequality `where` clauses parsed and emitted as existential + property statements; `isqrt` and `gcd` statements generated in inequality form and concrete-checked; the template-file flow for proofs the ladder cannot close; parsed-equal TAP throughout.
**Non-Goals:** proving `isqrt`/`gcd` (separate change); `where` on `@snapshot` strong form (separate change); changing the equational case or its misuse rules.

## Decisions

- **Same statement shape as the equational case, minus the witness**: an inequality `where` becomes `∃ vars, (where-prop) ∧ exec ... = some (...)`, exactly as the equational case emits — only the proof differs (no `refine` with a witness). The statement side is the same machinery; the proof side is new.
- **Template file, never `sorry`**: if the tactic ladder cannot close the proof, `emitter.py` emits the statement in a clearly-marked template file (not as a checked theorem) and reports "statement generated, proof needs a human". This is the PLAN.md Phase 3 rule, and it is binding — a `sorry` presented as a proof would silently weaken the suite.
- **Concrete check is the acceptance test**: run the program on concrete inputs, take the actual output value as `r`/`g`, and check the property holds. The generator does not have to solve for the existential; the program does. `isqrt` is concrete-checked on the TAP test values (0, 1, 2, 3, 4, 25, 125348).
- **Misuse rules carry over unchanged**: the equational case's clean-problem list applies to inequality `where` too (input/non-output variable, unconstrained output, `ERROR`, `when` after `where`), plus the inequality form itself is no longer misuse — it is the feature.

## Risks / Trade-offs

- **Risk**: the inequality form parses but the emitted statement is wrong (e.g. the existential binds the wrong variable, or the bounds are stated with the wrong strictness). → **Mitigation**: concrete check on the TAP values is the acceptance test — a wrong statement fails it visibly, since the actual output would not satisfy the stated bounds.
- **Risk**: the template-file flow becomes a parking lot — statements generated, proofs never written. → **Mitigation**: the template file is clearly separated from checked theorems and the report names it; `isqrt` and `gcd` are the only two statements in scope here, so the pile is bounded at two.
- **Risk**: the divisibility form (`∀ d, d ∣ a → d ∣ b → d ≤ g`) needs quantifier handling the effect language does not have yet. → **Mitigation**: the `gcd` statement is the probe for that — if the quantifier cannot be expressed, the change reports it as a clean problem with the missing piece named, rather than emitting a weakened statement.

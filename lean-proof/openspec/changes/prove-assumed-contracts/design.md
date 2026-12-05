# Design

## Context

`@by-axiom` asserts stack shape + requires only (the macro rejects `ensures` with it); `@assume` asserts the full effect including `ensures`. Both are placeholders for a proof. The known holes:

- `gcd` / `__t` (`gcd.ffp`): `@assume`, "remainder-decrease needs well-founded induction beyond N-1/R.length patterns". The induction skeleton handles `N-1` and `R.length` measures; remainder-decrease (`%` strictly decreases the second argument) is a different measure and needs well-founded induction.
- `__base` / `__next` (`sqrt.ffp`): `@assume`, "strong induction on n with n/4 step beyond N-1/R.length patterns" — a mutual cluster, neither member proves without the other. The hand-written `Isqrt.lean` (2026-11-18) already proves `isqrt` by strong induction on `n` with the `n/4` step and fuel bound `20 * (n + 1) + 10`; the generator does not yet emit it.
- `__terms` (`exp.ffp`): `@assume` TEMPORARY, "fbm_verify times out at whnf (checker scaling, task 5); revert to proved form when the checker scales". The two-token index (Task 5) fixed 10/11 timeout words; `__terms` is the one that still times out.
- `__closer` (`cbrt.ffp`): `-effect`, PARKED — "macro form times out at isDefEq, 200000 heartbeats; Spec-theorem fallback removed 2026-11-30 as per-word special-casing; revisit when the generic path closes it". Its callers (`__loop`, `__cbrtn`, `icbrt`) are `@by-axiom` on the parked callee.
- `nfrac` (`precision.ffp`): `-effect`, PARKED — "single-`?` runQ-cond via inlined `abs` + when-clause refused by generator".

Dependency order matters: a word's proof cites its callees' contracts, so core words go before the math words that call them, and math before seq. A word whose callee is still assumed proves conditionally against that callee's axiom — the per-file gate already makes that conditional nature visible (`# proven N, assumed M`).

## Goals / Non-Goals

**Goals:** every `@by-axiom` / `@assume` / `-effect` word converted to a proved theorem, in dependency order; the induction skeleton extended only where a missing pattern is identified; `__closer`/`nfrac` parks resolved (full proof or `@by-shape` with the decision recorded); parsed-equal TAP except the newly proved theorems.
**Non-Goals:** the real definitions (`real-definitions` change); new notation; proving words whose callees are still assumed without noting the conditionality (the per-file gate already reports it).

## Decisions

- **Dependency order (core → math → seq)**: convert in the order the call graph demands, so each proof cites already-proved callee contracts where possible. Where a callee is still assumed, the proof is conditional on that callee's axiom — recorded, not hidden.
- **Extend the skeleton only for identified patterns**: well-founded induction for remainder-decrease and the `n/4` strong-induction step are named, missing patterns — the skeleton gains exactly those, not a general induction framework.
- **`__closer`/`nfrac` decided per word**: full proof if the generic path closes the park; `@by-shape` (dropping `requires`/`ensures`) if it does not, with the reason recorded in the effect. The three-tier design question (whether all three tiers are needed) stays parked — this change decides two words, not the design.
- **`__terms` reverts when the checker scales**: the TEMPORARY `@assume` is re-tried after each checker-scaling improvement; if it still times out, the park reason is updated with the new evidence rather than silently kept.

## Risks / Trade-offs

- **Risk**: a proof that goes through against an assumed callee, hiding a real gap. → **Mitigation**: dependency order plus the per-file gate's `# proven N, assumed M` reporting — conditional proofs are visible, and the callee's own conversion is tracked as a separate task.
- **Risk**: the well-founded induction extension is bigger than the two words that need it. → **Mitigation**: probe-first (hand-write the `gcd` induction in `/tmp`, as the composer-ensures playbook does), then generalize only the identified pattern.
- **Risk**: `__closer`'s `isDefEq` timeout is a macro-shape problem, not a missing-pattern problem, and neither a full proof nor `@by-shape` is clearly right. → **Mitigation**: decide per word with the evidence in hand; if the generic path cannot close it, `@by-shape` is the honest statement (shape only, no value claim), not a silent park.

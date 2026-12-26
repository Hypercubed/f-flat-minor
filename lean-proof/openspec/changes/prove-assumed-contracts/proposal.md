# Proposal

## Why

Many words have their effects asserted rather than proven. `@by-axiom` asserts stack shape + requires only (the macro rejects `ensures` with it), and `@assume` asserts the full effect including `ensures`. Every such word is a hole in the verification: the suite is green, but the word's contract is taken on trust. This change closes the holes, one word at a time, in dependency order (core before math before seq).

It depends on the `real-definitions` change for the transcendental words: there is nothing to prove against while the specs are opaque. A `@by-axiom` effect naming `Fbm.exp` (e.g. `nexp: N X == ⌊10^N * exp(X)⌋₀`) can only become a proved theorem once `Fbm.exp` is a real definition. The non-transcendental cases below need no such dependency and can go first.

Known cases to cover:

- `gcd` and `__t` (`ff/lib/math/gcd.ffp`, both `@assume`): remainder-decrease needs well-founded induction beyond the `N-1`/`R.length` patterns the induction skeleton handles.
- `__base` and `__next` (`ff/lib/math/sqrt.ffp`, both `@assume`): strong induction on `n` with the `n/4` step, beyond `N-1`/`R.length` patterns; a mutual cluster, neither member proves without the other.
- `__terms` (`ff/lib/math/exp.ffp`, `@assume` TEMPORARY): the checker scaling task 5 left it `@assume` because `fbm_verify` times out at `whnf`; revert to a proved form when the checker scales.
- The parked `-effect` words `__closer` (`ff/lib/math/cbrt.ffp`: macro form times out at `isDefEq`, 200000 heartbeats; Spec-theorem fallback removed 2026-11-30 as per-word special-casing) and `nfrac` (`ff/lib/math/precision.ffp`: single-`?` runQ-cond via inlined `abs` + `when`-clause refused by the generator). Resolving each park is in scope here, including deciding whether `__closer`/`nfrac` go to `@by-shape` (dropping `requires`/`ensures`) or get a full proof.

## What Changes

- Convert `@by-axiom` / `@assume` / `-effect` words to proved theorems, one word at a time, in dependency order (core before math before seq). Each conversion replaces the asserting clause with a proof (via the existing `@by-proof` / `@by-induction` machinery, or by extending the induction skeleton where the missing pattern is identified — e.g. well-founded induction for remainder-decrease, the `n/4` strong-induction step for the sqrt cluster).
- For `__closer` / `nfrac`, resolve the park: either the generic path closes it (full proof) or the word goes to `@by-shape` with `requires`/`ensures` dropped — decided per word, with the reason recorded in the effect.
- For `__terms`, revert the TEMPORARY `@assume` to a proved form once the checker scales (two-token index or later scaling work); if it still times out, the park reason is updated rather than silently kept.
- Acceptance per word: the word's TAP goes from assumed to `ok` (proved), with the suite green and parsed-equal TAP except the newly proved theorems.

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: proved theorems replacing `@by-axiom` / `@assume` / `-effect` assertions, in dependency order; induction-skeleton extensions where a missing pattern is identified.

## Impact

- `ff/lib/math/*.ffp`, `ff/lib/core/core.ff`, `ff/lib/seq/seq.ffp` (the converted words' effect clauses; no statement-shape changes — the effects already state the contracts, only the proof status changes).
- `lean-proof/Fbm/Prover.lean` / `lean-proof/Fbm/EffectMacro.lean` (induction-skeleton extensions only where a missing pattern is identified, e.g. well-founded induction for remainder-decrease).
- `lean-proof/HELP.md` (the per-word conversion rule and the `@by-shape`-vs-proof decision record for `__closer`/`nfrac`).
- Out of scope (not in this change): the real definitions themselves (`real-definitions` change — this change proves against them, and depends on them for the transcendental words); any new notation (`seq-notation`, `tower-notation`).

# Proposal

## Why

`times` is the library's iteration primitive and it is recursive: `times: loop drop`, with the effect `A [X -- F X] N == iterates(F,N,A) when 0 <= N`. The two-eval composer (general composer, v34) handles two evals on variable quotations via nested `execQ_append`, and `composer-ensures` (active, separate change) adds `ensures` threading to that path. But neither covers a word whose body nests `times` inside `times`: a `times` applied to a quotation that itself contains a `times`, or a `times` inside a `times` body. The inner `times`'s effect has to serve as a lemma applied inside the outer `times`'s induction, and the fuel accounting has to cover the nested loop — the outer iteration's fuel is consumed by inner iterations, so the bound is not the outer count alone. Today there is no composer path for that shape; a nested-`times` word is a clean problem. This is Task 8.

## What Changes

- Teach the composer the nested-`times` shape: when a word's body contains a `times` applied to a quotation that itself contains a `times`, the composer applies the inner `times`'s effect (`iterates(F,N,A)`) as a lemma inside the outer `times`'s induction, with fuel accounting for the nested loop (the outer fuel bound covers the inner iterations).
- The work lands in the composer path (`fbm_effect` tail / `fbm_verify` `execQ_append` application path), reusing the existing `iterates` statement shape (`times`'s effect) and the existing induction skeleton (`_loop` already carries `@by-induction N - 1`). No new `Spec` shapes; no new clause kinds.
- Acceptance: at least one proving example — a word (defined as part of this change) that applies a quotation twice-nested via `times` — proves via the nested-`times` composer path.
- Out of scope: `ensures` threading (composer-ensures, separate change), and general n-eval composition beyond `times` nesting.

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: nested-`times` composition (inner `times` effect as a lemma inside the outer `times` induction, with nested-loop fuel accounting).

## Impact

- `lean-proof/Fbm/Prover.lean` (composer-side `execQ_append` application for the nested-`times` shape; fuel-bound lemmas as needed).
- `lean-proof/Fbm/EffectMacro.lean` (compose-shape detection for nested `times`, as needed — probe-first; if the existing two-eval probe already recognizes the shape, no macro change).
- `ff/lib/core/core.ff` (the proving-example word, or a test file if a core word is the wrong home).
- `lean-proof/HELP.md` (nested-`times` composer docs, with the fuel-accounting rule and the clean-problem boundary).
- Follow-ups (not in this change): `ensures` on nested `times` (composer-ensures follow-up); general n-eval composition.

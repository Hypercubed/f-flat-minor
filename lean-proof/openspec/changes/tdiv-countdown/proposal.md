# Proposal

## Why

The thin-generator cut attempt (Nov 29 2026) established with evidence that `ilog`'s base arm needs its full dep chain (`ge`/`not`/`zero_`/`branch_2`/`choose`/`rot`/`bury`/`swapd`): `fbm_verify [ilogProg]` alone doesn't close. The induction skeleton already handles countdown *induction* (`ilb`/`ilog` prove via `@by-induction N >> 1` / `N / 10`), but the base arm's guard discharge still needs the dep list — specifically, tdiv-shaped countdown reasoning (`N/10` decrease + nonneg preservation) that `fbm_verify` can't derive from `requires` alone. This change gives the tactic that reasoning so `ilog` closes dep-free, unblocking thin-generator's dep-computation deletion.

## What Changes

- Extend `fbm_verify`'s closer chain with tdiv-countdown support: when a guard/goal needs `N/10`-style decrease facts (measure drops, nonneg preserved through `tdiv`), derive them from `requires` + the `@lean` countdown lemmas (same hook pattern as the Ne-guard positivity hook from item 7 — caller-supplied lemmas, not hardcoded arithmetic).
- Acceptance: `ilog` proves with plain `by fbm_verify [...]` (or bare `fbm_verify` if callee resolution covers it) — no dep list — TAP byte-identical; `ilb` unaffected; suite green.
- Explicitly not: changing the induction skeleton, the `@by-induction` patterns, or any emission. This is closer work, same class as the ac_rfl + positivity hook.

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: tdiv-countdown guard discharge in `fbm_verify` (dep-free base arms for countdown recursion).

## Impact

- `lean-proof/Fbm/Prover.lean` only (closer chain addition, following the existing hook patterns).
- `ff/lib/math/log.ffp` (`ilog` clause shrinks to dep-free; effect text unchanged).
- Unblocks: thin-generator cut-(a) retry (dep-list deletion).

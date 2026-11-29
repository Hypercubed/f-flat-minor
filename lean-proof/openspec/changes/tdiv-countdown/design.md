# Design

## Context

`ilog` today: `@by-induction N / 10` with a dep list (`ge/not/zero_/branch_2/choose/rot/bury/swapd` per the cut-attempt evidence). The induction *motive* works (countdown skeleton landed); the *base arm* needs those deps to discharge the `10 >=` guard chain. The Ne-guard positivity hook (item 7: `localNeThms`/`tryNeGuard` — caller-supplied `Ne` lemmas applied to guard goals) is the exact precedent: same shape (guard goal + caller lemmas + atomic apply + closer suffix), different fact family (countdown decrease/nonneg instead of positivity).

## Goals / Non-Goals

**Goals:** hook-pattern extension for tdiv-countdown facts; `ilog` dep-free with byte-identical TAP; `ilb` unaffected.
**Non-Goals:** new induction patterns; emission changes; touching the dep computation (thin-generator owns it once this lands).

## Decisions

- **Hook, not hardcoded arithmetic**: mirror `tryNeGuard` — collect caller-supplied countdown lemmas (same `localNeThms`-style environment scan, or reuse it if the lemma shapes unify), `apply` + closer suffix, atomic per lemma, fires only on the relevant guard shape. The `@lean` countdown lemmas in `log.ffp` (`ilog10` unfold/decrease/nonneg family) are the first hook users.
- **Acceptance is dep-free `ilog`, not a new pattern**: no `@by-induction` changes; the skeleton stays as-is. If the hook can't close it after a few attempts, park with the precise missing fact named (same discipline as the countdown work).
- **Sequencing**: independent of `generate-decoupling` (Prover vs generate.py, no shared files except the gate). Either order; thin-generator retry needs both.

## Risks / Trade-offs

- **Risk**: countdown facts need induction themselves (e.g. `N/10 < N` for all `N ≥ 10` is `omega`-friendly, but nonneg-through-`tdiv` may need the `@lean` lemmas in a specific combination). → **Mitigation**: the hook tries combinations via the closer suffix; if a fact is underivable, the park names it exactly.
- **Risk**: hook fires too broadly and slows or destabilizes unrelated proofs. → **Mitigation**: gate firing on the guard shape (tdiv/countdown goals only), atomic rollback per attempt — same containment as `tryNeGuard`.

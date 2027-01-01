# Proposal: private-effect-policy

## Why

Private (`_`/`__`) words accumulated `@effect` clauses and admissions as if each needed proving. Of 206 effect clauses on `lean` (2026-12-25), 67 are admitted (46 `@by-axiom`, 19 `@by-shape`, 2 `@assume`), many on private helpers no public proof uses. Worse, a public word composing through an admitted private helper looks proven (plain `@effect`) while resting on an axiom: `isqrt` is plain but defined via assumed `__next`. Clause counts overstate proven-ness; only the admissions ledger and `# ASSUMED:` lines show the taint.

The policy this change encodes (owner decision, 2026-12-25): every definition states an `@effect`, because the contract is documentation and the composition interface; proving a private word's effect is optional and downstream-driven, discharged only when shown to help a downstream public definition, otherwise admitted honestly; one full-statement admission spelling, `@by-axiom` only, with `@assume` eliminated and `@by-shape` explicitly preserved as a distinct admission (shape-only statement, `requires`/`ensures` dropped, quotations opaque — not an alias for `@by-axiom`); and public words must not silently rest on private admissions — dependence is either proven away or labeled on the public word itself.

## What Changes

- **Force-unfold admitted private words.** Emitter allowance inference stops offering an admitted (`@by-axiom`/`@by-shape`) private word's theorem to callers. Callers unfold the private body (the same-file allowance already permits this) or fail, surfacing real dependence for disposition: discharge the private word, downgrade the public word to `@by-axiom` naming the blocker, or restructure.
- **Taint report.** A `#print axioms` report per public word, listing clean vs modulo-admissions with admission sets named, run before the rule change to size the problem and rerun after to verify acceptance.
- **Ledger accounting.** The headline admission count and cap cover public admissions only; private-word entries remain documentation, machine-checked, but excluded from headline count, cap, and gate debt, reported separately uncapped. Proven-modulo entries list public words whose proof composes through still-admitted callees (public or private) with their admission set, derived from proof-term axiom dependence (`#print axioms` closure) and never hand-maintained. The public headline is three numbers: public admitted, public proven-modulo, public proven-clean.
- **Sqrt discharge.** `__base`/`__next` proved by strong induction on n/4, porting the `lean-proof/outputs/Isqrt.lean` reference, removing both `@assume` spellings by proof and the known recursive hard case (`isqrt` over `__next`/`__base`).
- **`@assume` elimination.** The spelling is removed from ff/lib, EFFECT-GUIDE, and emitter acceptance, rejected with a clear error. `@by-axiom` and `@assume` admit identically today; keeping both is pure noise.
- **Guide policy section.** EFFECT-GUIDE states the four policy rules above, so future annotation work does not re-accumulate private admissions by default.
- **Cleanup.** Admissions ledger regen; unused private admissions removed only where ablation shows no consumer and the helper's `@effect` and successful check are both preserved, otherwise retained as documentation.

This proposal PR is docs only: it adds the OpenSpec change and changes no code, effects, or emitter behavior. Implementation follows the sequence in tasks.md once directed.

## Capabilities

### Modified Capabilities

- `lean-effect-prover`: allowance inference excludes admitted private theorems from caller allowances; `@assume` is no longer accepted; a per-public-word axiom-taint report exists; EFFECT-GUIDE documents the private-effect policy.

## Impact

- `lean-proof/emitter.py`: allowance inference and `@assume` rejection.
- `ff/lib/math/sqrt.ffp`: `__base`/`__next` discharge.
- `lean-proof/EFFECT-GUIDE.md`: policy section; `@assume` references removed.
- `lean-proof/admissions.json`: regen after discharge, downgrades, and unused-admission removal.
- Public words currently composing through private admissions either prove by unfolding, get discharged private callees, or are downgraded to `@by-axiom`. A downgrade is a newly explicit public admission with its own ledger entry while the private admission remains documented, so the ledger count may increase; that increase is accepted and distinguished from the pre-existing private dependence. Admissions count before/after is reported in the implementation PR.
- Non-goals: proving private words for their own sake; new effect syntax (a `@statement-only` clause was considered and rejected, see design.md); tail-loop machinery, seq notation, and IO threading, which stay parked separately.

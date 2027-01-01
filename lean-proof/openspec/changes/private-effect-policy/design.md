# Design: private-effect-policy

## Context

Emitter allowance inference currently offers direct callees' effect theorems to callers, including admitted private helpers. A public proof composing through such a theorem genuinely depends on that axiom — the taint is in the proof term, not a reporting choice — yet the public word's own clause reads plain `@effect`. Of 206 effect clauses on `lean` (2026-12-25), 67 are admitted (46 `@by-axiom`, 19 `@by-shape`, 2 `@assume`), many on private helpers no public proof uses. The known recursive case is `isqrt`, plain but defined via assumed `__next`/`__base` in `ff/lib/math/sqrt.ffp`.

Owner policy (2026-12-25): every definition states an `@effect`, always written and always elaborated, because the contract is documentation and the composition interface. Proving a private word's effect is optional and downstream-driven: discharge only when shown to help a downstream public definition, otherwise admit honestly. One full-statement admission spelling, `@by-axiom` only; `@by-shape` is preserved as a distinct admission (see D3), and `@assume` alone is eliminated. Public words must not silently rest on private admissions; dependence is either proven away or labeled on the public word itself.

## Goals / Non-Goals

Goals: no public word's proof term depends on a private admission; zero `@assume` in ff/lib, the guide, and emitter acceptance; every definition still states an `@effect`; admissions that remain are either public, load-bearing for a public proof, or documentation-only private admissions no caller can lean on.

Non-goals: proving private words for their own sake; new effect syntax; tail-loop machinery, seq notation, and IO threading, which stay parked separately.

## Decisions

### D1. Force-unfold admitted private words

An admitted (`@by-axiom`/`@by-shape`) private word's theorem is never included in any caller's allowance. Callers unfold the private body — the same-file allowance already permits this — or fail.

- Public proof closes by unfolding: taint gone, proof real, the private admission becomes documentation only.
- Public proof fails: real dependence surfaced. Disposition per case, in preference order: (a) discharge the private word — failure is proof its proof helps downstream, meeting the policy criterion; (b) downgrade the public word to `@by-axiom` naming the private blocker — taint labeled where it belongs; the ledger gains a separate entry for the newly explicit public admission while the private admission remains documented, so the ledger count may increase; (c) restructure — inline, move same-file, or change algorithm; private words are disposable.
- Recursive private helpers cannot unfold as a proof strategy. Public words over recursive admitted helpers fail until the helper is discharged or the public word is downgraded. Known case: `isqrt` over `__next`/`__base`, discharged first (task 2) so the rule flip does not strand it.

### D2. `@statement-only` clause rejected

A `@statement-only` clause (effect parsed, no theorem emitted) was considered and rejected. Force-unfold `@by-axiom` achieves the same no-taint guarantee with no new syntax, the statement stays elaborated and checked rather than drifting into unchecked documentation, the admissions ledger already accounts for it, and discharging later recompiles callers unchanged.

### D3. `@by-axiom` is the only full-statement admission spelling; `@by-shape` preserved

`@by-axiom` and `@assume` admit identically today, so `@assume` alone is eliminated. `@by-shape` is explicitly preserved as a distinct admission, not an alias for `@by-axiom`: it keeps only stack shape, drops `requires`/`ensures` constraints from the statement, and keeps quotations opaque, for cases where the full statement cannot be expressed or elaborated. This change does not remove or migrate `@by-shape`. `@assume` is removed from ff/lib, EFFECT-GUIDE, and emitter acceptance, rejected with a clear error naming `@by-axiom` as the spelling. The two current `@assume` uses (`__base`, `__next`) are removed by proof (task 2), not respelling; any `@assume` surfaced later is respelled only if discharge is not the disposition.

### D4. Taint measured, not inferred

A `#print axioms` report per public word lists clean vs modulo-admissions with admission sets named. It runs before the rule change to size the problem and reruns after to verify acceptance. Clause counts are not accepted as evidence of proven-ness.

### D5. Sequence

1. Taint report (D4).
2. Sqrt discharge: `__base`/`__next` strong induction on n/4, porting the `lean-proof/outputs/Isqrt.lean` reference. Removes both `@assume` spellings by proof and the known recursive hard case.
3. Force-unfold rule in emitter allowance inference (D1). Every surfaced dependence gets a disposition (a)/(b)/(c), listed in the implementation PR body.
4. Cleanup: `@assume` removed from emitter and guide (D3); EFFECT-GUIDE policy section stating the four owner rules; admissions ledger regen; unused private admissions removed only where ablation shows no consumer and the helper's `@effect` and successful check are both preserved; otherwise the admission is retained as documentation.

### D6. Admission ledger accounting covers public admissions

The headline ledger count and cap cover public admissions only. Private-word entries remain documentation — justification and category stay machine-checked — but are excluded from the headline count, cap, and gate summary debt number; the private count is reported separately, uncapped. Public words whose proof composes through still-admitted callees (public or private) are proven-modulo entries listed with their admission set, derived from proof-term axiom dependence (`#print axioms` closure), never hand-maintained. The public headline reports three numbers: public admitted, public proven-modulo, public proven-clean.

## Risks / Trade-offs

- Force-unfold may surface more dependence than expected. That is information, not failure: each case is discharged, downgraded, or restructured. A downgrade adds a newly explicit public admission as its own ledger entry while the existing private admission remains documented, so the ledger count may increase; that increase is accepted and distinguished from the pre-existing private dependence. Admissions count before/after is reported.
- Unfolding private bodies in caller proofs can cost prover budget where composing through the admitted theorem was cheap. The taint report plus gate timing before/after measure this; a word whose proof becomes impractical is a disposition case, not a silent exception.
- Cross-file private helpers: the unfolding allowance is same-file. A public word depending on an admitted private helper in another file surfaces under D1 and is dispositioned by moving, inlining, discharging, or downgrading — hidden coupling made visible is intended.

## Acceptance

- Zero `@assume` in ff/lib, EFFECT-GUIDE, and emitter acceptance.
- No public word's proof term depends on a private admission, verified by taint report rerun.
- Every definition still states an `@effect`.
- Gate green, pins OK, no verdict regressions beyond labeled downgrades listed in the implementation PR body.
- Admissions count before/after reported. An increased ledger count from newly explicit public admissions (each its own entry, private admission retained as documentation) is accepted; it is distinguished from existing private dependencies, not counted as new dependence.
- Ledger accounting acceptance (D6): headline count/cap public only; private entries documentation machine-checked but excluded from headline count, cap, and gate debt, private count separate uncapped; proven-modulo entries derived from proof-term axiom dependence with admission sets; public headline three numbers public admitted / public proven-modulo / public proven-clean.
